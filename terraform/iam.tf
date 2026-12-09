resource "google_service_account" "backend" {
  account_id   = "sa-backend"
  display_name = "Runtime del backend"
  depends_on   = [time_sleep.apis]
}

resource "google_service_account" "frontend" {
  account_id   = "sa-frontend"
  display_name = "Runtime del frontend"
  depends_on   = [time_sleep.apis]
}

resource "google_secret_manager_secret_iam_member" "backend_db_password" {
  secret_id = google_secret_manager_secret.db_password.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.backend.member
}

resource "google_secret_manager_secret_iam_member" "backend_shared_secret" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.backend.member
}

resource "google_project_iam_member" "backend_sql" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = google_service_account.backend.member
}

resource "google_secret_manager_secret_iam_member" "frontend_shared_secret" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.frontend.member
}


# Cuenta de servicio exclusiva para Cloud Build.
resource "google_service_account" "build" {
  account_id   = "sa-build"
  display_name = "Construcción de imágenes Docker"

  depends_on = [time_sleep.apis]
}

# Espera a que la cuenta de servicio esté disponible.
resource "time_sleep" "build_sa_ready" {
  depends_on      = [google_service_account.build]
  create_duration = "30s"
}

# Permite escribir los logs de construcción.
resource "google_project_iam_member" "build_logs_writer" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = google_service_account.build.member

  depends_on = [time_sleep.build_sa_ready]
}

# Permite leer el código fuente almacenado temporalmente.
resource "google_storage_bucket_iam_member" "build_source_reader" {
  bucket = google_storage_bucket.build_sources.name
  role   = "roles/storage.objectViewer"
  member = google_service_account.build.member

  depends_on = [time_sleep.build_sa_ready]
}

# Permite publicar imágenes en el repositorio de la aplicación.
resource "google_artifact_registry_repository_iam_member" "build_writer" {
  project    = var.project_id
  location   = var.region
  repository = google_artifact_registry_repository.app.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.build.member

  depends_on = [time_sleep.build_sa_ready]
}

# Permite al usuario que ejecuta Terraform subir los archivos fuente.
resource "google_storage_bucket_iam_member" "build_source_uploader" {
  bucket = google_storage_bucket.build_sources.name
  role   = "roles/storage.objectCreator"
  member = var.build_invoker_member
}

# Permite al usuario ejecutar builds usando la cuenta de servicio.
resource "google_service_account_iam_member" "build_invoker" {
  service_account_id = google_service_account.build.name
  role               = "roles/iam.serviceAccountUser"
  member             = var.build_invoker_member

  depends_on = [time_sleep.build_sa_ready]
}

# Espera a que los permisos se propaguen antes de construir.

# Permite al usuario enviar y consultar construcciones de Cloud Build.
resource "google_project_iam_member" "build_invoker_cloudbuild" {
  project = var.project_id
  role    = "roles/cloudbuild.builds.editor"
  member  = var.build_invoker_member
}

resource "time_sleep" "build_iam" {
  depends_on = [
    google_project_iam_member.build_logs_writer,
    google_storage_bucket_iam_member.build_source_reader,
    google_storage_bucket_iam_member.build_source_uploader,
    google_artifact_registry_repository_iam_member.build_writer,
    google_service_account_iam_member.build_invoker,
    google_project_iam_member.build_invoker_cloudbuild,
  ]

  create_duration = "30s"
}
