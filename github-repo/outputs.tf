output "name" {
  value = github_repository.this.name
}

output "repo_id" {
  description = "Numeric repository ID, used in OIDC subjects"
  value       = github_repository.this.repo_id
}
