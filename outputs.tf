output "display_names" {
  description = "Map of dashboard key to the title the portal shows (its hidden-title tag)."
  value       = { for k, v in azapi_resource.this : k => v.tags["hidden-title"] }
}

output "ids" {
  description = "Map of dashboard key to its resource id, for role assignments that share it."
  value       = { for k, v in azapi_resource.this : k => v.id }
}

output "names" {
  description = "Map of dashboard key to its resource name."
  value       = { for k, v in azapi_resource.this : k => v.name }
}

output "tags" {
  description = "Map of dashboard key to its tags, hidden-title included."
  value       = { for k, v in azapi_resource.this : k => v.tags }
}
