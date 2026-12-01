#!/bin/bash
# Deploys web/ to Cloudflare from this machine using wrangler.jsonc.
# Pushing to main deploys automatically through Cloudflare's GitHub integration.
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"

for f in web/*.js; do node --check "$f"; done
npx --yes wrangler@4 deploy
