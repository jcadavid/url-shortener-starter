
locals {
  servicios = toset(["backend", "frontend"])

  source_dirs = {
    backend  = abspath("${path.module}/../app/backend")
    frontend = abspath("${path.module}/../app/frontend")
  }

  source_files = {
    for s in local.servicios : s => sort(tolist(setunion(
      fileset(local.source_dirs[s], "*"),
      fileset(local.source_dirs[s], "**/*")
    )))
  }

  source_hashes = {
    for s in local.servicios : s => substr(sha256(join("\n", [
      for f in local.source_files[s] :
      format("%s:%s", f, filesha256("${local.source_dirs[s]}/${f}"))
    ])), 0, 12)
  }

  image_tags = {
    for s in local.servicios :
    s => var.image_tag != "" ? var.image_tag : local.source_hashes[s]
  }

  imagen = {
    for s in local.servicios :
    s => "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app.repository_id}/${s}:${local.image_tags[s]}"
  }
}

resource "google_artifact_registry_repository" "app" {
  location      = var.region
  repository_id = "acortador"
  format        = "DOCKER"

  depends_on = [time_sleep.apis]
}

resource "google_storage_bucket" "build_sources" {
  name                        = "${var.project_id}-build-sources"
  location                    = var.region
  force_destroy               = true
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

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

resource "terraform_data" "image" {
  for_each = var.build_images ? local.servicios : toset([])

  triggers_replace = [
    local.imagen[each.key]
  ]

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]

    command = <<-EOT
      set -euo pipefail

      gcloud builds submit "${local.source_dirs[each.key]}" \
        --project="${var.project_id}" \
        --region="${var.region}" \
        --config="${path.module}/cloudbuild.yaml" \
        --substitutions="_IMAGE=${local.imagen[each.key]}" \
        --service-account="projects/${var.project_id}/serviceAccounts/${google_service_account.build.email}" \
        --gcs-source-staging-dir="gs://${google_storage_bucket.build_sources.name}/source"
    EOT
  }

  depends_on = [time_sleep.build_iam]
}
