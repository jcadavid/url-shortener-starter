# Conserva el generador de contraseña que ya está registrado
# en el estado de Terraform y que utiliza el usuario de PostgreSQL.
resource "random_password" "db_password" {
  length  = 24
  special = false
}

# Secretos ya creados manualmente en Google Cloud.
# Se importarán al estado de Terraform.
resource "google_secret_manager_secret" "db_password" {
  secret_id = "db-password"

  replication {
    auto {}
  }

  depends_on = [time_sleep.apis]
}

resource "google_secret_manager_secret" "shared_secret" {
  secret_id = "shared-secret"

  replication {
    auto {}
  }

  depends_on = [time_sleep.apis]
}
