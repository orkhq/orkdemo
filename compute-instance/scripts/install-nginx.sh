#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root, for example: sudo $0" >&2
  exit 1
fi

if ! command -v systemctl >/dev/null 2>&1; then
  echo "This script expects a systemd-based Linux host." >&2
  exit 1
fi

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
else
  echo "Cannot detect OS because /etc/os-release is missing." >&2
  exit 1
fi

install_nginx_debian() {
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  apt-get install -y nginx
}

install_nginx_rhel() {
  if command -v dnf >/dev/null 2>&1; then
    dnf install -y nginx
  elif command -v yum >/dev/null 2>&1; then
    yum install -y nginx
  else
    echo "Could not find dnf or yum." >&2
    exit 1
  fi
}

if command -v nginx >/dev/null 2>&1; then
  echo "Nginx is already installed."
else
  case "${ID_LIKE:-} ${ID:-}" in
    *debian*|*ubuntu*)
      install_nginx_debian
      ;;
    *rhel*|*fedora*|*centos*|*rocky*|*almalinux*|*amzn*)
      install_nginx_rhel
      ;;
    *)
      echo "Unsupported Linux distribution: ${PRETTY_NAME:-unknown}" >&2
      echo "Install nginx manually, then rerun this script to validate and enable it." >&2
      exit 1
      ;;
  esac
fi

install -d -m 0755 /etc/nginx/conf.d

if [[ -f /etc/nginx/conf.d/default.conf ]] && grep -Fq "nginx is ready for Ork demo routes" /etc/nginx/conf.d/default.conf; then
  rm -f /etc/nginx/conf.d/default.conf
fi

nginx -t
systemctl enable nginx

if systemctl is-active --quiet nginx; then
  systemctl reload nginx
else
  systemctl start nginx
fi

echo "Nginx is installed and running."
echo "Ork route fragments can be installed into /etc/nginx/conf.d/."
