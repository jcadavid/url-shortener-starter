resource "google_sql_database_instance" "pg" {
  name                = "acortador-pg"
  database_version    = "POSTGRES_15"
  region              = var.region
  deletion_protection = false

  settings {
    tier              = "db-f1-micro"
    edition           = "ENTERPRISE"
    availability_type = "ZONAL"
    disk_size         = 10
    disk_autoresize   = true

    backup_configuration {
      enabled = false
    }

    ip_configuration {
      ipv4_enabled = true
      ssl_mode     = "ALLOW_UNENCRYPTED_AND_ENCRYPTED"
    }
  }

  depends_on = [time_sleep.apis]
}

resource "google_sql_database" "shortener" {
  name     = "shortener"
  instance = google_sql_database_instance.pg.name
}

resource "google_sql_user" "shortener" {
  name     = "shortener"
  instance = google_sql_database_instance.pg.name
  password = random_password.db_password.result
}
