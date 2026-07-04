# Compute instance helpers

These scripts prepare the single compute instance used by the Compose + script demo. They are intentionally outside Ork's lifecycle: Ork should manage preview environments, not the long-lived base host.

## Install Nginx

Run this on the compute instance:

```sh
sudo ./scripts/install-nginx.sh
```

The script:

- Installs Nginx on Debian/Ubuntu or RHEL-family Linux hosts
- Enables the `nginx` systemd service
- Ensures `/etc/nginx/conf.d` exists
- Validates the final config with `nginx -t`
- Reloads Nginx if it is already running, or starts it if it is stopped

It does not create a default server block. Most distro packages already ship one, and adding a second catch-all server can conflict with existing host config.

The Compose + script demo later installs one route fragment per Ork environment into `/etc/nginx/conf.d/`, for example:

```text
/etc/nginx/conf.d/ork-one.conf
/etc/nginx/conf.d/ork-two.conf
```

## Sudo permissions for the Ork runner

The demo's route script uses `sudo` for four Nginx operations:

```text
install -m 0644 <temp-file> /etc/nginx/conf.d/<fragment>
nginx -t
nginx -s reload
rm -f /etc/nginx/conf.d/<fragment>
```

For a real demo host, prefer a narrowly scoped sudoers rule for the SSH user instead of passwordless full sudo.

## Port 80 already in use

If Nginx cannot bind to port 80, find the current owner:

```sh
sudo ss -ltnp 'sport = :80'
```

If the owner is another web server such as Apache/Caddy/Traefik, stop or move that service before starting Nginx. If the owner is an old manually started Nginx process, stop it with:

```sh
sudo nginx -s quit
sudo systemctl start nginx
```

## Publish MinIO through Nginx

After the object storage stack is running on the same instance, install an Nginx route for the S3 API and console:

```sh
sudo MINIO_API_HOST=objects.demo.tryork.dev \
  MINIO_CONSOLE_HOST=minio.demo.tryork.dev \
  ./scripts/install-minio-nginx-route.sh
```

By default this writes `/etc/nginx/conf.d/minio.conf` and proxies:

- `objects.demo.tryork.dev` to `127.0.0.1:9000`
- `minio.demo.tryork.dev` to `127.0.0.1:9001`

If Let’s Encrypt certificates already exist at `/etc/letsencrypt/live/<hostname>/`, the script also installs matching HTTPS `server` blocks and redirects HTTP to HTTPS. If HTTPS is serving the Nginx default page, rerun this script after Certbot has issued the certificates.

Override the upstreams if MinIO is listening somewhere else:

```sh
sudo MINIO_API_UPSTREAM=127.0.0.1:9000 \
  MINIO_CONSOLE_UPSTREAM=127.0.0.1:9001 \
  ./scripts/install-minio-nginx-route.sh
```
