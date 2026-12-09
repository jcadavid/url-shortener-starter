locals {
  servicios = toset(["backend", "frontend"])

  imagen = {
    for s in local.servicios :
    s => "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app.repository_id}/${s}:${var.image_tag}"
  }
}

resource "google_artifact_registry_repository" "app" {
  location      = var.region
  repository_id = "acortador"
  format        = "DOCKER"

  depends_on = [time_sleep.apis]
}
