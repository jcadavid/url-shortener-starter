
# En proyectos nuevos se genera un nombre diferente para cada instalación.
# En el proyecto ya existente se conserva el nombre mediante una variable.
resource "random_id" "db_suffix" {
  count       = var.db_instance_name_override == "" ? 1 : 0
  byte_length = 4
}

locals {
  db_instance_name = var.db_instance_name_override != "" ? var.db_instance_name_override : "acortador-pg-${random_id.db_suffix[0].hex}"
}

resource "google_sql_database_instance" "pg" {
  name                = local.db_instance_name
  database_version    = "POSTGRES_15"
  region              = var.region
  deletion_protection = false

  settings {
    tier              = var.db_tier
    edition           = "ENTERPRISE"
    availability_type = "ZONAL"
    disk_size         = 10
    disk_autoresize   = true

    backup_configuration {
      enabled = false
    }

    ip_configuration {
      ipv4_enabled = true
      ssl_mode     = var.db_ssl_mode
    }
  }

  depends_on = [time_sleep.apis]
}

# ABANDON: al destruir no se borran uno por uno; desaparecen con la instancia. PostgreSQL no deja
# borrar el usuario mientras sea dueño de la tabla links, y eso haría fallar terraform destroy.
resource "google_sql_database" "shortener" {
  name            = "shortener"
  instance        = google_sql_database_instance.pg.name
  deletion_policy = "ABANDON"
}

resource "google_sql_user" "shortener" {
  name            = "shortener"
  instance        = google_sql_database_instance.pg.name
  password        = random_password.db_password.result
  deletion_policy = "ABANDON"
}
