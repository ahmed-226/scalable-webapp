# Scalable Web Application with ALB and Auto Scaling

![Node.js](https://img.shields.io/badge/Node.js-20-339933)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED)
![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.6-7B42BC)
![AWS](https://img.shields.io/badge/AWS-EC2%20%C2%B7%20ALB%20%C2%B7%20RDS%20%C2%B7%20WAF-FF9900)

## Overview

A small web app deployed on AWS with Terraform: an Application Load Balancer with WAF in
front, containerized EC2 instances in private subnets across two Availability Zones
managed by an Auto Scaling group, and an RDS PostgreSQL database.

This deployment targets the AWS **Free plan**, so there is no CloudFront, Route 53, or
custom domain, and RDS is single-AZ. The ALB is reached directly over HTTP, restricted to
your IP (`alb_allowed_cidr`). Database connections still use verified TLS.

![Solution architecture](docs/architecture.png)

**How it works**

1. You open the ALB URL → WAF checks the request → ALB forwards to a healthy instance.
2. The container reads/writes PostgreSQL (TLS) and renders the page.
3. Instances scale automatically on CPU or request pressure.
4. You manage instances via SSM Session Manager — no SSH, no public IPs.

## Run locally

```bash
cd app
docker compose up --build
```

App: <http://localhost:3000> · Smoke test: `./scripts/smoke.sh`

## Deploy on AWS

Prerequisites: AWS credentials, Terraform >= 1.6, Docker (local check), and this repo
public on GitHub (instances clone it at boot).

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# set app_repo_url (your public repo) and alb_allowed_cidr (your IP, e.g. "203.0.113.10/32")
terraform init
terraform plan -out=tfplan
terraform apply tfplan
terraform output app_url
```

First apply takes ~20 minutes (mostly RDS) plus a few minutes for instances to boot.

## Verify

```bash
APP_URL=$(terraform output -raw app_url)
curl -s "$APP_URL/health"
curl -s "$APP_URL/ready"
curl -s "$APP_URL/api/items"
curl -s -o /dev/null -w '%{http_code}\n' "$APP_URL/?q=%27%20OR%201%3D1--"   # WAF: expect 403
```

## Teardown

```bash
cd terraform
terraform destroy
```

## Project structure

```
app/        Express app, Dockerfile, Compose files
terraform/  AWS infrastructure (flat stack, local state)
docs/       architecture.drawio + architecture.png, demo-script.md
```

## AWS services used

VPC (2 AZs, NAT, NACLs, security groups) · EC2 + Auto Scaling · ALB · WAF · RDS
PostgreSQL · Systems Manager · Secrets Manager · CloudWatch + SNS
