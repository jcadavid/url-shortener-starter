# Contraseña PostgreSQL existente y reutilizable.
resource "random_password" "db_password" {
  length  = 24
  special = false
}

# En instalaciones nuevas se genera un secreto compartido efímero.
ephemeral "random_password" "shared_secret" {
  length  = 48
  special = false
}

# Secreto de la contraseña de PostgreSQL.
resource "google_secret_manager_secret" "db_password" {
  secret_id = "db-password"

  replication {
    auto {}
  }

  depends_on = [time_sleep.apis]
}

resource "google_secret_manager_secret_version" "db_password" {
  secret                 = google_secret_manager_secret.db_password.id
  secret_data_wo         = random_password.db_password.result
  secret_data_wo_version = 1
  deletion_policy        = "DELETE"

  lifecycle {
    ignore_changes = [
      secret_data_wo,
      secret_data_wo_version
    ]
  }
}

# Secreto compartido entre frontend y backend.
resource "google_secret_manager_secret" "shared_secret" {
  secret_id = "shared-secret"

  replication {
    auto {}
  }

  depends_on = [time_sleep.apis]
}

resource "google_secret_manager_secret_version" "shared_secret" {
  secret                 = google_secret_manager_secret.shared_secret.id
  secret_data_wo         = ephemeral.random_password.shared_secret.result
  secret_data_wo_version = 1
  deletion_policy        = "DELETE"

  lifecycle {
    ignore_changes = [
      secret_data_wo,
      secret_data_wo_version
    ]
  }
}
