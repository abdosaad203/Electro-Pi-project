#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -eq 0 ]; then
    echo "Usage: scan-images.sh image [image ...]" >&2
    exit 1
fi

scan_dir=$(mktemp -d)
trap 'rm -f -- "$scan_dir/image.tar"; rmdir -- "$scan_dir"' EXIT

failed=0

for image in "$@"; do
    echo
    echo "Scanning $image"

    docker image save -o "$scan_dir/image.tar" "$image"

    result=0

    docker run --rm \
        --mount "type=bind,source=$scan_dir,target=/scan,readonly" \
        --mount type=volume,source=microshop_trivy_cache,target=/root/.cache/trivy \
        aquasec/trivy:0.77.0 image \
        --input /scan/image.tar \
        --scanners vuln \
        --format table \
        --table-mode detailed \
        --severity HIGH,CRITICAL \
        --ignore-unfixed \
        --exit-code 10 \
        --timeout 10m \
        --no-progress || result=$?

    rm -f -- "$scan_dir/image.tar"

    case "$result" in
        0)
            echo "PASS: $image"
            ;;
        10)
            echo "FAIL: $image has fixable vulnerabilities"
            failed=1
            ;;
        *)
            echo "ERROR: Scan failed for $image" >&2
            exit "$result"
            ;;
    esac
done

exit "$failed"