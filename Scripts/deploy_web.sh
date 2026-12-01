#!/bin/bash
# Deploys web/ to Cloudflare Pages from this machine.
# Usage: bash Scripts/deploy_web.sh [project-name]   (default: shadowing)
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
project_name="${1:-${CLOUDFLARE_PAGES_PROJECT:-shadowing}}"

for f in web/*.js; do node --check "$f"; done
npx --yes wrangler@4 pages deploy web --project-name="$project_name" --branch=main --commit-dirty=true
