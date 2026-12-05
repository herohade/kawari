#!/bin/sh
# Starts the image with the same restrictions as compose.yaml and checks that
# it serves the app correctly.
#
# Usage: sh docker/smoke-test.sh <image> [expected-commit]
set -eu

IMAGE="${1:?usage: smoke-test.sh <image> [expected-commit]}"
COMMIT="${2:-}"
PORT=18080
NAME="kawari-smoke-$$"
URL="http://127.0.0.1:$PORT"

fail() {
    echo "FAIL: $1" >&2
    exit 1
}

docker run -d --name "$NAME" -p "127.0.0.1:$PORT:8080" \
    --read-only --tmpfs /tmp:rw,noexec,nosuid,size=16m \
    --cap-drop ALL --security-opt no-new-privileges:true \
    --pids-limit 64 --memory 64m \
    "$IMAGE" >/dev/null
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true' EXIT

ready=0
for _ in $(seq 1 30); do
    if curl -sf -o /dev/null "$URL/healthz"; then
        ready=1
        break
    fi
    sleep 1
done
if [ "$ready" -ne 1 ]; then
    docker logs "$NAME" >&2 || true
    fail "the container did not start answering on /healthz"
fi

status() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
headers() { curl -s -o /dev/null -D - "$1" | tr -d '\r'; }

expect_status() {
    want="$1"
    shift
    got=$(status "$@")
    [ "$got" = "$want" ] || fail "expected HTTP $want, got $got for: $*"
}

expect_header() {
    headers "$1" | grep -qi "^$2" || fail "$1 is missing the header: $2"
}

# The app and its assets are served with the content types browsers require.
expect_status 200 "$URL/"
expect_header "$URL/" "content-type: text/html"
expect_header "$URL/app.js" "content-type: application/javascript"
expect_header "$URL/sw.js" "content-type: application/javascript"
expect_header "$URL/styles.css" "content-type: text/css"
expect_header "$URL/manifest.json" "content-type: application/json"

# Security headers are present on pages, scripts and error responses.
for path in / /app.js /diff.worker.js /sw.js /does-not-exist; do
    expect_header "$URL$path" "content-security-policy: .*frame-ancestors 'none'"
    expect_header "$URL$path" "x-content-type-options: nosniff"
    expect_header "$URL$path" "referrer-policy: no-referrer"
    expect_header "$URL$path" "x-frame-options: DENY"
    expect_header "$URL$path" "x-robots-tag: noindex"
    expect_header "$URL$path" "cache-control: no-cache"
done
if headers "$URL/" | grep -qi '^server: nginx/'; then
    fail "the Server header reveals the nginx version"
fi

# Only reads are allowed, and nothing outside the app is served.
expect_status 404 "$URL/does-not-exist"
expect_status 403 -X POST "$URL/"
expect_status 403 -X DELETE "$URL/app.js"
expect_status 404 "$URL/logo.png"
curl -sf "$URL/robots.txt" | tr -d '\r' | grep -q '^Disallow: /$' || fail "robots.txt does not disallow crawling"

# The footer names the commit the image was built from.
page=$(curl -sf "$URL/")
case "$page" in
    *%%COMMIT%%*) fail "index.html still contains the %%COMMIT%% placeholder" ;;
esac
if [ -n "$COMMIT" ]; then
    case "$page" in
        *"/commit/$COMMIT"*) ;;
        *) fail "index.html does not link to commit $COMMIT" ;;
    esac
fi

# The server does not run as root, and the image's own health check passes.
uid=$(docker exec "$NAME" id -u)
[ "$uid" != "0" ] || fail "nginx runs as root"
docker exec "$NAME" wget -q --spider http://127.0.0.1:8080/healthz || fail "the image's health check command fails"

echo "OK: $IMAGE serves the app correctly"
