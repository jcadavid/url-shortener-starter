# Una cuenta de servicio por pieza, cada una con lo mínimo que necesita.

resource "google_service_account" "backend" {
  account_id   = "shortener-backend"
  display_name = "Backend del acortador (Cloud Run)"
  depends_on   = [time_sleep.apis]
}

resource "google_service_account" "frontend" {
  account_id   = "shortener-frontend"
  display_name = "Frontend del acortador (Cloud Run)"
  depends_on   = [time_sleep.apis]
}

resource "google_service_account" "build" {
  account_id   = "shortener-build"
  display_name = "Construcción de imágenes (Cloud Build)"
  depends_on   = [time_sleep.apis]
}

# Backend: lee sus dos secretos y se conecta a Cloud SQL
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

resource "google_project_iam_member" "backend_cloudsql" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = google_service_account.backend.member
}

# Frontend: solo el secreto compartido
resource "google_secret_manager_secret_iam_member" "frontend_shared_secret" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.frontend.member
}

# Cloud Build: leer el código subido, publicar imágenes y escribir logs
resource "google_storage_bucket_iam_member" "build_sources" {
  bucket = google_storage_bucket.build_sources.name
  role   = "roles/storage.objectViewer"
  member = google_service_account.build.member
}

resource "google_artifact_registry_repository_iam_member" "build_writer" {
  location   = google_artifact_registry_repository.app.location
  repository = google_artifact_registry_repository.app.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.build.member
}

resource "google_project_iam_member" "build_logs" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = google_service_account.build.member
}

# Los permisos IAM tardan en propagarse; la primera construcción espera esto
resource "time_sleep" "build_iam" {
  depends_on = [
    google_storage_bucket_iam_member.build_sources,
    google_artifact_registry_repository_iam_member.build_writer,
    google_project_iam_member.build_logs,
  ]
  create_duration = "60s"
}
