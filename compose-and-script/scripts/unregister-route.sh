#!/usr/bin/env bash
set -euo pipefail

case "${ORK_ENV_ID}" in
  (*[!a-zA-Z0-9-]*|'') echo "unsafe environment id: ${ORK_ENV_ID}" >&2; exit 1 ;;
esac

sudo rm -f "/etc/nginx/conf.d/ork-${ORK_ENV_ID}.conf"
sudo nginx -t
sudo nginx -s reload
