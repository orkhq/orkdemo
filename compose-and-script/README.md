# Compose + script

This demo creates independently configurable web environments with Docker Compose, then registers each one with an existing Nginx server on the same compute instance.

```text
one.demo.tryork.dev ─┐
                     ├─> existing Nginx ─> 127.0.0.1:random-port
two.demo.tryork.dev ─┘
```

Ork owns the Compose projects and route-registration lifecycle. It does not own Nginx, DNS, the compute instance, or the S3-compatible state service. The default manifest uses one SSH runner, but the dependency still matters: routes are added after Compose starts and removed before Compose stops.

## Prerequisites

- Wildcard DNS for `*.demo.tryork.dev` pointing to the compute instance
- Docker with Compose and Nginx on that instance. The sibling [compute instance helpers](../compute-instance/) include an Nginx install script.
- SSH access from the Ork machine to the instance
- Passwordless, narrowly scoped `sudo` for Nginx config installation, validation, reload, and removal
- An S3-compatible bucket. The sibling [object storage stack](../object-storage/) can provide this for the demo.

Compose publishes each app on a dynamically assigned loopback port. Nginx reaches it through `127.0.0.1`, so the app port is not exposed on the instance's public interfaces.

If a Let’s Encrypt certificate exists for the environment hostname, the route script also registers a `443 ssl` server block and redirects HTTP to HTTPS. It checks for either:

```text
/etc/letsencrypt/live/<env-id>.demo.tryork.dev/fullchain.pem
/etc/letsencrypt/live/demo.tryork.dev/fullchain.pem
```

The second path is useful for a wildcard certificate covering `*.demo.tryork.dev`.

## Run two environments

From this directory, copy the example parameter files and replace the placeholder compute host:

```sh
cp params/one.env.example params/one.local.env
cp params/two.env.example params/two.local.env
```

Apply both environments:

```sh
ork up --env-id one --params-file params/one.local.env
ork up --env-id two --params-file params/two.local.env
```

Inspect their persisted lifecycle state:

```sh
ork state inspect --env-id one --params-file params/one.local.env
ork state inspect --env-id two --params-file params/two.local.env
```

Destroying an environment removes its Nginx route before Compose is taken down:

```sh
ork down --env-id one --params-file params/one.local.env
ork down --env-id two --params-file params/two.local.env
```

## Runner credential warning

The default `ork.yaml` uses SSH because it demonstrates Ork controlling a separate compute instance. Ork currently treats SSH password and SSH key material as non-ambient credentials, so it may warn that state-only teardown requires the same runner credentials to be available later.

For the cleanest demo on a single instance, run Ork directly on the compute host and use the local-runner manifest:

```sh
ork up --file ork.local.yaml --env-id one --params-file params/one.local.env
ork down --file ork.local.yaml --env-id one --params-file params/one.local.env
```

Use the default SSH manifest when you want to show remote execution. Use `ork.local.yaml` when you want to avoid the non-ambient SSH credential warning entirely.

## Nginx duplicate server-name warnings

Warnings like these mean the same hostname is defined in more than one Nginx file:

```text
conflicting server name "objects.demo.tryork.dev" on 0.0.0.0:443, ignored
conflicting server name "minio.demo.tryork.dev" on 0.0.0.0:443, ignored
```

They are usually caused by Certbot adding blocks to `/etc/nginx/sites-enabled/default` while the MinIO helper also writes `/etc/nginx/conf.d/minio.conf`. Check duplicates with:

```sh
sudo nginx -T 2>/dev/null | grep -n -A8 -B4 'objects.demo.tryork.dev\|minio.demo.tryork.dev'
```

Keep only one owner for those two hostnames. For this demo, prefer `/etc/nginx/conf.d/minio.conf` from the compute helper and remove or edit duplicate MinIO blocks from `/etc/nginx/sites-enabled/default`.

## Security boundary

S3 credentials are passed to the Ork state backend through sensitive manifest inputs. SSH credentials establish the single runner transport. Neither credential set is persisted as a component output. The route component stores only the hostname, loopback upstream and port, fragment name, and public URL needed to explain and reverse the deployment.
