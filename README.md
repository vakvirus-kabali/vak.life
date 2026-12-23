# VAK.life

VAK.life is a Next.js personal portfolio and wildlife photography
project, hosted on a self-managed Dell PowerEdge T150 server.

## Technology and infrastructure

-   **Application:** Next.js
-   **Source control:** GitHub
-   **CI/CD:** GitHub Actions
-   **Container registry:** GitHub Container Registry (GHCR)
-   **Container runtime:** Docker and Docker Compose
-   **Production host:** Kala --- Dell PowerEdge T150 running Ubuntu
-   **Reverse proxy:** NGINX
-   **External connectivity:** Cloudflare
-   **Domain management:** Hostinger
-   **Local development:** Kabali

## Environments

  ------------------------------------------------------------------------
  Environment             URL                      Purpose
  ----------------------- ------------------------ -----------------------
  Development             `https://dev.vak.life`   Integration and
                                                   validation before
                                                   production promotion

  Production              `https://vak.life`       Public application
  ------------------------------------------------------------------------

## Development and release flow

``` text
Feature branch
     |
     v
Local implementation and testing on Kabali
     |
     v
Pull request and CI verification
     |
     v
Merge into dev -> automated development deployment
     |
     v
Validate dev.vak.life
     |
     v
Production approval and promotion to master
     |
     v
Automated production deployment
     |
     v
Validate vak.life
```

## Documentation

Project engineering and operations guides are maintained in
[`notes/`](notes/):

-   [VAK.life Engineering
    Handbook](notes/VAK-life-Engineering-Handbook.md) --- local
    development, Git workflow, Docker and environment management.
-   [VAK.life CI/CD Handbook](notes/VAK-life-CI-CD-Handbook.md) ---
    GitHub Actions, CI checks, GHCR image publishing, self-hosted
    runner, development and production deployment, verification and
    troubleshooting.
-   [DevOps notes](notes/dev-ops.md) --- quick server and infrastructure
    commands.
-   [Cloudflare and NGINX architecture
    handbook](notes/cloudflare-nginx-handbook-with-architecture.md) ---
    domain routing and reverse proxy architecture.
-   [Ubuntu server setup and
    troubleshooting](notes/ubuntu-server-setup-and-troubleshooting.md)
    --- server setup and operational reference.

## Local development

Install dependencies:

``` bash
npm ci
```

Start the Next.js development server using the script defined by the
project:

``` bash
npm run dev-server
```

Run checks and build:

``` bash
npm run lint
npm run build
```

See the engineering handbook for Docker and Compose commands.

## CI/CD source of truth

The implemented workflow is
[`/.github/workflows/ci.yml`](.github/workflows/ci.yml). The workflow
file and the current deployment configuration are authoritative; update
the handbook whenever those implementations change.

## Engineering principle

**Build Once, Document Once, Automate Once, Reuse Everywhere.**

VAK.life is also the proving ground for engineering practices that may
later be extracted into a reusable VAK Engineering Boilerplate
repository.
