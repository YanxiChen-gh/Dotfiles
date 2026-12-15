#!/bin/sh
set -eu

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/expose-port.sh"
TMP="${TMPDIR:-/tmp}/dotfiles-e2e-expose-port-$$"
SOCKS_PID=

cleanup() {
    if [ -n "$SOCKS_PID" ]; then
        kill "$SOCKS_PID" 2>/dev/null || true
    fi
    rm -rf "$TMP"
}
trap cleanup EXIT INT TERM

mkdir -p "$TMP/bin"

cat >"$TMP/bin/just" <<'EOF'
#!/bin/sh
: >"$FAKE_JUST_CALLED"
exit 99
EOF

cat >"$TMP/bin/curl" <<'EOF'
#!/bin/sh
output_file=
write_format=
while [ "$#" -gt 0 ]; do
    case "$1" in
        -o)
            output_file=$2
            shift 2
            ;;
        -w)
            write_format=$2
            shift 2
            ;;
        *)
            shift
            ;;
    esac
done
if [ -n "$output_file" ] && [ "$output_file" != /dev/null ]; then
    if [ -n "${FAKE_CURL_BODY_FILE:-}" ]; then
        cp "$FAKE_CURL_BODY_FILE" "$output_file"
    else
        printf '%s' "${FAKE_CURL_BODY:-}" >"$output_file"
    fi
fi
case "$write_format" in
    *content_type*) printf '%s\n%s' "${FAKE_CURL_STATUS:-204}" "${FAKE_CURL_CONTENT_TYPE:-application/json}" ;;
    *) printf '%s' "${FAKE_CURL_STATUS:-204}" ;;
esac
EOF

chmod +x "$TMP/bin/just" "$TMP/bin/curl"

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

PATH="$TMP/bin:$PATH"
FAKE_JUST_CALLED="$TMP/just.called"
export FAKE_JUST_CALLED
export PATH

output=$("$SCRIPT" 4387 /session/local 2>"$TMP/local.err")
[ "$output" = "http://127.0.0.1:4387/session/local" ] || fail "local auto URL mismatch: $output"
grep -q 'verified loopback service (204)' "$TMP/local.err" || fail "loopback verification was not reported"
grep -q 'automatic port forwarding is assumed' "$TMP/local.err" || fail "forwarding assumption was not reported"

output=$("$SCRIPT" --local 4387 /session/override 2>"$TMP/override.err")
[ "$output" = "http://127.0.0.1:4387/session/override" ] || fail "local override URL mismatch: $output"

output=$("$SCRIPT" 4387 /session/remote 2>"$TMP/remote.err")
[ "$output" = "http://127.0.0.1:4387/session/remote" ] || fail "remote default URL mismatch: $output"

if FAKE_CURL_STATUS=500 "$SCRIPT" 4387 /broken >"$TMP/broken.out" 2>"$TMP/broken.err"; then
    fail "failed loopback verification should fail"
fi
[ ! -s "$TMP/broken.out" ] || fail "failed verification wrote stdout"
grep -q 'loopback service verification failed (500)' "$TMP/broken.err" || fail "failed verification error missing"

if "$SCRIPT" invalid / >"$TMP/invalid.out" 2>"$TMP/invalid.err"; then
    fail "invalid port should fail"
fi
grep -q 'local port must be an integer' "$TMP/invalid.err" || fail "invalid port error missing"

if "$SCRIPT" --local 4387 no-leading-slash >"$TMP/path.out" 2>"$TMP/path.err"; then
    fail "invalid path should fail"
fi
grep -q "verify path must start with '/'" "$TMP/path.err" || fail "invalid path error missing"

[ ! -e "$FAKE_JUST_CALLED" ] || fail "generic exposure invoked a just recipe"
