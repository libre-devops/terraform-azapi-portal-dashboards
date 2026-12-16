output "display_names" {
  description = "Map of dashboard key to the title the portal shows."
  value       = module.dashboards.display_names
}

output "ids" {
  description = "Map of dashboard key to resource id."
  value       = module.dashboards.ids
}

output "names" {
  description = "Map of dashboard key to resource name."
  value       = module.dashboards.names
}
