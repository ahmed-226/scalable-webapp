data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_launch_template" "app" {
  name          = "${local.name}-lt"
  image_id      = data.aws_ssm_parameter.al2023.value
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.app.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2.name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 8
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/app/user_data.sh.tftpl", {
    region        = var.aws_region
    repo_url      = var.app_repo_url
    app_branch    = var.app_branch
    db_host       = aws_db_instance.this.address
    db_port       = local.db_port
    db_name       = var.db_name
    db_user       = var.db_username
    db_secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn
  }))

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "${local.name}-app"
    }
  }

  update_default_version = true

  tags = {
    Name = "${local.name}-launch-template"
  }
}

resource "aws_autoscaling_group" "this" {
  name = "${local.name}-asg"

  vpc_zone_identifier = aws_subnet.private[*].id

  min_size         = var.asg_min
  desired_capacity = var.asg_desired
  max_size         = var.asg_max

  target_group_arns = [aws_lb_target_group.app.arn]

  health_check_type         = "ELB"
  health_check_grace_period = 600
  default_instance_warmup   = 600

  enabled_metrics = [
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupTotalInstances",
  ]

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${local.name}-app"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = var.project_name
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  depends_on = [
    aws_db_instance.this,
    aws_iam_role_policy.db_secret_read,
    aws_iam_role_policy_attachment.ssm,
    aws_lb_listener.http,
  ]
}

resource "aws_autoscaling_policy" "cpu" {
  name                   = "${local.name}-cpu-target-tracking"
  autoscaling_group_name = aws_autoscaling_group.this.name
  policy_type            = "TargetTrackingScaling"

  estimated_instance_warmup = 300

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 50
  }
}

resource "aws_autoscaling_policy" "requests" {
  count = var.enable_step_scaling ? 1 : 0

  name                    = "${local.name}-requests-step"
  autoscaling_group_name  = aws_autoscaling_group.this.name
  policy_type             = "StepScaling"
  adjustment_type         = "ChangeInCapacity"
  metric_aggregation_type = "Average"
  # Note: cooldown is only supported for SimpleScaling policies, not StepScaling.

  step_adjustment {
    metric_interval_lower_bound = 0
    metric_interval_upper_bound = 800
    scaling_adjustment          = 1
  }

  step_adjustment {
    metric_interval_lower_bound = 800
    scaling_adjustment          = 2
  }
}

resource "aws_cloudwatch_metric_alarm" "requests_high" {
  count = var.enable_step_scaling ? 1 : 0

  alarm_name          = "${local.name}-requests-per-target-high"
  alarm_description   = "ALB requests per target are above the step-scaling threshold"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "RequestCountPerTarget"
  statistic           = "Average"
  period              = 60
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  threshold           = 1200
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.this.arn_suffix
    TargetGroup  = aws_lb_target_group.app.arn_suffix
  }

  alarm_actions = [aws_autoscaling_policy.requests[0].arn]
}
