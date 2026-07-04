#!/bin/sh
set -eu

envsubst < /opt/demo/index.template.html > /usr/share/nginx/html/index.html
exec nginx -g 'daemon off;'
