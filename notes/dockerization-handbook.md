# Reusable Dockerization Handbook

## VAK Engineering Foundation

**Version:** 1.1\
**Reference project:** VAK.life\
**Status:** Local Docker + Docker Compose workflow verified by the
project owner.\
**Purpose:** A reusable, adaptable procedure for containerizing
compatible web applications.

------------------------------------------------------------------------

## 1. Purpose and outcomes

Use this handbook to create a repeatable local-to-production container
workflow:

-   Build a reproducible application image.
-   Run it locally in Docker.
-   Manage it through Docker Compose.
-   Check application health and logs.
-   Automate common operations through package scripts.
-   Carry the validated approach into CI/CD and server deployment.

This is a template, not a universal copy-and-paste recipe. Inspect each
project's framework, runtime, package manager, build output, ports,
environment variables, and persistent-storage needs before adapting it.

## 2. VAK.life reference environment

  Item                  Reference value
  --------------------- -------------------------------------------
  Development machine   Kabali (Windows + WSL 2 + Docker Desktop)
  Project directory     `D:\APPs\vak.life`
  Framework             Next.js
  Node image            `node:26-trixie-slim`
  Package manager       npm
  Lockfile              `package-lock.json`
  Image tag             `vak-life:local`
  Compose service       `web`
  Container port        `3000`
  Local URL             `http://localhost:3000`

For another project, replace project-specific values and confirm the
selected Node release is supported when starting the work.

## 3. Prerequisites

Install and verify Git, Docker Desktop, WSL 2 (on Windows), and the
project's runtime/package manager.

``` powershell
docker --version
docker info
```

For an npm project, confirm `package.json` and `package-lock.json`
exist. Ensure the application builds successfully outside Docker before
containerizing it.

## 4. Next.js standalone output

For Next.js, add `output: "standalone"` to the existing `next.config.ts`
configuration. Preserve all existing project-specific options.

``` typescript
import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  output: "standalone",
  // Preserve the project's other existing options here.
};

export default nextConfig;
```

The build should generate `.next/standalone`. This is specific to the
Next.js deployment approach; other frameworks need their own production
build/runtime setup.

## 5. `.dockerignore`

Create `.dockerignore` at the repository root:

``` dockerignore
node_modules
.next
.git
.github
Dockerfile
docker-compose.yml
compose.yaml
.env*
!.env.example
npm-debug.log*
README.md
```

Review exclusions for each project. Do not exclude files needed at build
time. Keep real secrets out of the Docker build context and source
control.

## 6. Multi-stage Dockerfile

VAK.life uses three stages: dependency installation, application build,
and production runtime.

``` dockerfile
# Stage 1: Install dependencies
FROM node:26-trixie-slim AS deps
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

# Stage 2: Build application
FROM node:26-trixie-slim AS builder
WORKDIR /app

COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# Stage 3: Production runtime
FROM node:26-trixie-slim AS runner
WORKDIR /app

# Apply available OS package updates during image construction.
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

RUN groupadd --system --gid 1001 nodejs \
    && useradd --system --uid 1001 --gid nodejs nextjs

COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
COPY --from=builder --chown=nextjs:nodejs /app/public ./public

USER nextjs

EXPOSE 3000

CMD ["node", "server.js"]
```

Adaptation notes:

-   `npm ci` uses the committed lockfile for reproducible dependency
    installation.
-   `npm run build` must exist in the project's `package.json`.
-   Confirm standalone output and asset paths for the specific
    application.
-   The runtime user is non-root; retain and verify this security
    property.
-   OS package upgrades do not guarantee a vulnerability-free image.
-   Do not purge system packages such as Perl without checking
    dependencies and validating the resulting image.
-   Add runtime files required by native modules or application
    features.

## 7. Build the image

Run from the repository root:

``` powershell
docker build -t <project-name>:local .
```

VAK.life:

``` powershell
docker build -t vak-life:local .
```

A successful build ends with the image exported/tagged. For a clean
rebuild only:

``` powershell
docker build --no-cache -t vak-life:local .
```

