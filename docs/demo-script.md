# Demo script (optional video)

1. **Architecture** — show `docs/architecture.png`: WAF → ALB →
   ASG (private subnets, two AZs) → RDS PostgreSQL, plus SSM and CloudWatch/SNS.
   Note this is a Free-plan deployment: no CloudFront/Route 53, single-AZ RDS
   (see the README "Free-tier deployment" section).
2. **Terraform** — briefly show `terraform/` and the outputs; mention roughly 80 resources.
3. **App** — open `terraform output -raw app_url`, add an item, reload the page. Hit
   `/api/items` to show the row came from PostgreSQL.
4. **Static assets** — `curl -I "$APP_URL/static/style.css"` and point out the
   `Cache-Control: public, max-age=86400` header served by the app.
5. **WAF** — send the SQLi probe and show the 403:
   `curl -s -o /dev/null -w '%{http_code}\n' "$APP_URL/?q=%27%20OR%201%3D1--"`
6. **No SSH** — open an SSM session to an instance, run
   `docker compose -f /opt/webapp/app/compose.prod.yaml ps`, and show there is no key pair.
7. **Scale out on CPU** — run `progrium/stress` via SSM on both instances. Show the ASG
   activity history increasing desired capacity to 3–4, then scaling back in.
8. **Scale out on requests** — run `williamyeh/hey` against `/api/items`; show the
   request-per-target alarm and the step scaling policy adding capacity.
9. **Observability** — show the CloudWatch dashboard and the SNS alarm email.
10. **Cleanup** — show `terraform destroy` (or mention the teardown section).
