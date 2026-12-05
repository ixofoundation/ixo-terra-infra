# Matrix ingress: JSON compression and CORS preflight cache

`config/yml/helm_values/matrix-values.yml` sets `nginx.org/server-snippets` on the Synapse Ingress
(`<host>` and `matrix.<host>`, for example `devmx.ixo.earth` and `matrix.devmx.ixo.earth`):

```nginx
gzip on;
gzip_types application/json;
gzip_min_length 1024;
gzip_comp_level 5;
gzip_proxied any;
gzip_vary on;
add_header Access-Control-Max-Age 7200 always;
```

## What it does

- nginx gzips Synapse JSON responses of 1 KB or more, and only when the client sends
  `Accept-Encoding: gzip` on HTTP/1.1 or HTTP/2. Clients that don't ask get the same bytes as before.
- Media (images, files) is not `application/json`, so it is never touched and keeps `Content-Length`.
  A file uploaded with type `application/json` is gzipped like any other JSON.
- `gzip_proxied any`: without it nginx skips compression when the request has a `Via` header,
  for example a browser behind a corporate proxy. There is no shared cache in front of us
  (Cloudflare is DNS only), and `gzip_vary` adds `Vary: Accept-Encoding` anyway.
- `Access-Control-Max-Age: 7200` lets browsers reuse a CORS preflight for 2 hours (the Chrome
  cap) instead of sending an `OPTIONS` before most Matrix calls. Synapse still answers `OPTIONS`
  with its own CORS headers; nginx only adds this one header.
- Compressed responses have no `Content-Length` (chunked or HTTP/2 framing). Every client we
  found decompresses transparently and counts size limits on decoded bytes.
- In-cluster callers that use the Synapse service DNS (the rooms appservice, the k8s bots, the
  WhatsApp bridge) don't pass through the ingress and are unaffected.

## Things to know before editing it

- The annotation **replaces** the controller ConfigMap `server-snippets` for these two hosts
  (F5 NGINX Ingress Controller `internal/configs/annotations.go`). Today those are only
  `if ($host = ...)` redirects for other hosts. If you add a global server snippet that must
  also apply to Matrix, add it here too.
- A broken snippet makes every nginx reload fail. nginx keeps the last good config, but no
  ingress on that controller gets updates until the snippet is fixed, and a new controller
  pod can't start. Test any change with `nginx -t` in the controller image
  (`nginx/nginx-ingress:<version>`) before applying.
- No location in the generated Matrix server blocks has its own `add_header`, so the
  server-level header reaches every location. If one gets an `add_header` later, nginx stops
  inheriting ours there.

## Measured (Dec 2026)

- **Local benchmark.** A 1.3 MB sync-like body through `nginx/nginx-ingress:5.3.4` with the live
  devnet Matrix server block, one Apple Silicon core:
  - Mixed body (state and encrypted events): 1.31 MB → 584 KB at level 5.
  - Plaintext-heavy body: → 341 KB.
  - Encrypted-heavy body: → 781 KB.
- **CPU cost.** gzip adds about 9–33 ms of CPU per 1.3 MB response at level 5, against 7–9 ms
  for TLS and proxying without gzip.
  - Level 1 saves about 20% of the gzip CPU but sends about 5% more bytes.
  - Level 6 costs about 7% more CPU for 0.3% fewer bytes.
- **Traffic (ingress logs, one hour).** Almost all large JSON is `/messages?limit=100`, fetched by
  Workers, at about 1–1.4 MB each:
  - devnet: about 850 MB an hour;
  - testnet: about 145 MB an hour;
  - mainnet: about 225 MB an hour.
  - That is a few millicores of gzip CPU on ingress pods that use 10–30m against a 100m request.
    The controller has no CPU limit, and the HPA allows 2–3 pods.

## Test after an apply

```bash
H=devmx.ixo.earth   # testmx.ixo.earth, mx.ixo.earth
# JSON: gzip when asked, plain when not
curl -s -o /dev/null -D - -H 'Accept-Encoding: gzip' https://$H/_matrix/client/versions | grep -i 'content-encoding\|vary'
curl -s -o /dev/null -D - https://$H/_matrix/key/v2/server | grep -i 'content-encoding\|content-length'
# Preflight: Synapse CORS headers plus Access-Control-Max-Age: 7200
curl -s -o /dev/null -D - -X OPTIONS -H 'Origin: https://example.org' \
  -H 'Access-Control-Request-Method: GET' https://$H/_matrix/client/v3/sync
# Well-known and federation still answer
curl -s https://$H/.well-known/matrix/server; curl -s https://matrix.$H/_matrix/federation/v1/version
# Controller reloaded cleanly (no AddedOrUpdatedWithError)
kubectl -n matrix-synapse describe ingress matrix-synapse | tail -5
kubectl -n ingress-nginx logs deploy/nginx-ingress-controller --since=10m | grep -i 'emerg\|reload failed'
```

`/_matrix/client/versions` is under 1 KB on some hosts, so it may stay uncompressed. Use a
larger response (for example `/_matrix/client/v3/publicRooms` with a token) to see
`content-encoding: gzip`.

## Rollout and rollback

Merging changes nothing live. The values reach Argo only through a targeted Terraform apply
(see `docs/targeted-apply.md`), one network at a time: devnet, then testnet, then mainnet.

```bash
terraform plan  -var-file=terraform-aws-<net>-<env>.tfvars -target=module.matrix
terraform apply -var-file=terraform-aws-<net>-<env>.tfvars -target=module.matrix
```

The plan must show only the `nginx.org/server-snippets` lines inside the Argo Application's
Helm values. The Synapse pod checksums don't change, so Synapse doesn't restart.

To roll back, delete the `nginx.org/server-snippets` annotation (revert the PR) and re-apply
the same target for the affected network. The Ingress then gets the ConfigMap server snippets
again.