## 8. Run once with `docker run` (initial smoke test)

A direct container run can be useful for the first smoke test:

``` powershell
docker run -d --name vak-life -p 3000:3000 vak-life:local
```

Open `http://localhost:3000`. Inspect:

``` powershell
docker ps
docker logs vak-life
```

Stop and remove the manually created container before starting the same
application through Compose:

``` powershell
docker stop vak-life
docker rm vak-life
```

For routine operation, use Compose as the single management interface
rather than mixing `docker run` and Compose.

## 9. Docker Compose

Create `compose.yaml` in the repository root:

``` yaml
services:
  web:
    build:
      context: .
      dockerfile: Dockerfile
    image: vak-life:local
    ports:
      - "3000:3000"
    environment:
      NODE_ENV: production
      PORT: 3000
      HOSTNAME: "0.0.0.0"
    restart: unless-stopped
    init: true
    healthcheck:
      test:
        - CMD
        - node
        - -e
        - "fetch('http://127.0.0.1:3000').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 30s
```

Adapt service name, ports, environment, health endpoint, and restart
policy for each application. If the application has a dedicated
readiness endpoint, prefer it over `/`.

### Common Compose commands

``` powershell
docker compose build
docker compose up -d --build
docker compose ps
docker compose logs -f
docker compose down
```

The `healthcheck` makes Docker periodically request the local
application endpoint from inside the container. `healthy` means the
configured check succeeded; `starting` means the grace period/checks are
still in progress; `unhealthy` means the configured checks repeatedly
failed. A healthy result is useful operational evidence, but does not
replace functional testing.

## 10. npm automation scripts

For npm projects, add these scripts to the existing `scripts` object in
`package.json`. Preserve the project's existing scripts:

``` json
{
  "scripts": {
    "dev-server": "next dev",
    "build": "next build",
    "start": "next start",
    "lint": "eslint",
    "docker:build": "docker compose build",
    "docker:up": "docker compose up -d --build",
    "docker:down": "docker compose down",
    "docker:ps": "docker compose ps",
    "docker:logs": "docker compose logs -f"
  }
}
```

Use them as follows:

  -----------------------------------------------------------------------
  Command                             Purpose
  ----------------------------------- -----------------------------------
  `npm run docker:build`              Build Compose image

  `npm run docker:up`                 Build and start services in
                                      background

  `npm run docker:down`               Stop and remove Compose
                                      containers/network

  `npm run docker:ps`                 Show service/container status,
                                      including health

  `npm run docker:logs`               Follow service logs
  -----------------------------------------------------------------------

Use `docker compose`, not the legacy `docker-compose` command, for
current Docker Compose v2 installations. Avoid keeping a second routine
`docker run` script once Compose is the standard workflow.

## 11. Local verification checklist

Run:

``` powershell
npm run docker:up
npm run docker:ps
npm run docker:logs
```

Verify:

-   The service is `Up`.
-   The health status becomes `(healthy)`.
-   The application opens at the mapped local URL.
-   No startup errors appear in logs.
-   A key user-facing page or flow works, not just the homepage.
-   Restart behavior works:

``` powershell
docker compose restart
docker compose ps
```

A local application being accessible and healthy confirms the local
container workflow; it does not mean it is deployed to production.

## 12. Security scanning --- deferred VAK.life work

Docker Scout commands used:

``` powershell
docker scout quickview vak-life:local
docker scout cves vak-life:local
docker scout recommendations vak-life:local
```

**VAK.life decision:** Vulnerability remediation is deliberately
deferred so the team can finish the local Docker/Compose workflow. This
is not a security approval and must be revisited before production
deployment.

Before production:

-   Scan the final application image.
-   Review critical/high findings and available fixed versions.
-   Rebuild from updated base images and dependencies.
-   Verify non-root runtime, secrets handling, exposed ports,
    provenance/attestations, and policy results.
-   Document any accepted residual risk; do not suppress findings merely
    to get a green score.

