output "backend_service_url" {
  description = "Cloud Run URL for the nutrition proxy backend."
  value       = google_cloud_run_v2_service.backend.uri
}

output "web_service_url" {
  description = "Cloud Run URL for the Flutter Web frontend."
  value       = google_cloud_run_v2_service.web.uri
}

output "backend_service_account_email" {
  description = "Least-privilege service account email for backend runtime."
  value       = google_service_account.backend_runtime.email
}
