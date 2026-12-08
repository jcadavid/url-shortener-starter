# Acceso del evaluador (sección 5 del README): exactamente estos dos roles, ni más ni menos.
# - roles/viewer: leer la infraestructura y el state.
# - roles/resourcemanager.projectDeleter: borrar el proyecto al terminar la evaluación.
# No se le da acceso a leer secretos (roles/secretmanager.secretAccessor) ni roles amplios.

locals {
  evaluador = "user:vdrestrepot@unal.edu.co"
  roles_evaluador = toset([
    "roles/viewer",
    "roles/resourcemanager.projectDeleter",
  ])
}

# google_project_iam_member es aditivo: no toca los demás miembros del proyecto
resource "google_project_iam_member" "evaluador" {
  for_each = local.roles_evaluador

  project = var.project_id
  role    = each.value
  member  = local.evaluador
}
