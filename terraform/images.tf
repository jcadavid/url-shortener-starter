# Las imágenes se construyen en Cloud Build (no hace falta Docker local, y salen en amd64,
# que es lo que ejecuta Cloud Run). Se reconstruyen solo cuando cambia el código del servicio:
# la etiqueta de la imagen es un hash de sus archivos.

locals {
  app_dir   = abspath("${path.module}/../app")
  servicios = toset(["backend", "frontend"])

  hash_fuentes = {
    for s in local.servicios : s => sha1(join("", [
      for f in sort(fileset("${local.app_dir}/${s}", "**")) :
      filesha1("${local.app_dir}/${s}/${f}")
      if !startswith(f, "tests/") && !strcontains(f, "__pycache__") && !endswith(f, ".pyc")
    ]))
  }

  imagen = {
    for s in local.servicios :
    s => "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app.repository_id}/${s}:${substr(local.hash_fuentes[s], 0, 12)}"
  }
}

resource "google_artifact_registry_repository" "app" {
  location      = var.region
  repository_id = "shortener"
  format        = "DOCKER"
  description   = "Imágenes del acortador de enlaces"

  depends_on = [time_sleep.apis]
}

# Bucket propio para el código que sube Cloud Build; se vacía solo a los 7 días
resource "google_storage_bucket" "build_sources" {
  name                        = "${var.project_id}-build-sources"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true

  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [time_sleep.apis]
}

resource "terraform_data" "imagen" {
  for_each = local.servicios

  triggers_replace = local.imagen[each.key]

  provisioner "local-exec" {
    command = join(" ", [
      "gcloud builds submit '${local.app_dir}/${each.key}'",
      "--project='${var.project_id}'",
      "--region='${var.region}'",
      "--config='${abspath(path.module)}/cloudbuild.yaml'",
      "--substitutions='_IMAGE=${local.imagen[each.key]}'",
      "--service-account='${google_service_account.build.id}'",
      "--gcs-source-staging-dir='gs://${google_storage_bucket.build_sources.name}/source'",
      "--quiet",
    ])
  }

  depends_on = [time_sleep.build_iam]
}
