# Apicurio Registry — Install Notes

## What is Apicurio?

[Apicurio Registry](https://github.com/Apicurio/apicurio-registry) is an
open-source **API and schema registry** maintained by Red Hat. It stores and
manages artifacts such as:

- OpenAPI / AsyncAPI specs
- Avro / Protobuf schemas
- JSON Schema, GraphQL, WSDL, XSD

Services and client apps use it to look up, validate, and version these
artifacts at runtime (very common alongside Kafka for schema validation).

It ships as two separate containers:
- **apicurio-registry** — the backend API server
- **apicurio-registry-ui** — the web console that talks to the backend

## Where it was downloaded from

Nothing was downloaded to disk as a traditional installer. Apicurio runs as
official Docker images, pulled on demand from Docker Hub:

- `apicurio/apicurio-registry:3.3.7`
- `apicurio/apicurio-registry-ui:3.3.7`

(mirrored images are also published at `quay.io/apicurio/...`)

This folder — `C:\Users\admin\Apicurio` — is the **isolated install
location**. It contains only a `docker-compose.yml` that defines both
containers on their own dedicated Docker network (`apicurio-net`), so this
install doesn't interfere with any other Docker containers on the machine.

Files in this folder:
- `docker-compose.yml` — the install/run definition
- `apicurio_readme.md` — this file

## Prerequisites

- **Docker Desktop** must be installed and **running** before you start
  Apicurio. On this machine, Docker CLI is installed but the Docker engine
  was not running at setup time — start Docker Desktop first.

## How to run it

Open a terminal in this folder and run:

```powershell
cd C:\Users\admin\Apicurio
docker compose up -d
```

This pulls the images (first run only) and starts both containers in the
background.

Then open the UI in your browser:

```
http://localhost:8888/
```

The backend API itself is available directly at:

```
http://localhost:8080/apis/registry/v3
```

### Stopping it

```powershell
cd C:\Users\admin\Apicurio
docker compose down
```

### Checking status / logs

```powershell
docker compose ps
docker compose logs -f
```

> **Note:** This setup now uses **Postgres-backed storage** (a
> `apicurio-registry-db` container with a named volume `apicurio-db-data`),
> so registered artifacts survive container restarts. For real production
> use, point it at a managed/HA Postgres instance instead of the local
> container, and add authentication (see `apicurio_readme.md` production
> checklist from Claude).

## Documentation

Official docs: https://www.apicur.io/registry/docs/apicurio-registry/3.3.x/index.html

Project home / source: https://github.com/Apicurio/apicurio-registry

Getting started guide: https://www.apicur.io/registry/getting-started/
