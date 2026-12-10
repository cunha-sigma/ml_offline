variable "name" {
  type = string
}

resource "aws_ecr_repository" "api" {
  name                 = var.name
  image_tag_mutability = "IMMUTABLE"
}

output "repository_url" {
  value = aws_ecr_repository.api.repository_url
}
