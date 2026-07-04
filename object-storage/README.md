# Object storage

This Compose stack runs MinIO as an S3-compatible object storage engine. It is useful for local demos, a single compute instance, or a small private preview environment where Ork needs an S3-compatible state backend and the application also wants a document bucket.

By default it creates two private buckets:

- `ork-state` for Ork lifecycle state
- `documents` for application/document storage experiments

## Run it

```sh
docker compose up -d
```

The default bindings are loopback-only:

- S3 API: `http://127.0.0.1:9000`
- Console: `http://127.0.0.1:9001`

Default demo credentials:

```text
MINIO_ROOT_USER=orkminio
MINIO_ROOT_PASSWORD=orkminio123
```

Change these before exposing the service beyond your laptop or private instance.

## Optional `.env`

Copy the example file to override the defaults:

```sh
cp .env.example .env
```

Then edit `.env`:

```dotenv
MINIO_ROOT_USER=orkminio
MINIO_ROOT_PASSWORD=replace-with-a-long-random-secret
MINIO_API_BIND=127.0.0.1:9000
MINIO_CONSOLE_BIND=127.0.0.1:9001
MINIO_SERVER_URL=http://objects.demo.tryork.dev
MINIO_BROWSER_REDIRECT_URL=http://minio.demo.tryork.dev
ORK_STATE_BUCKET=ork-state
DOCUMENT_BUCKET=documents
```

If this runs on the same compute instance as Nginx, keep MinIO bound to `127.0.0.1` and let Nginx publish the HTTPS hostnames you actually want exposed.

## Nginx route

The sibling compute helper can publish MinIO through the existing Nginx instance:

```sh
sudo MINIO_API_HOST=objects.demo.tryork.dev \
  MINIO_CONSOLE_HOST=minio.demo.tryork.dev \
  ../compute-instance/scripts/install-minio-nginx-route.sh
```

That installs `/etc/nginx/conf.d/minio.conf` with:

- `http://objects.demo.tryork.dev` proxying to `http://127.0.0.1:9000`
- `http://minio.demo.tryork.dev` proxying to `http://127.0.0.1:9001`

Make sure DNS for both hostnames points to the compute instance. For the current demo instance, that means pointing them at `87.106.144.229`.

If you later put TLS on Nginx, set the MinIO URLs in `.env` to the public HTTPS names:

```dotenv
MINIO_SERVER_URL=https://objects.demo.tryork.dev
MINIO_BROWSER_REDIRECT_URL=https://minio.demo.tryork.dev
```

After Certbot issues certificates, rerun the Nginx route helper so the MinIO fragment gets HTTPS `server` blocks:

```sh
sudo MINIO_API_HOST=objects.demo.tryork.dev \
  MINIO_CONSOLE_HOST=minio.demo.tryork.dev \
  ../compute-instance/scripts/install-minio-nginx-route.sh
```

## Ork state inputs

The Compose + script demo reads S3-compatible credentials from manifest inputs instead of a local AWS profile. The defaults match this stack's demo credentials:

```dotenv
state_access_key_id=orkminio
state_secret_access_key=orkminio123
state_bucket=ork-state
state_region=us-east-1
state_endpoint=http://objects.demo.tryork.dev
```

Point Ork at the endpoint you expose for MinIO:

```sh
ork up --env-id one \
  --params compute_host=compute.example.com \
  --params state_access_key_id=orkminio \
  --params state_secret_access_key=orkminio123 \
  --params state_endpoint=http://objects.demo.tryork.dev
```

MinIO uses path-style bucket addressing, which the Compose + script demo already enables through `force_path_style: true`.
