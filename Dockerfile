# ============================================================
# STAGE 1: INSTALL DEPENDENCIES
# ============================================================

# WHAT:
# Uses the official Node.js 26 image based on Debian 13 (Trixie).
# 'slim' provides a smaller operating system image.
# 'AS deps' assigns the name 'deps' to this build stage.
#
# WHY:
# We isolate dependency installation from application building
# so Docker can reuse the dependency layer when source code changes.
FROM node:26-trixie-slim AS deps

# WHAT:
# Sets /app as the working directory inside the container.
#
# WHY:
# All subsequent commands execute relative to this directory.
WORKDIR /app

# WHAT:
# Copies package.json and package-lock.json into /app.
#
# WHY:
# These files define the application dependencies.
# Copying them separately allows Docker to cache dependency
# installation when application source code changes.
COPY package.json package-lock.json ./

# WHAT:
# Installs dependencies using the package-lock.json file.
#
# WHY:
# npm ci provides a predictable dependency installation.
# It is particularly suitable for automated CI/CD builds.
RUN npm ci


# ============================================================
# STAGE 2: BUILD APPLICATION
# ============================================================

# WHAT:
# Starts a new build stage using the same Node.js 26 image.
# 'AS builder' identifies this stage as the application builder.
#
# WHY:
# Separates application compilation from dependency installation
# and production execution.
FROM node:26-trixie-slim AS builder

# WHAT:
# Sets the working directory to /app.
WORKDIR /app

# WHAT:
# Copies installed node_modules from the deps stage.
#
# WHY:
# Reuses the dependencies installed in Stage 1 instead of
# downloading and installing them again.
COPY --from=deps /app/node_modules ./node_modules

# WHAT:
# Copies the remaining project files into the build stage.
#
# WHY:
# Provides the application source code, configuration files,
# components and other resources required for building.
# The .dockerignore file excludes unnecessary files.
COPY . .

# WHAT:
# Executes the application's build script.
#
# WHY:
# Generates the optimized Next.js production application.
# With output: "standalone" enabled in next.config.ts,
# Next.js generates the .next/standalone directory.
RUN npm run build


# ============================================================
# STAGE 3: PRODUCTION RUNTIME
# ============================================================

# WHAT:
# Starts a fresh Node.js 26 Debian Slim image.
# 'AS runner' identifies this as the final runtime stage.
#
# WHY:
# Creates a clean production environment without carrying
# unnecessary build tools and source files into the final image.
FROM node:26-trixie-slim AS runner

# WHAT:
# Sets /app as the application's working directory.
WORKDIR /app


# ------------------------------------------------------------
# SECURITY: OPERATING SYSTEM PACKAGE UPDATES
# ------------------------------------------------------------

# WHAT:
# 1. apt-get update: Refreshes Debian package information.
# 2. apt-get upgrade -y: Installs available package updates.
# 3. apt-get clean: Removes downloaded package archives.
# 4. rm -rf: Removes cached package index files.
#
# WHY:
# Helps ensure the runtime image contains updated operating
# system packages and avoids retaining unnecessary package caches.
#
# NOTE:
# Regularly rebuild the image to incorporate newer security fixes.
RUN apt-get update && 
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y && 
apt-get clean && 
rm -rf /var/lib/apt/lists/*


# ------------------------------------------------------------
# ENVIRONMENT CONFIGURATION
# ------------------------------------------------------------

# WHAT:
# Identifies the application as running in production mode.
#
# WHY:
# Enables production-specific behavior in Node.js and Next.js.
ENV NODE_ENV=production

# WHAT:
# Defines the application listening port.
#
# WHY:
# Next.js standalone server uses this port unless overridden.
ENV PORT=3000

# WHAT:
# Makes the application listen on all network interfaces
# inside the container.
#
# WHY:
# Allows Docker networking and other services, such as Nginx,
# to communicate with the application.
ENV HOSTNAME="0.0.0.0"


# ------------------------------------------------------------
# SECURITY: CREATE A NON-ROOT USER
# ------------------------------------------------------------

# WHAT:
# Creates a system group named 'nodejs' with GID 1001.
# Creates a system user named 'nextjs' with UID 1001.
# Assigns the user to the nodejs group.
#
# WHY:
# Running applications as root increases security risks.
# A dedicated non-root user follows the Principle of Least
# Privilege and limits the impact of potential compromise.
RUN groupadd --system --gid 1001 nodejs && 
useradd --system --uid 1001 --gid nodejs nextjs


# ------------------------------------------------------------
# COPY REQUIRED PRODUCTION APPLICATION FILES
# ------------------------------------------------------------

# WHAT:
# Copies the Next.js standalone production package from
# the builder stage into the current runtime directory.
#
# WHY:
# Contains the generated server.js, required application files
# and production dependencies needed to run Next.js.
#
# --from=builder:
# Retrieves files from Stage 2 rather than the host machine.
#
# --chown=nextjs:nodejs:
# Assigns ownership to the non-root application user and group.
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./


# WHAT:
# Copies generated static assets into the .next/static directory.
#
# WHY:
# These assets include generated JavaScript and CSS files
# required by browsers to render the Next.js application.
#
# NOTE:
# Next.js does not automatically copy this directory
# into the standalone output.
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static


# WHAT:
# Copies the project's public directory into the runtime image.
#
# WHY:
# Makes manually maintained public assets available to the
# application, such as logos, images, icons and robots.txt.
#
# NOTE:
# This assumes the public directory exists in the project.
COPY --from=builder --chown=nextjs:nodejs /app/public ./public


# ------------------------------------------------------------
# SECURITY: SWITCH TO NON-ROOT USER
# ------------------------------------------------------------

# WHAT:
# Switches the active container user to 'nextjs'.
#
# WHY:
# All subsequent container processes, including the application,
# execute without root privileges.
USER nextjs


# ------------------------------------------------------------
# NETWORK CONFIGURATION
# ------------------------------------------------------------

# WHAT:
# Documents that the application listens on port 3000.
#
# WHY:
# Helps identify the port used by the application.
#
# IMPORTANT:
# EXPOSE does not publish the port to the host or internet.
# Actual port publishing is configured through Docker run
# or Docker Compose networking.
EXPOSE 3000


# ------------------------------------------------------------
# APPLICATION STARTUP
# ------------------------------------------------------------

# WHAT:
# Executes the generated Next.js standalone server.
#
# WHY:
# Starts the production application when the container launches.
#
# JSON/exec form:
# Runs Node.js directly rather than through an intermediate shell.
CMD ["node", "server.js"]