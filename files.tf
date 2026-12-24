locals {
  files = merge(flatten([
    for branch_name, branch_config in var.repo_config.branches : {
      for file in branch_config.files : "${branch_name}_${file.file}" => merge(file, {
        branch = branch_name
      })
    }
  ])...)
}

# Removing the files from the configuration would delete them
data "github_repository_file" "current" {
  for_each = {
    for key, file in local.files : key => file if !var.repo_config.update_files
  }

  repository = var.repo_name
  branch     = each.value.branch
  file       = each.value.file
}

resource "github_repository_file" "file" {
  for_each = merge(
    {
      for key, file in local.files : key => file if var.repo_config.update_files
    },
    {
      for key, current in data.github_repository_file.current : key => merge(local.files[key], {
        content = current.content
      }) if current.content != null
    }
  )

  repository          = github_repository.this.name
  branch              = each.value.branch
  file                = each.value.file
  content             = each.value.content
  commit_message      = "Managed by Terraform (github_repo: file ${each.value.file})"
  overwrite_on_create = true

  depends_on = [github_branch_protection.this]

  lifecycle {
    create_before_destroy = true
  }
}