## 13. Common mistakes and fixes

  -----------------------------------------------------------------------
  Problem                             Correction
  ----------------------------------- -----------------------------------
  Dockerfile reports                  Use valid Dockerfile line
  `unknown instruction: &&`           continuation (`\`) or keep the
                                      `RUN` command on one line.

  PowerShell says `&&` is not a valid `RUN` belongs inside Dockerfile,
  statement separator                 not PowerShell. Run `docker build`
                                      or `docker compose` in PowerShell.

  `npm ci` fails                      Check that `package-lock.json`
                                      matches `package.json`.

  `.next/standalone` missing          Check `output: "standalone"` and
                                      the production build.

  Port 3000 already allocated         Stop/remove the old test container
                                      or choose another host port.

  Compose shows `starting`            Wait through the configured start
                                      period and check logs/health
                                      status.

  Compose shows `unhealthy`           Inspect logs and ensure the
                                      healthcheck URL/command matches the
                                      application.

  Scan still reports vulnerabilities  Review package-level findings on
                                      the final image; OS upgrades do not
                                      resolve every finding.
  -----------------------------------------------------------------------

## 14. Definition of done --- local Dockerization

-   [ ] Runtime and lockfile identified.
-   [ ] Framework production output configured.
-   [ ] `.dockerignore` reviewed.
-   [ ] Multi-stage Dockerfile builds successfully.
-   [ ] Compose service starts.
-   [ ] Application is reachable locally.
-   [ ] Health check reports healthy.
-   [ ] Logs and a key application flow verified.
-   [ ] Non-root runtime verified.
-   [ ] Secrets are not baked into the image.
-   [ ] Security findings are reviewed or explicitly tracked for later
    remediation.
-   [ ] Documentation and configuration committed to Git.

## 15. Reusability classification

  -----------------------------------------------------------------------
  Asset                   Classification          Guidance
  ----------------------- ----------------------- -----------------------
  Multi-stage             Adaptable               Reuse for compatible
  Node/Next.js Dockerfile                         Next.js applications;
  pattern                                         adjust runtime, assets,
                                                  and build commands.

  `.dockerignore`         Adaptable               Review required build
  baseline                                        inputs per project.

  Compose service pattern Adaptable               Adjust ports,
                                                  environment, health
                                                  endpoint, volumes, and
                                                  dependencies.

  npm Docker scripts      Adaptable               Use in npm projects;
                                                  scripts invoke Docker
                                                  Compose v2.

  Build/run/inspect       Reusable                Substitute project
  workflow                                        names, tags, and ports.

  Non-root runtime        Reusable                Check UID/GID and
  pattern                                         permissions.

  VAK.life names, ports,  Project-specific        Replace when adapting
  and environment values                          to another project.

  Security checklist      Reusable                Run for each
                                                  release/image.
  -----------------------------------------------------------------------

## 16. Next reusable engineering improvements

After this procedure is validated in more than one project, extract
suitable assets into the VAK Engineering Boilerplate:

-   Framework-specific Dockerfile templates.
-   `.dockerignore` and Compose templates.
-   Health-check conventions.
-   GitHub Actions build/test/scan workflows.
-   Deployment and rollback scripts.
-   Server hardening, monitoring, and backup procedures.

Keep project-specific configuration and secrets separate. Do not extract
unfinished VAK.life-only implementation as a universal template.

## 17. VAK.life implementation record

**Verified locally by the project owner in this work session:**

-   Docker image built successfully as `vak-life:local`.
-   Docker Compose service `vaklife-web-1` started.
-   Application was accessible at `http://localhost:3000`.
-   Compose health status was reported as `healthy`.
-   npm automation scripts for build, up, down, status, and logs were
    reported working.

**Not yet verified by this record:**

-   Latest GitHub remote commit containing all these changes.
-   Dell PowerEdge T150 deployment.
-   Production reverse proxy/HTTPS/domain configuration.
-   Completion of deferred vulnerability remediation.

Before reporting implementation progress, verify the repository branch,
latest commit SHA/message/timestamp, and relevant diffs.

------------------------------------------------------------------------

**Engineering principle:** Build once, document it, automate it, and
reuse it---while keeping project-specific configuration separate.
