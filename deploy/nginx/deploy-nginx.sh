#!/usr/bin/env bash

set -Eeuo pipefail

# Locate the Nginx template relative to this script.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/vak-life.conf.template"

# Nginx configuration locations.
SITE_AVAILABLE="/etc/nginx/sites-available/vak-life"
SITE_ENABLED="/etc/nginx/sites-enabled/vak-life"

# Validate the deployment configuration.
if [[ -z "${VAK_UPSTREAM:-}" ]]; then
    echo "Error: VAK_UPSTREAM is not set."
    echo "Example: VAK_UPSTREAM=127.0.0.1:3000"
    exit 1
fi

if [[ ! "$VAK_UPSTREAM" =~ ^[A-Za-z0-9.-]+:[0-9]{1,5}$ ]]; then
    echo "Error: Invalid VAK_UPSTREAM format."
    exit 1
fi

PORT="${VAK_UPSTREAM##*:}"

if (( PORT < 1 || PORT > 65535 )); then
    echo "Error: Invalid upstream port."
    exit 1
fi

if [[ ! -f "$TEMPLATE" ]]; then
    echo "Error: Nginx template not found: $TEMPLATE"
    exit 1
fi

if ! command -v envsubst >/dev/null 2>&1; then
    echo "Error: envsubst is missing."
    echo "Install it using: sudo apt install gettext-base"
    exit 1
fi

# Render only the VAK_UPSTREAM variable.
RENDERED="$(mktemp)"
BACKUP="$(mktemp)"

HAD_CONFIG=false
CREATED_LINK=false
CHANGED_CONFIG=false

cleanup() {
    rm -f "$RENDERED" "$BACKUP"
}

rollback() {
    echo "Deployment failed. Restoring previous configuration..."

    if [[ "$CHANGED_CONFIG" == true ]]; then
        if [[ "$HAD_CONFIG" == true ]]; then
            sudo cp -a "$BACKUP" "$SITE_AVAILABLE"
        else
            sudo rm -f "$SITE_AVAILABLE"
        fi
    fi

    if [[ "$CREATED_LINK" == true ]]; then
        sudo rm -f "$SITE_ENABLED"
    fi
}

trap cleanup EXIT
trap 'rollback; exit 1' ERR

envsubst '${VAK_UPSTREAM}' < "$TEMPLATE" > "$RENDERED"

# Preserve the existing configuration before replacing it.
if sudo test -f "$SITE_AVAILABLE"; then
    sudo cp -a "$SITE_AVAILABLE" "$BACKUP"
    HAD_CONFIG=true
fi

# Avoid replacing an unrelated Nginx site.
if sudo test -e "$SITE_ENABLED" && ! sudo test -L "$SITE_ENABLED"; then
    echo "Error: $SITE_ENABLED already exists and is not a symlink."
    exit 1
fi

if sudo test -L "$SITE_ENABLED"; then
    LINK_TARGET="$(sudo readlink "$SITE_ENABLED")"

    if [[ "$LINK_TARGET" != "$SITE_AVAILABLE" ]]; then
        echo "Error: Existing Nginx symlink points elsewhere."
        exit 1
    fi
else
    sudo ln -s "$SITE_AVAILABLE" "$SITE_ENABLED"
    CREATED_LINK=true
fi

sudo install -m 644 "$RENDERED" "$SITE_AVAILABLE"
CHANGED_CONFIG=true

# Validate before reloading Nginx.
sudo nginx -t
sudo systemctl reload nginx

trap - ERR

echo "Nginx deployment successful."
echo "Upstream: $VAK_UPSTREAM"