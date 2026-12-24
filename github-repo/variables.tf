variable "name" {
  type        = string
  description = "Repository name"
}

variable "description" {
  type    = string
  default = ""
}

variable "visibility" {
  type    = string
  default = "private"
}

variable "actions_variables" {
  type        = map(string)
  description = "GitHub Actions variables, keyed by name"
  default     = {}
}

variable "files" {
  type        = map(string)
  description = "Files to seed, as path => content. Written once; later edits in the repo are kept."
  default     = {}
}

variable "central_workflow_repo" {
  type        = string
  description = "Repo holding the reusable workflows, as owner/name"
}

variable "central_workflow_ref" {
  type        = string
  description = "Tag or branch of the central workflows to call"
  default     = "v1"
}

variable "terraform_envs" {
  type        = list(string)
  description = "Folders under environments/. When not empty, the repo gets a caller for the central terraform workflow."
  default     = []
}

variable "workflow_wait_for" {
  type        = any
  description = "Values from outside the module that must exist before the workflow caller is added"
  default     = null
}
