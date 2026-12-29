#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

umask 077

if [[ -L .secrets ]]; then
    echo "Invalid secrets directory" >&2
    exit 1
fi

mkdir -p .secrets
chmod 700 .secrets

for name in postgres_password redis_password jwt_secret internal_token admin_password; do
    file=".secrets/$name"

    if [[ -e "$file" || -L "$file" ]]; then
        if [[ ! -f "$file" || ! -s "$file" || -L "$file" ]]; then
            echo "Invalid secret file: $name" >&2
            exit 1
        fi

        echo "Keeping $name"
    else
        value=$(openssl rand -hex 32)
        printf '%s\n' "$value" > "$file"
        echo "Created $name"
    fi

    chmod 644 "$file"
done

echo "Secrets are ready"