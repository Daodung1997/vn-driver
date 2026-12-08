#!/usr/bin/env bash
set -euo pipefail

# Per neon-postgres skill: always prefer direct DATABASE_URL_UNPOOLED over pooled DATABASE_URL for migrations!
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ -z "${1:-}" ]]; then
  if [[ -f "$ROOT_DIR/.env.local" ]]; then
    set -a
    # shellcheck disable=SC1091
    source "$ROOT_DIR/.env.local"
    set +a
  elif [[ -f "$ROOT_DIR/.env" ]]; then
    set -a
    # shellcheck disable=SC1091
    source "$ROOT_DIR/.env"
    set +a
  fi
fi

DB_URL="${1:-${DATABASE_URL_UNPOOLED:-${DATABASE_URL:-}}}"
if [[ -z "$DB_URL" ]]; then
  echo "Error: No DATABASE_URL_UNPOOLED or DATABASE_URL found in arguments, .env.local, or .env"
  exit 1
fi

echo "==> Running VnDriveZ SQL migrations & demo seed (001..011) over direct connection..."
export PATH="$HOME/.cargo/bin:$PATH"
cd "$ROOT_DIR/backend-api"
DATABASE_URL_UNPOOLED="$DB_URL" DATABASE_URL="$DB_URL" cargo run -- --migrate-seed
