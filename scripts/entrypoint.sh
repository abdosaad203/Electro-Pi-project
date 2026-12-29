#!/bin/sh
set -eu

if [ "$#" -lt 2 ]; then
    echo "Usage: entrypoint.sh <service> <command>" >&2
    exit 1
fi

service=$1
shift
secret_dir=${SECRETS_DIR:-/run/secrets}

read_secret() {
    file="$secret_dir/$1"

    if [ ! -r "$file" ] || [ ! -s "$file" ]; then
        echo "Missing or empty secret: $1" >&2
        return 1
    fi

    value=$(cat "$file") || return 1
    if [ -z "$value" ]; then
        echo "Empty secret: $1" >&2
        return 1
    fi

    printf '%s' "$value"
}

case "$service" in
    gateway|tests) db="" ;;
    user-service) db=users_db ;;
    product-service) db=products_db ;;
    order-service) db=orders_db ;;
    notification-service) db=notifications_db ;;
    *) echo "Unknown service: $service" >&2; exit 1 ;;
esac

redis_password=$(read_secret redis_password)
export REDIS_URL="redis://:${redis_password}@redis:6379"

if [ "$service" != "gateway" ]; then
    postgres_password=$(read_secret postgres_password)
    db_url="postgres://app:${postgres_password}@postgres:5432"

    if [ "$service" = "tests" ]; then
        export DATABASE_BASE_URL="$db_url"
    else
        export DATABASE_URL="$db_url/$db"
    fi
fi

if [ "$service" != "tests" ]; then
    INTERNAL_TOKEN=$(read_secret internal_token)
    export INTERNAL_TOKEN
fi

if [ "$service" = "gateway" ] || [ "$service" = "user-service" ]; then
    JWT_SECRET=$(read_secret jwt_secret)
    export JWT_SECRET
fi

if [ "$service" = "user-service" ] || [ "$service" = "tests" ]; then
    ADMIN_PASSWORD=$(read_secret admin_password)
    export ADMIN_PASSWORD
fi

exec "$@"