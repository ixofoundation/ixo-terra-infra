resource "kubernetes_namespace_v1" "cert_manager" {
  metadata {
    name = "cert-manager"
  }
}

resource "kubernetes_namespace_v1" "ingress_nginx" {
  metadata {
    name = "ingress-nginx"
  }
}

resource "kubernetes_namespace_v1" "redis" {
  metadata {
    name = "redis"
  }
}

# Order guards for the PGO removal; every PGO target pulls this namespace in.
resource "kubernetes_namespace_v1" "postgres_operator" {
  metadata {
    name = "postgres-operator"
  }
  lifecycle {
    precondition {
      condition     = !local.pg_secrets_vault || local.pg_users_vault
      error_message = "rds_move.pg_secrets = \"vault\" needs pg_users_vault = true."
    }
    precondition {
      condition     = !local.rds_move.pgo_removed || local.pg_secrets_vault
      error_message = "rds_move.pgo_removed needs pg_secrets = \"vault\" applied first; the apps still read PGO passwords."
    }
    precondition {
      condition     = !local.rds_move.pgo_operator_removed || local.rds_move.pgo_removed
      error_message = "rds_move.pgo_operator_removed needs pgo_removed, applied in an earlier run."
    }
  }
}

resource "kubernetes_namespace_v1" "prometheus_stack" {
  metadata {
    name = "prometheus"
  }
}

resource "kubernetes_namespace_v1" "external_dns" {
  metadata {
    name = "external-dns"
  }
}

resource "kubernetes_namespace_v1" "dex" {
  metadata {
    name = "dex"
  }
}

resource "kubernetes_namespace_v1" "vault" {
  metadata {
    name = "vault"
  }
}

resource "kubernetes_namespace_v1" "loki" {
  metadata {
    name = "loki"
  }
}

resource "kubernetes_namespace_v1" "prometheus_blackbox_exporter" {
  metadata {
    name = "prometheus-blackbox-exporter"
  }
}

resource "kubernetes_namespace_v1" "tailscale" {
  metadata {
    name = "tailscale"
  }
}

resource "kubernetes_namespace_v1" "matrix" {
  metadata {
    name = var.pg_matrix.namespace
  }
}

resource "kubernetes_namespace_v1" "nfs_provisioner" {
  metadata {
    name = "nfs"
  }
}

resource "kubernetes_namespace_v1" "metrics_server" {
  metadata {
    name = "metrics-server"
  }
}

resource "kubernetes_namespace_v1" "vpa" {
  metadata {
    name = "vpa"
  }
}

resource "kubernetes_namespace_v1" "uptime_kuma" {
  metadata {
    name = "uptime-kuma"
  }
}

resource "kubernetes_namespace_v1" "chromadb" {
  metadata {
    name = "chromadb"
  }
}

resource "kubernetes_namespace_v1" "ghost" {
  metadata {
    name = "ghost"
  }
}

resource "kubernetes_namespace_v1" "neo4j" {
  metadata {
    name = "neo4j"
  }
}

resource "kubernetes_namespace_v1" "matrix_livekit" {
  metadata {
    name = "matrix-livekit"
  }
}

resource "kubernetes_namespace_v1" "falco_security" {
  metadata {
    name = "falco-security"
  }
}

resource "kubernetes_namespace_v1" "surrealdb" {
  metadata {
    name = "surrealdb"
  }
}

resource "kubernetes_namespace_v1" "descheduler" {
  metadata {
    name = "descheduler"
  }
}

resource "kubernetes_namespace_v1" "searxng" {
  count = var.environments[terraform.workspace].application_configs["searxng"].enabled ? 1 : 0
  metadata {
    name = "searxng"
  }
}

resource "kubernetes_namespace_v1" "vault_argocd_watcher" {
  metadata {
    name = "vault-argocd-watcher"
  }
}

resource "kubernetes_namespace_v1" "external_secrets" {
  metadata {
    name = "external-secrets"
  }
}

resource "kubernetes_namespace_v1" "reloader" {
  metadata {
    name = "reloader"
  }
}