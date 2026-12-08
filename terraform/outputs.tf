output "project_id" {
  value = var.project_id
}

output "frontend_url" {
  description = "URL pública del frontend (va en ENTREGA.yaml)."
  value       = google_cloud_run_v2_service.frontend.uri
}

output "backend_url" {
  description = "URL del backend: sin X-Shared-Secret responde 401."
  value       = google_cloud_run_v2_service.backend.uri
}
