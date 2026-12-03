# ==============================================================================
# PHASE 6: KUBERNETES WORKLOADS (DEPLOYMENT, NODEPORT SERVICE & NETWORK POLICY)
# ==============================================================================

resource "kubernetes_namespace_v1" "de_project" {
  count = var.enable_eks ? 1 : 0

  metadata {
    name = "de-project"
    labels = {
      name  = "de-project"
      phase = "phase-6"
    }
  }

  depends_on = [
    module.eks,
    module.database,
  ]
}

resource "kubernetes_secret_v1" "rds_credentials" {
  count = var.enable_eks ? 1 : 0

  metadata {
    name      = "rds-credentials"
    namespace = kubernetes_namespace_v1.de_project[0].metadata[0].name
  }

  data = {
    DB_HOST     = module.database.db_address
    DB_USER     = "admin"
    DB_PASSWORD = var.db_password
    DB_NAME     = "DEProjectDB"
  }

  type = "Opaque"
}

resource "kubernetes_deployment_v1" "flask_app" {
  count = var.enable_eks ? 1 : 0

  metadata {
    name      = "de-project-flask"
    namespace = kubernetes_namespace_v1.de_project[0].metadata[0].name
    labels = {
      app = "de-project-flask"
    }
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        app = "de-project-flask"
      }
    }

    template {
      metadata {
        labels = {
          app = "de-project-flask"
        }
      }

      spec {
        automount_service_account_token = false

        security_context {
          run_as_non_root = true
          run_as_user     = 10001
          run_as_group    = 10001
          fs_group        = 10001
        }

        container {
          name              = "flask-app"
          image             = var.app_image
          image_pull_policy = "Always"

          port {
            container_port = 5000
          }

          env_from {
            secret_ref {
              name = kubernetes_secret_v1.rds_credentials[0].metadata[0].name
            }
          }

          resources {
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
            limits = {
              cpu    = "250m"
              memory = "256Mi"
            }
          }

          security_context {
            allow_privilege_escalation = false
            capabilities {
              drop = ["ALL"]
            }
          }

          liveness_probe {
            http_get {
              path = "/health"
              port = 5000
            }
            initial_delay_seconds = 10
            period_seconds        = 10
          }

          readiness_probe {
            http_get {
              path = "/health"
              port = 5000
            }
            initial_delay_seconds = 5
            period_seconds        = 5
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "flask_nodeport" {
  count = var.enable_eks ? 1 : 0

  metadata {
    name      = "de-project-flask-svc"
    namespace = kubernetes_namespace_v1.de_project[0].metadata[0].name
  }

  spec {
    type = "NodePort"

    selector = {
      app = "de-project-flask"
    }

    port {
      name        = "http"
      port        = 5000
      target_port = 5000
      node_port   = 30500
    }
  }
}

resource "kubernetes_network_policy_v1" "flask_zero_trust" {
  count = var.enable_eks ? 1 : 0

  metadata {
    name      = "flask-zero-trust"
    namespace = kubernetes_namespace_v1.de_project[0].metadata[0].name
  }

  spec {
    pod_selector {
      match_labels = {
        app = "de-project-flask"
      }
    }

    policy_types = ["Ingress", "Egress"]

    ingress {
      from {
        ip_block {
          cidr = "10.0.0.0/16"
        }
      }
      ports {
        port     = "5000"
        protocol = "TCP"
      }
    }

    egress {
      to {
        ip_block {
          cidr = "10.0.0.0/16"
        }
      }
      ports {
        port     = "3306"
        protocol = "TCP"
      }
    }

    egress {
      ports {
        port     = "53"
        protocol = "UDP"
      }
      ports {
        port     = "53"
        protocol = "TCP"
      }
    }
  }
}
