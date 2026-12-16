output "ids" {
  description = "Map of dashboard key to resource id."
  value       = module.dashboards.ids
}

output "names" {
  description = "Map of dashboard key to resource name."
  value       = module.dashboards.names
}
