# Ork demos

Runnable examples that show Ork coordinating real application lifecycles across adapters and infrastructure it does not own.

## Demos

| Demo | Adapters | What it shows |
| --- | --- | --- |
| [Compose + script](./compose-and-script/) | Docker Compose, script | Two configurable web environments on one compute instance, with routes registered in an existing Nginx server. |
| [Object storage](./object-storage/) | Docker Compose | S3-compatible MinIO storage with bootstrap buckets for Ork state and document storage experiments. |
| [Compute instance helpers](./compute-instance/) | Shell scripts | Host preparation scripts, including Nginx installation for the shared compute instance. |

Each demo is self-contained. Change into its directory before running Ork so manifest source paths and local parameter files resolve from the expected location.
