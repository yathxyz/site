#!/usr/bin/env bash
set -euo pipefail

public=$(realpath -- "$1")
work=$(mktemp -d)
server=
cleanup() {
    if [[ -n $server ]]; then
        kill "$server" 2>/dev/null || true
        wait "$server" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
ln -s "$public" "$work/public"
cp -- "$2" "$work/Caddyfile.site"
cd -- "$work"
cat > Caddyfile <<'CADDY'
{
    admin off
}
http://127.0.0.1:18080 {
    bind 127.0.0.1
    import Caddyfile.site
}
CADDY
caddy run --config Caddyfile --adapter caddyfile >caddy.log 2>&1 &
server=$!
base=http://127.0.0.1:18080
fail() { printf '%s\n' "$*" >&2; exit 1; }
for ((attempt = 0; attempt < 50; attempt++)); do
    if curl -fsS --max-time 1 -o /dev/null "$base/" 2>/dev/null; then break; fi
    if ! kill -0 "$server" 2>/dev/null; then break; fi
    sleep 0.1
done
if ((attempt == 50)) || ! kill -0 "$server" 2>/dev/null; then
    cat caddy.log >&2
    fail 'Caddy did not start'
fi

request() {
    local path=$1 expected_status=$2 file=$3 status type
    shift 3
    case $file in
        *.html) type=text/html ;;
        *.txt)  type=text/plain ;;
        *.md)   type=text/markdown ;;
    esac
    status=$(curl -sS --max-time 3 -D headers -o body -w '%{http_code}' "$@" "$base$path")
    [[ $status == "$expected_status" ]] || fail "$path: expected $expected_status, got $status"
    tr -d '\r' < headers > headers.lf
    grep -Fxiq "Content-Type: $type; charset=utf-8" headers.lf || fail "$path: wrong Content-Type"
    grep -Fxiq 'Vary: Accept, User-Agent' headers.lf || fail "$path: wrong Vary"
    cmp -s body "$public/$file" || fail "$path: expected body $file"
}

request / 200 index.html -A 'Mozilla/5.0'
request /works 200 works.txt -A 'curl/8'
request / 200 index.txt -A 'Wget/1.25'
request /works 200 works.txt -A 'HTTPie/3'
request /works 200 works.md -A 'curl/8' -H 'Accept: text/html, text/markdown'
request /works 200 works.md -A 'Mozilla/5.0 (compatible; ChatGPT-User/1.0)'
request /works.txt 200 works.txt -H 'Accept: text/markdown'
request /works.md 200 works.md -A 'curl/8'
request /index.html 200 index.html -A 'curl/8' -H 'Accept: text/markdown'
request /missing 404 _errors/404.html -A 'Mozilla/5.0'
request /missing 404 _errors/404.txt -A 'curl/8'
request /missing 404 _errors/404.md -H 'Accept: text/markdown'
request /missing.md 404 _errors/404.md -A 'curl/8'
request /_errors/404.html 404 _errors/404.html
request /llms.txt 200 llms.txt -H 'Accept: text/markdown'
pages=("$public"/*.md)
for page in "${pages[@]}"; do
    page=${page##*/}
    grep -Eq "^- \[[^]]+\]\(/${page%.md}\.md\): .+" body || fail "llms.txt: missing entry for $page"
done
[[ $(grep -c '^- \[' body) == "${#pages[@]}" ]] || fail 'llms.txt: expected one entry per page'

# Games are served as files, whoever asks.
game() {
    local path=$1 file=$2 status
    shift 2
    status=$(curl -sS --max-time 5 -D headers -o body -w '%{http_code}' "$@" "$base$path")
    [[ $status == 200 ]] || fail "$path: expected 200, got $status"
    tr -d '\r' < headers > headers.lf
    grep -Fxiq 'Content-Type: text/html; charset=utf-8' headers.lf || fail "$path: wrong Content-Type"
    grep -Fxiq 'Cache-Control: no-cache' headers.lf || fail "$path: wrong Cache-Control"
    cmp -s body "$public/$file" || fail "$path: expected body $file"
}
moved() {
    local path=$1 to=$2 status
    status=$(curl -sS --max-time 3 -D headers -o /dev/null -w '%{http_code}' "$base$path")
    [[ $status == 308 ]] || fail "$path: expected 308, got $status"
    tr -d '\r' < headers > headers.lf
    grep -Fxiq "Location: $to" headers.lf || fail "$path: expected redirect to $to"
}
game /games/podyezd/ games/podyezd/index.html -A 'Mozilla/5.0'
game /games/podyezd/ games/podyezd/index.html -A 'curl/8'
game /games/podyezd/ games/podyezd/index.html -A 'Mozilla/5.0 (compatible; Claude-User/1.0)' -H 'Accept: text/markdown'
moved /games/podyezd /games/podyezd/
moved /games/ /games
request /games 200 games.html -A 'Mozilla/5.0'
request /games 200 games.txt -A 'curl/8'
request /games/missing/ 404 _errors/404.html -A 'Mozilla/5.0'
printf 'HTTP negotiation, 404s, llms.txt and games passed\n'
