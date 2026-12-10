# Backend existente.
resource "google_cloud_run_v2_service" "backend" {
  name                 = "backend"
  location             = var.region
  ingress              = "INGRESS_TRAFFIC_ALL"
  deletion_protection  = false
  invoker_iam_disabled = false

  lifecycle {
    ignore_changes = [
      template[0].containers[0].resources[0].limits["cpu"],
      client,
      client_version,
    ]
  }

  template {
    service_account = google_service_account.backend.email

    scaling {
      min_instance_count = 0
      max_instance_count = var.max_instances
    }

    volumes {
      name = "cloudsql"

      cloud_sql_instance {
        instances = [google_sql_database_instance.pg.connection_name]
      }
    }

    containers {
      image = local.imagen["backend"]

      ports {
        container_port = 8080
      }

      resources {
        cpu_idle = true

        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
      }

      env {
        name  = "DB_HOST"
        value = "/cloudsql/${google_sql_database_instance.pg.connection_name}"
      }

      env {
        name  = "DB_NAME"
        value = google_sql_database.shortener.name
      }

      env {
        name  = "DB_USER"
        value = google_sql_user.shortener.name
      }

      env {
        name = "DB_PASSWORD"

        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.db_password.secret_id
            version = google_secret_manager_secret_version.db_password.version
          }
        }
      }

      env {
        name = "SHARED_SECRET"

        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.shared_secret.secret_id
            version = google_secret_manager_secret_version.shared_secret.version
          }
        }
      }

      volume_mounts {
        name       = "cloudsql"
        mount_path = "/cloudsql"
      }

      dynamic "startup_probe" {
        for_each = [var.startup_probe_type]

        content {
          # HTTP: si el contenedor aún no escucha, el intento falla al instante; hacen falta varios.
          # TCP: los valores por defecto de Cloud Run (un intento que espera hasta 240 s).
          failure_threshold = var.startup_probe_type == "http" ? 48 : 1
          period_seconds    = var.startup_probe_type == "http" ? 5 : 240
          timeout_seconds   = var.startup_probe_type == "http" ? 5 : 240

          dynamic "http_get" {
            for_each = var.startup_probe_type == "http" ? [1] : []

            content {
              path = "/health"
              port = 8080
            }
          }

          dynamic "tcp_socket" {
            for_each = var.startup_probe_type == "tcp" ? [1] : []

            content {
              port = 8080
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_iam_member.backend_db_password,
    google_secret_manager_secret_iam_member.backend_shared_secret,
    google_project_iam_member.backend_sql,
    terraform_data.image,
  ]
}

# Frontend existente.
resource "google_cloud_run_v2_service" "frontend" {
  name                 = "frontend"
  location             = var.region
  ingress              = "INGRESS_TRAFFIC_ALL"
  deletion_protection  = false
  invoker_iam_disabled = false

  lifecycle {
    ignore_changes = [
      template[0].containers[0].resources[0].limits["cpu"],
      client,
      client_version,
    ]
  }

  template {
    service_account = google_service_account.frontend.email

    scaling {
      min_instance_count = 0
      max_instance_count = var.max_instances
    }

    containers {
      image = local.imagen["frontend"]

      ports {
        container_port = 8080
      }

      resources {
        cpu_idle = true

        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
      }

      env {
        name  = "BACKEND_URL"
        value = google_cloud_run_v2_service.backend.uri
      }

      env {
        name = "SHARED_SECRET"

        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.shared_secret.secret_id
            version = google_secret_manager_secret_version.shared_secret.version
          }
        }
      }

      dynamic "startup_probe" {
        for_each = [var.startup_probe_type]

        content {
          # HTTP: si el contenedor aún no escucha, el intento falla al instante; hacen falta varios.
          # TCP: los valores por defecto de Cloud Run (un intento que espera hasta 240 s).
          failure_threshold = var.startup_probe_type == "http" ? 48 : 1
          period_seconds    = var.startup_probe_type == "http" ? 5 : 240
          timeout_seconds   = var.startup_probe_type == "http" ? 5 : 240

          dynamic "http_get" {
            for_each = var.startup_probe_type == "http" ? [1] : []

            content {
              path = "/health"
              port = 8080
            }
          }

          dynamic "tcp_socket" {
            for_each = var.startup_probe_type == "tcp" ? [1] : []

            content {
              port = 8080
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_iam_member.frontend_shared_secret,
    terraform_data.image,
  ]
}

# Se conserva el acceso público que ya tienen ambos servicios.
resource "google_cloud_run_v2_service_iam_member" "backend_public" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.backend.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

resource "google_cloud_run_v2_service_iam_member" "frontend_public" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.frontend.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}
