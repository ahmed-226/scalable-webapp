#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://localhost:3000}"

echo "health: $(curl -fsS "$BASE_URL/health")"
echo "ready:  $(curl -fsS "$BASE_URL/ready")"

if curl -fsS "$BASE_URL/" | grep -q "Scalable Web App"; then
  echo "page:   ok"
else
  echo "page:   FAILED"
  exit 1
fi

STATUS=$(curl -sS -o /dev/null -w "%{http_code}" -X POST \
  -d "name=Smoke test $(date +%s)" "$BASE_URL/items")
echo "post:   $STATUS"
test "$STATUS" = "303"

echo "api:    $(curl -fsS "$BASE_URL/api/items" | head -c 200)"
echo "static:"
curl -sSI "$BASE_URL/static/style.css" | grep -iE 'HTTP/|cache-control|content-type'
