resource "github_repository" "this" {
  name        = var.name
  description = var.description
  visibility  = var.visibility
  auto_init   = true
  has_issues  = true # prd approvals are GitHub issues

  # terraform destroy archives the repo instead of deleting it
  archive_on_destroy = true
}

resource "github_actions_variable" "this" {
  for_each = var.actions_variables

  repository    = github_repository.this.name
  variable_name = each.key
  value         = each.value
}

resource "github_repository_file" "seed" {
  for_each = var.files

  repository          = github_repository.this.name
  branch              = "main"
  file                = each.key
  content             = each.value
  commit_message      = "Add ${each.key}"
  overwrite_on_create = true

  lifecycle {
    ignore_changes = [content]
  }
}

locals {
  workflow_callers = length(var.terraform_envs) == 0 ? {} : {
    ".github/workflows/terraform.yml" = templatefile("${path.module}/templates/terraform.yml.tftpl", {
      workflow_repo = var.central_workflow_repo
      workflow_ref  = var.central_workflow_ref
      envs          = var.terraform_envs
    })
  }
}

resource "terraform_data" "workflow_wait_for" {
  input = var.workflow_wait_for
}

# The caller is generated, so Terraform keeps it up to date
resource "github_repository_file" "workflow" {
  for_each = local.workflow_callers

  repository          = github_repository.this.name
  branch              = "main"
  file                = each.key
  content             = each.value
  commit_message      = "Add ${each.key}"
  overwrite_on_create = true

  depends_on = [
    github_repository_file.seed,
    github_actions_variable.this,
    terraform_data.workflow_wait_for,
  ]
}
