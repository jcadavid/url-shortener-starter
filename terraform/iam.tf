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
