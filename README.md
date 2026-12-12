# Scalable Web Application with ALB and Auto Scaling

A small, production-shaped web application deployed on AWS with Terraform. Traffic reaches
an internet-facing Application Load Balancer (WAF in front of it), then containerized EC2
instances in private subnets across two Availability Zones. A single-AZ RDS PostgreSQL
database stores the data, and an Auto Scaling group adds capacity on CPU or request
pressure. This deployment targets the AWS Free plan: there is no CloudFront, Route 53, or
custom domain — see [Free-tier deployment](#free-tier-deployment) for why and what that
means.

This is a course final project: the AWS architecture is the point, and the application is
deliberately small so the infrastructure is easy to read and demonstrate.

![Solution architecture](docs/architecture.png)

## Live URL

Use the URL printed by `terraform output app_url` after deployment: the ALB DNS name over
HTTP. Access is restricted to `alb_allowed_cidr` (your IP) by the ALB security group.

## AWS services used

| Service | Role in this project |
|---|---|
| VPC | `10.20.0.0/16` with public and private subnets in two AZs, IGW, NAT Gateways, route tables, custom NACLs |
| EC2 + Auto Scaling | Launch template, 2–4 instances in private subnets, target tracking on CPU 50%, step scaling on ALB requests per target |
| ALB | Internet-facing HTTP listener, target group on port 3000, `/health` health checks, 30s deregistration delay |
| WAF | Regional WAFv2 web ACL with AWS managed Common, KnownBadInputs and SQLi rule groups |
| RDS | PostgreSQL 16, single-AZ (Free plan), encrypted 20 GB gp3, RDS-managed master password in Secrets Manager |
| Systems Manager | Session Manager and Run Command; no SSH key pair and no port 22 |
| CloudWatch + SNS | Dashboard, alarms and email notifications |
| Secrets Manager | Holds the RDS-managed database password; instances read it with their IAM role |

## Request flow

1. The operator connects directly to the ALB DNS name over HTTP. The ALB security group
   only allows port 80 from `alb_allowed_cidr`.
2. The ALB applies WAF (managed OWASP rules) and forwards to a healthy EC2 target in a
   private subnet.
3. The container reads and writes PostgreSQL on port 5432 over TLS. RDS is single-AZ in
   this deployment.
4. Instances use the NAT Gateway only for outbound HTTPS (GitHub, Docker Hub, npm, AWS APIs).
   There is no inbound internet path to EC2.
5. Static assets (`/static/*`) are served by the application itself with
   `Cache-Control: public, max-age=86400`; there is no CDN cache in this deployment.

## Free-tier deployment

This project is deployed on the AWS **Free plan** (Free Tier), which exposes only selected
services. CloudFront creation is blocked on this plan (account verification required), and
Multi-AZ RDS, a Route 53 hosted zone, and a custom domain are paid features. Free Tier
credits do not unlock blocked services — they only pay bills for allowed ones (they do
cover the services below while they last).

The following parts of the original course statement are therefore **not implemented**,
by design, and have been removed from the code rather than left behind toggles:

| Omitted | Replacement in this deployment |
|---|---|
| CloudFront CDN + HTTPS front door | Direct ALB access over HTTP, restricted to `alb_allowed_cidr`; `/static/*` served by the app with `Cache-Control: public, max-age=86400` |
| Route 53 alias, ACM certificate, custom domain | None — the ALB DNS name is the URL |
| RDS Multi-AZ + automated backups | Single-AZ RDS, `backup_retention_period = 0` |
| RDS failover demo | Not possible single-AZ; `/health` is DB-independent, `/ready` reflects DB state |

Database TLS is unaffected: RDS PostgreSQL 15+ forces TLS (`rds.force_ssl=1`) and the app
connects with verified certificates in this deployment too. Everything else — VPC in two
AZs, NAT Gateways, NACLs, security groups, EC2 + ASG in private subnets, ALB, WAF, Systems
Manager access, Secrets Manager, CloudWatch + SNS, launch template, scaling policies — is
deployed as specified. Destroy the stack between sessions so running resources do not eat
the credits.

## Architecture decisions and tradeoffs

| Decision | Why | Tradeoff |
|---|---|---|
| Direct ALB entry point (no CDN/DNS) | The AWS Free plan blocks CloudFront; credits do not unlock it. Route 53/ACM/custom domain are paid | The ALB DNS over HTTP, restricted to `alb_allowed_cidr`, is the only entry point; static assets rely on app `Cache-Control` |
| WAF is regional and attached to the ALB | Matches the assignment and protects the compute tier | Rate-based rules are not used. Rate limiting would need an edge WAF in front of it |
| Instances clone the public repo and run `docker compose up --build` at boot | One `terraform apply` deploys everything; no image registry or CI pipeline; the same Compose file is used locally | First boot takes a few minutes and new instances rebuild the image. ECR/AMI is the production path |
| One application and one target group | The project is about AWS architecture, not microservices | The ALB uses its default forward action; path-based routing is intentionally not faked |
| PostgreSQL 16 in `eu-north-1` | Small local `postgres:16-alpine` container matches RDS | None material |
| Docker Compose on EC2 | Keeps a single runtime definition for local and AWS, as requested | Not a production orchestrator; appropriate for a course project |

## Repository layout

```
app/                      Express application, Dockerfile and Compose files
  src/                    server, PostgreSQL pool/migrations, EJS views, static assets
  scripts/smoke.sh        local smoke test
  compose.yaml            local app + PostgreSQL
  compose.prod.yaml       EC2 app-only Compose file
terraform/                flat Terraform stack (no modules, local state)
  app/user_data.sh.tftpl  EC2 bootstrap
  terraform.tfvars.example
docs/
  architecture.mmd        Mermaid source
  architecture.png        rendered diagram used above
  demo-script.md          optional walkthrough/video script
dev/IMPLEMENTATION_PLAN.md  working implementation plan
```

## Prerequisites

- AWS account and credentials in the target region (`eu-north-1` by default).
- Terraform `>= 1.6` and AWS CLI v2.
- Docker with Compose v2 (for local verification and the EC2 runtime).
- A **public** GitHub repository containing this project; set `app_repo_url` to it.
- Optional: an email address you can confirm for SNS alerts.

## Run locally

```bash
cd app
docker compose up --build
```

The app is on <http://localhost:3000>. PostgreSQL is a local container; data is kept in the
`dbdata` volume.

Smoke test:

```bash
./scripts/smoke.sh
curl -s localhost:3000/api/items
```

Use `docker compose down -v` to remove the containers and local database volume.

## Deploy with Terraform

The EC2 instances clone the application from a **public** Git repository at boot, so the
repository must contain the `app/` directory at its root. If you have not published it yet:

```bash
git init
git add .
git commit -m "Initial AWS course project"
git branch -M main
gh repo create scalable-webapp --public --source=. --push
```

Then set `app_repo_url` to that repository's clone URL in `terraform.tfvars`.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# edit at least app_repo_url (public GitHub URL)
terraform init
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

The first apply creates roughly 80 resources and takes roughly 15–25 minutes, mostly RDS.
Instances then need a few more minutes to install Docker, clone the repo and build the
image.

Useful outputs:

```bash
terraform output app_url
terraform output alb_dns_name
terraform output target_group_arn
terraform output asg_name
terraform output dashboard_url
```

If you set `alert_email`, confirm the SNS subscription from your inbox.

## Verify the deployment

```bash
APP_URL=$(terraform output -raw app_url)
TG_ARN=$(terraform output -raw target_group_arn)

curl -s "$APP_URL/health"
curl -s "$APP_URL/ready"
curl -sI "$APP_URL/static/style.css"      # Cache-Control from the app
curl -sI "$APP_URL/"                        # dynamic HTML, not cached
curl -s -X POST -d "name=Deployed item" "$APP_URL/items"
curl -s "$APP_URL/api/items"
aws elbv2 describe-target-health --target-group-arn "$TG_ARN"
```

WAF check (the managed SQLi rules should return 403):

```bash
curl -s -o /dev/null -w '%{http_code}\n' "$APP_URL/?q=%27%20OR%201%3D1--"
```

## Operations

### Session Manager access (no SSH)

```bash
aws ec2 describe-instances \
  --filters "Name=tag:aws:autoscaling:groupName,Values=$(terraform output -raw asg_name)" \
  --query 'Reservations[].Instances[].{id:InstanceId,az:Placement.AvailabilityZone,state:State.Name}' \
  --output table

aws ssm start-session --target i-xxxxxxxxxxxxxxxxx
```

On an instance:

```bash
docker compose -f /opt/webapp/app/compose.prod.yaml ps
docker compose -f /opt/webapp/app/compose.prod.yaml logs --tail 100 app
sudo tail -n 100 /var/log/user-data.log
curl -s localhost:3000/health
```

### Deploy an application change

```bash
aws ssm send-command \
  --document-name AWS-RunShellScript \
  --targets "Key=tag:aws:autoscaling:groupName,Values=$(terraform output -raw asg_name)" \
  --parameters commands='["cd /opt/webapp && git pull && cd app && docker compose -f compose.prod.yaml up -d --build"]'
```

Alternatively, update the launch template and let the Auto Scaling group perform a
rolling instance refresh.

### Scaling demo

CPU target tracking (dockerized stress, run on both instances through SSM):

```bash
docker run --rm -d --name cpustress progrium/stress --cpu 2 --timeout 600s
```

Request-based step scaling with a local load generator:

```bash
docker run --rm williamyeh/hey -z 180s -c 200 "$APP_URL/api/items"
```

Watch the ASG activity history and `scalable-webapp-dev-dashboard` in CloudWatch.

### RDS failover

RDS is single-AZ in this deployment, so there is no failover to demonstrate. `/health`
stays up without the database; `/ready` reflects database state.

### Security notes

- EC2 instances have no public IPs, no key pair and no inbound SSH.
- ALB inbound 80 comes only from `alb_allowed_cidr` (the operator IP).
- PostgreSQL accepts only the application security group on 5432. TLS is required
  (`rds.force_ssl=1`) and the app verifies the RDS certificate against a bundled CA.
- IMDSv2 is required; EBS and RDS storage are encrypted.
- The database password is generated and stored by RDS in Secrets Manager; it is fetched
  at boot, written to a `chmod 600` `.env`, and never committed.
- WAF blocks common OWASP patterns. Rate limiting is intentionally left to an edge WAF.

## Observability

The CloudWatch dashboard shows ALB requests/5xx and
latency, ASG capacity/CPU, and RDS CPU/free storage. Alarms cover target 5xx, p95 latency,
unhealthy targets, high ASG/RDS CPU and low RDS storage. Alarms publish to the SNS topic;
subscribe `alert_email` to receive email.

Container logs are local to each instance. Pull them with SSM or `docker compose logs`.
A CloudWatch agent is intentionally not installed, so there are no memory/disk metrics.

## Cost

Approximate on-demand monthly cost in `eu-north-1`: **$110–130**, dominated by two NAT
Gateways (~$66), the ALB (~$18), single-AZ RDS (~$15) and WAF (~$8). Two `t3.micro`
instances are ~$15. For a short demo, set `single_nat_gateway = true` to save ~$33/month,
and rely on Free Tier credits until they run out.
Destroy the stack when you are finished; see below.

## Teardown

```bash
cd terraform
terraform destroy
```

`skip_final_snapshot = true` means the database is deleted without a snapshot. Check the
Billing console afterwards for leftover NAT Gateways, EIPs, or RDS instances.

## Limitations and next steps

- Image build happens on each instance; use ECR or a baked AMI for faster, predictable
  scale-out and immutable deployments.
- On the AWS Free plan there is no CDN caching, no Multi-AZ failover, and no custom
  domain (see [Free-tier deployment](#free-tier-deployment)).
- WAF rate limiting would need a rate-based rule, intentionally not used here.
- Add VPC endpoints for SSM/Secrets Manager/ECR to remove the NAT dependency.
- Use a least-privilege application database user instead of the RDS master user.
- Add CI/CD, automated tests and alerting on WAF blocked requests.

## Course deliverables

- Architecture diagram: [`docs/architecture.png`](docs/architecture.png) (source:
  [`docs/architecture.mmd`](docs/architecture.mmd)).
- Public GitHub repository with this README and the complete source.
- Optional demo video: see [`docs/demo-script.md`](docs/demo-script.md).
