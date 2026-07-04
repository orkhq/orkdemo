#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root, for example: sudo $0" >&2
  exit 1
fi

if ! command -v nginx >/dev/null 2>&1; then
  echo "Nginx is not installed. Run scripts/install-nginx.sh first." >&2
  exit 1
fi

MINIO_API_HOST="${MINIO_API_HOST:-objects.demo.tryork.dev}"
MINIO_CONSOLE_HOST="${MINIO_CONSOLE_HOST:-minio.demo.tryork.dev}"
MINIO_API_UPSTREAM="${MINIO_API_UPSTREAM:-127.0.0.1:9000}"
MINIO_CONSOLE_UPSTREAM="${MINIO_CONSOLE_UPSTREAM:-127.0.0.1:9001}"
NGINX_FRAGMENT="${NGINX_FRAGMENT:-/etc/nginx/conf.d/minio.conf}"
MINIO_ENABLE_TLS="${MINIO_ENABLE_TLS:-auto}"

api_cert="/etc/letsencrypt/live/${MINIO_API_HOST}/fullchain.pem"
api_key="/etc/letsencrypt/live/${MINIO_API_HOST}/privkey.pem"
console_cert="/etc/letsencrypt/live/${MINIO_CONSOLE_HOST}/fullchain.pem"
console_key="/etc/letsencrypt/live/${MINIO_CONSOLE_HOST}/privkey.pem"

if [[ ! -f "${console_cert}" && -f "${api_cert}" ]]; then
  console_cert="${api_cert}"
  console_key="${api_key}"
fi

tls_enabled=false
if [[ "${MINIO_ENABLE_TLS}" == "true" ]]; then
  tls_enabled=true
elif [[ "${MINIO_ENABLE_TLS}" == "auto" && -f "${api_cert}" && -f "${api_key}" && -f "${console_cert}" && -f "${console_key}" ]]; then
  tls_enabled=true
fi

install -d -m 0755 "$(dirname "${NGINX_FRAGMENT}")"

tmp="$(mktemp)"
trap 'rm -f "${tmp}"' EXIT

cat >"${tmp}" <<NGINX
server {
    listen 80;
    server_name ${MINIO_API_HOST};
NGINX

if [[ "${tls_enabled}" == "true" ]]; then
  cat >>"${tmp}" <<NGINX

    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl;
    server_name ${MINIO_API_HOST};

    ssl_certificate ${api_cert};
    ssl_certificate_key ${api_key};
NGINX
fi

cat >>"${tmp}" <<NGINX

    client_max_body_size 0;
    ignore_invalid_headers off;

    location / {
        proxy_set_header Host \$http_host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        proxy_connect_timeout 300;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_buffering off;
        chunked_transfer_encoding off;

        proxy_pass http://${MINIO_API_UPSTREAM};
    }
}

server {
    listen 80;
    server_name ${MINIO_CONSOLE_HOST};
NGINX

if [[ "${tls_enabled}" == "true" ]]; then
  cat >>"${tmp}" <<NGINX

    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl;
    server_name ${MINIO_CONSOLE_HOST};

    ssl_certificate ${console_cert};
    ssl_certificate_key ${console_key};
NGINX
fi

cat >>"${tmp}" <<NGINX

    client_max_body_size 0;

    location / {
        proxy_set_header Host \$http_host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-NginX-Proxy true;

        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";

        proxy_pass http://${MINIO_CONSOLE_UPSTREAM};
    }
}
NGINX

install -m 0644 "${tmp}" "${NGINX_FRAGMENT}"

if ! nginx -t; then
  rm -f "${NGINX_FRAGMENT}"
  nginx -t || true
  exit 1
fi

if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet nginx; then
  systemctl reload nginx
else
  nginx -s reload
fi

echo "Installed ${NGINX_FRAGMENT}"
if [[ "${tls_enabled}" == "true" ]]; then
  echo "S3 API: https://${MINIO_API_HOST} -> http://${MINIO_API_UPSTREAM}"
  echo "Console: https://${MINIO_CONSOLE_HOST} -> http://${MINIO_CONSOLE_UPSTREAM}"
else
  echo "S3 API: http://${MINIO_API_HOST} -> http://${MINIO_API_UPSTREAM}"
  echo "Console: http://${MINIO_CONSOLE_HOST} -> http://${MINIO_CONSOLE_UPSTREAM}"
  echo "TLS certificates were not found, so only HTTP routes were installed."
fi
