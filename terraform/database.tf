# Sufijo aleatorio: GCP no deja reutilizar el nombre de una instancia borrada durante unos días,
# y así destroy + apply funciona sin esperar.
resource "random_id" "db_suffix" {
  byte_length = 3
}

resource "google_sql_database_instance" "main" {
  name             = "shortener-db-${random_id.db_suffix.hex}"
  database_version = "POSTGRES_15"
  region           = var.region

  # Es un ejercicio: se tiene que poder destruir con terraform destroy
  deletion_protection = false

  settings {
    tier              = var.db_tier
    edition           = "ENTERPRISE"
    availability_type = "ZONAL"
    disk_size         = 10
    disk_autoresize   = false

    backup_configuration {
      enabled = false
    }

    # IP pública sin redes autorizadas: nadie entra por red directa.
    # Cloud Run se conecta por el conector de Cloud SQL (socket Unix en /cloudsql/...), con IAM.
    ip_configuration {
      ipv4_enabled = true
      ssl_mode     = "ENCRYPTED_ONLY"
    }
  }

  depends_on = [time_sleep.apis]
}

resource "google_sql_database" "app" {
  name     = "shortener"
  instance = google_sql_database_instance.main.name
}

resource "google_sql_user" "app" {
  name     = "shortener"
  instance = google_sql_database_instance.main.name
  password = random_password.db.result
}
