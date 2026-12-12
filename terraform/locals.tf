locals {
  name      = "${var.project_name}-${var.environment}"
  db_port   = 5432
  nat_count = var.single_nat_gateway ? 1 : 2
  azs       = slice(data.aws_availability_zones.available.names, 0, 2)

  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
    Course      = "aws-final-project"
  }
}
