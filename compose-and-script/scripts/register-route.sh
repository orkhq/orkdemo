#!/usr/bin/env bash
set -euo pipefail

case "${ORK_ENV_ID}" in
  (*[!a-zA-Z0-9-]*|'') echo "unsafe environment id: ${ORK_ENV_ID}" >&2; exit 1 ;;
esac

hostname="${ORK_ENV_ID}.${DEMO_DOMAIN}"
fragment="ork-${ORK_ENV_ID}.conf"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

cert="/etc/letsencrypt/live/${hostname}/fullchain.pem"
key="/etc/letsencrypt/live/${hostname}/privkey.pem"
wildcard_cert="/etc/letsencrypt/live/${DEMO_DOMAIN}/fullchain.pem"
wildcard_key="/etc/letsencrypt/live/${DEMO_DOMAIN}/privkey.pem"
scheme="http"

if [[ ! -f "${cert}" && -f "${wildcard_cert}" ]]; then
  cert="${wildcard_cert}"
  key="${wildcard_key}"
fi

tls_enabled=false
if [[ -f "${cert}" && -f "${key}" ]]; then
  tls_enabled=true
  scheme="https"
fi

cat >"$tmp" <<EOF
server {
    listen 80;
    server_name ${hostname};
EOF

if [[ "${tls_enabled}" == "true" ]]; then
  cat >>"$tmp" <<EOF

    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl;
    server_name ${hostname};

    ssl_certificate ${cert};
    ssl_certificate_key ${key};
EOF
fi

cat >>"$tmp" <<EOF

    location / {
        proxy_set_header Host \$host;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_pass http://${UPSTREAM_HOST}:${UPSTREAM_PORT};
    }
}
EOF

sudo install -m 0644 "$tmp" "/etc/nginx/conf.d/${fragment}"
if ! sudo nginx -t; then
  sudo rm -f "/etc/nginx/conf.d/${fragment}"
  echo "Nginx rejected ${fragment}; the fragment was removed" >&2
  exit 1
fi
sudo nginx -s reload

{
  echo "hostname=${hostname}"
  echo "upstream_host=${UPSTREAM_HOST}"
  echo "upstream_port=${UPSTREAM_PORT}"
  echo "nginx_fragment=${fragment}"
  echo "url=${scheme}://${hostname}"
} >>"${ORK_OUTPUT_ENV}"
