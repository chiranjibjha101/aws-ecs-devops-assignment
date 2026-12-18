module "label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context = var.context
}

module "flow_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["flow", "logs"]
}

module "events_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["ecs", "events"]
}

module "alerts_label" {
  source  = "cloudposse/label/null"
  version = "0.25.0"

  context    = var.context
  attributes = ["alerts"]
}

locals {
  log_groups = {
    vpc_flow = {
      name = "/vpc/${module.flow_label.id}"
    }
    ecs_events = {
      name = "/ecs/${module.events_label.id}"
    }
  }

  alarms = {
    alb_5xx = {
      description         = "ALB target 5XX errors exceeded threshold."
      namespace           = "AWS/ApplicationELB"
      metric_name         = "HTTPCode_Target_5XX_Count"
      statistic           = "Sum"
      extended_statistic  = null
      period              = 60
      evaluation_periods  = 2
      threshold           = 5
      comparison_operator = "GreaterThanThreshold"
      treat_missing_data  = "notBreaching"
      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
    alb_high_latency = {
      description         = "ALB p95 target response time above 1s."
      namespace           = "AWS/ApplicationELB"
      metric_name         = "TargetResponseTime"
      statistic           = null
      extended_statistic  = "p95"
      period              = 60
      evaluation_periods  = 3
      threshold           = 1.0
      comparison_operator = "GreaterThanThreshold"
      treat_missing_data  = "notBreaching"
      dimensions = {
        LoadBalancer = var.alb_arn_suffix
      }
    }
    alb_unhealthy_hosts = {
      description         = "At least one ALB target is unhealthy."
      namespace           = "AWS/ApplicationELB"
      metric_name         = "UnHealthyHostCount"
      statistic           = "Maximum"
      extended_statistic  = null
      period              = 60
      evaluation_periods  = 2
      threshold           = 1
      comparison_operator = "GreaterThanOrEqualToThreshold"
      treat_missing_data  = "notBreaching"
      dimensions = {
        LoadBalancer = var.alb_arn_suffix
        TargetGroup  = var.target_group_arn_suffix
      }
    }
    ecs_high_cpu = {
      description         = "ECS service CPU utilization above 80%."
      namespace           = "AWS/ECS"
      metric_name         = "CPUUtilization"
      statistic           = "Average"
      extended_statistic  = null
      period              = 60
      evaluation_periods  = 3
      threshold           = 80
      comparison_operator = "GreaterThanThreshold"
      treat_missing_data  = "missing"
      dimensions = {
        ClusterName = var.ecs_cluster_name
        ServiceName = var.ecs_service_name
      }
    }
    ecs_high_memory = {
      description         = "ECS service memory utilization above 80%."
      namespace           = "AWS/ECS"
      metric_name         = "MemoryUtilization"
      statistic           = "Average"
      extended_statistic  = null
      period              = 60
      evaluation_periods  = 3
      threshold           = 80
      comparison_operator = "GreaterThanThreshold"
      treat_missing_data  = "missing"
      dimensions = {
        ClusterName = var.ecs_cluster_name
        ServiceName = var.ecs_service_name
      }
    }
    rds_high_cpu = {
      description         = "RDS CPU utilization above 80%."
      namespace           = "AWS/RDS"
      metric_name         = "CPUUtilization"
      statistic           = "Average"
      extended_statistic  = null
      period              = 60
      evaluation_periods  = 3
      threshold           = 80
      comparison_operator = "GreaterThanThreshold"
      treat_missing_data  = "missing"
      dimensions = {
        DBInstanceIdentifier = var.db_instance_id
      }
    }
    rds_low_storage = {
      description         = "RDS free storage space below 2 GiB."
      namespace           = "AWS/RDS"
      metric_name         = "FreeStorageSpace"
      statistic           = "Average"
      extended_statistic  = null
      period              = 300
      evaluation_periods  = 1
      threshold           = 2147483648
      comparison_operator = "LessThanThreshold"
      treat_missing_data  = "missing"
      dimensions = {
        DBInstanceIdentifier = var.db_instance_id
      }
    }
  }

  dashboards = {
    app_and_alb = {
      name = "${module.label.id}-app-alb"
      body = jsonencode({
        widgets = [
          {
            type   = "metric"
            x      = 0
            y      = 0
            width  = 12
            height = 6
            properties = {
              title   = "ALB Request Rate & HTTP Responses"
              region  = var.aws_region
              stat    = "Sum"
              period  = 60
              stacked = false
              metrics = [
                ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { label = "Requests" }],
                [".", "HTTPCode_Target_2XX_Count", ".", ".", { label = "2xx" }],
                [".", "HTTPCode_Target_4XX_Count", ".", ".", { label = "4xx" }],
                [".", "HTTPCode_Target_5XX_Count", ".", ".", { label = "Target 5xx" }],
                [".", "HTTPCode_ELB_5XX_Count", ".", ".", { label = "ELB 5xx" }],
              ]
            }
          },
          {
            type   = "metric"
            x      = 12
            y      = 0
            width  = 12
            height = 6
            properties = {
              title  = "ALB Latency (p50 / p95 / p99)"
              region = var.aws_region
              period = 60
              metrics = [
                ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p50", label = "p50" }],
                ["...", { stat = "p95", label = "p95" }],
                ["...", { stat = "p99", label = "p99" }],
              ]
            }
          },
          {
            type   = "metric"
            x      = 0
            y      = 6
            width  = 8
            height = 6
            properties = {
              title  = "ALB Target Health"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["AWS/ApplicationELB", "HealthyHostCount", "TargetGroup", var.target_group_arn_suffix, "LoadBalancer", var.alb_arn_suffix],
                [".", "UnHealthyHostCount", ".", ".", ".", "."],
              ]
            }
          },
          {
            type   = "metric"
            x      = 8
            y      = 6
            width  = 8
            height = 6
            properties = {
              title  = "ECS CPU & Memory Utilization (%)"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["AWS/ECS", "CPUUtilization", "ClusterName", var.ecs_cluster_name, "ServiceName", var.ecs_service_name],
                [".", "MemoryUtilization", ".", ".", ".", "."],
              ]
            }
          },
          {
            type   = "metric"
            x      = 16
            y      = 6
            width  = 8
            height = 6
            properties = {
              title  = "ECS Ephemeral Storage (GiB)"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["ECS/ContainerInsights", "EphemeralStorageUtilized", "ClusterName", var.ecs_cluster_name, "ServiceName", var.ecs_service_name],
                [".", "EphemeralStorageReserved", ".", ".", ".", "."],
              ]
            }
          },
          {
            type   = "log"
            x      = 0
            y      = 12
            width  = 24
            height = 6
            properties = {
              title  = "Recent Application Logs"
              region = var.aws_region
              view   = "table"
              query  = "SOURCE '${var.ecs_log_group_name}' | fields @timestamp, @message | sort @timestamp desc | limit 25"
            }
          },
        ]
      })
    }

    database_and_system = {
      name = "${module.label.id}-db-system"
      body = jsonencode({
        widgets = [
          {
            type   = "metric"
            x      = 0
            y      = 0
            width  = 12
            height = 6
            properties = {
              title  = "RDS CPU (%) & Connections"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.db_instance_id],
                [".", "DatabaseConnections", ".", ".", { yAxis = "right" }],
              ]
            }
          },
          {
            type   = "metric"
            x      = 12
            y      = 0
            width  = 12
            height = 6
            properties = {
              title  = "RDS Freeable Memory & Free Storage (Bytes)"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["AWS/RDS", "FreeableMemory", "DBInstanceIdentifier", var.db_instance_id],
                [".", "FreeStorageSpace", ".", ".", { yAxis = "right" }],
              ]
            }
          },
          {
            type   = "metric"
            x      = 0
            y      = 6
            width  = 12
            height = 6
            properties = {
              title  = "RDS Read/Write Latency (s)"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["AWS/RDS", "ReadLatency", "DBInstanceIdentifier", var.db_instance_id],
                [".", "WriteLatency", ".", "."],
              ]
            }
          },
          {
            type   = "metric"
            x      = 12
            y      = 6
            width  = 12
            height = 6
            properties = {
              title  = "RDS Read/Write IOPS"
              region = var.aws_region
              stat   = "Average"
              period = 60
              metrics = [
                ["AWS/RDS", "ReadIOPS", "DBInstanceIdentifier", var.db_instance_id],
                [".", "WriteIOPS", ".", "."],
              ]
            }
          },
          {
            type   = "log"
            x      = 0
            y      = 12
            width  = 12
            height = 6
            properties = {
              title  = "ECS Task & Service Events"
              region = var.aws_region
              view   = "table"
              query  = "SOURCE '${aws_cloudwatch_log_group.this["ecs_events"].name}' | fields @timestamp, `detail-type`, detail.lastStatus, detail.stoppedReason | sort @timestamp desc | limit 20"
            }
          },
          {
            type   = "log"
            x      = 12
            y      = 12
            width  = 12
            height = 6
            properties = {
              title  = "VPC Flow Logs (Rejected Traffic by Port)"
              region = var.aws_region
              view   = "table"
              query  = "SOURCE '${aws_cloudwatch_log_group.this["vpc_flow"].name}' | filter action = 'REJECT' | stats count(*) as rejects by dstPort, protocol | sort rejects desc | limit 20"
            }
          },
        ]
      })
    }
  }
}
