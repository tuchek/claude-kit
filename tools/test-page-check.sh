#!/bin/bash
# Tests global/skills/page-check/check.mjs: 26 cases against a fixture server of its own, about
# 30 s. Run it by hand after a change to page-check: tools/test-page-check.sh
#
# Needs node, Chrome (CHROME_PATH overrides the usual places), jq and perl. It takes a free port,
# works in a temp folder and stops what it started. Prints one line per failure and exits 1 when
# anything failed.

set -u
cd "$(dirname "$0")/.." || exit 1
CHECK=$PWD/global/skills/page-check/check.mjs

for tool in node jq perl; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "FAIL: $tool is not on PATH"
    exit 1
  }
done

tmp=$(mktemp -d)
# page-check puts its Chrome profiles under TMPDIR, so every Chrome of this run names this folder.
export TMPDIR=$tmp/profiles
mkdir -p "$TMPDIR" "$tmp/killed"
server=
cleanup() {
  [ -n "$server" ] && kill "$server" 2>/dev/null
  pkill -9 -f "user-data-dir=$tmp/" 2>/dev/null
  rm -rf "$tmp"
}
trap cleanup EXIT

fails=0
cases=0
fail() {
  echo "FAIL: $*"
  fails=$((fails + 1))
}

# limited <seconds> <command>...: the command, ended by an alarm when it takes longer.
limited() {
  perl -e 'alarm shift; exec @ARGV or die "cannot run $ARGV[0]\n"' "$@"
}

# --- Fixture server ----------------------------------------------------------

cat >"$tmp/server.mjs" <<'EOF'
import { appendFileSync, renameSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';

const [portFile, writeLog] = process.argv.slice(2);
const head = '<!doctype html><meta name="viewport" content="width=device-width"><title>T</title>'
  + '<link rel="icon" href="data:,">';
// Every write names the query of the page that sent it, so two runs can share the server.
const post = (name) => `fetch('/hit' + location.search + '-${name}', { method: 'POST' }).catch(() => {});`;

const pages = {
  '/clean': '<h1>Clean</h1>',
  '/error': '<script>console.error("boom"); null.x</script>',
  '/wide': '<div style="overflow:hidden"><p style="width:3000px">clipped</p></div>'
    + '<div class="wide card" style="width:600px;background:red">wide</div>',
  '/hidden': '<style>body{overflow-x:hidden}</style><div style="width:2000px">cut off</div>',
  '/dialogs': '<script>alert("a"); addEventListener("beforeunload", (e) => { e.preventDefault(); e.returnValue = "x"; });'
    + 'addEventListener("pagehide", () => navigator.sendBeacon("/hit?dialogs-pagehide", "1"))</script><p>x</p>',
  '/redirect': '<script>setTimeout(() => location.replace("/clean"), 350)</script>',
  '/em': '<style>p{color:red}@media(min-width:60em){p{color:blue}}</style><p>em</p>',
  '/motion': '<style>p{color:red}@media(prefers-reduced-motion:reduce){p{color:blue}}</style><p>motion</p>',
  '/js': '<p id="a">off</p><script>a.textContent = "on"</script>',
  '/preload': '<link rel="preload" as="script" href="/worker.js"><p>x</p>',
  '/block': '<script src="/beacon.js"></script><p>x</p>',
  '/missing-asset': '<img src="/nope.png">',
  '/slow': '<img src="/hang.png">',
  '/api': '<p id="t">-</p><script>fetch("/api/data").then((r) => r.json()).then((j) => t.textContent = j.n)</script>',
  '/click': '<input id="i"><button id="go" onclick="document.title = i.value + pointer()">go</button>'
    + '<script>const pointer = () => matchMedia("(pointer: coarse)").matches ? " coarse" : " fine"</script>',
  '/writes': `<script>
    navigator.sendBeacon('/hit' + location.search + '-beacon', '1');
    ${post('fetch')}
    fetch('/hit' + location.search + '-keepalive', { method: 'POST', keepalive: true }).catch(() => {});
    new Worker('/worker.js' + location.search);
    navigator.serviceWorker.register('/service-worker.js' + location.search);
    addEventListener('pagehide', () => navigator.sendBeacon('/hit' + location.search + '-pagehide', '1'));
    const frame = document.createElement('iframe');
    frame.src = 'http://localhost:' + location.port + '/frame' + location.search;
    document.documentElement.append(frame);
  </script>`,
  '/frame': `<script>${post('frame')}</script>`,
};

const scripts = {
  '/beacon.js': 'console.error("beacon ran")',
  '/worker.js': post('worker'),
  '/service-worker.js': post('serviceworker'),
};

const server = createServer((request, response) => {
  const path = new URL(request.url, 'http://fixture').pathname;
  if (path === '/hang.png') return;
  if (path === '/hit') {
    appendFileSync(writeLog, `${request.method} ${request.url}\n`);
    response.statusCode = 204;
    response.end();
  } else if (scripts[path]) {
    response.setHeader('content-type', 'text/javascript');
    response.end(scripts[path]);
  } else if (pages[path]) {
    response.setHeader('content-type', 'text/html');
    response.end(head + pages[path]);
  } else {
    response.statusCode = 404;
    response.end('no');
  }
});

server.listen(0, '127.0.0.1', () => {
  writeFileSync(`${portFile}.new`, String(server.address().port));
  renameSync(`${portFile}.new`, portFile);
});
EOF

cat >"$tmp/click.mjs" <<'EOF'
export const before = (page) => page.send('Page.addScriptToEvaluateOnNewDocument', { source: 'window.early = 1' });

export default async (page) => {
  await page.click('#i');
  await page.type('hey');
  await page.click('#go');
  return { title: await page.eval('document.title'), early: await page.eval('window.early') };
};
EOF

# Throws outside the awaited chain of its default export.
cat >"$tmp/crash.mjs" <<'EOF'
export default async (page) => {
  page.eval('null.x');
  await page.wait(500);
};
EOF

: >"$tmp/writes.log"
node "$tmp/server.mjs" "$tmp/port" "$tmp/writes.log" >"$tmp/server.log" 2>&1 &
server=$!
# Disowned, so that bash says nothing when cleanup ends it.
disown "$server"
for _ in $(seq 50); do
  [ -s "$tmp/port" ] && break
  sleep 0.1
done
[ -s "$tmp/port" ] || {
  echo "FAIL: the fixture server did not start: $(tr '\n' ' ' <"$tmp/server.log")"
  exit 1
}
port=$(cat "$tmp/port")
U=http://127.0.0.1:$port
closed_port=$(node -e 'const s = require("net").createServer().listen(0, "127.0.0.1", () => { console.log(s.address().port); s.close(); })')

# The route case also sends a request to another origin with a header that needs a preflight.
cat >"$tmp/route.mjs" <<EOF
export const before = async (page) => {
  page.route('/api/data', { body: { n: 42 } });
  page.route('/cross-origin', { body: { n: 7 } });
};

export default async (page) => ({
  same: await page.eval("document.querySelector('#t').textContent"),
  cross: await page.eval(() => fetch('http://localhost:$port/cross-origin', { headers: { authorization: 'x' } })
    .then((r) => r.json()).then((j) => j.n).catch(String)),
});
EOF

# --- Running and judging ------------------------------------------------------

pids=()

# start <name> <check.mjs arguments>...: one case in the background.
start() {
  local name=$1
  shift
  {
    limited 90 node "$CHECK" "$@" >"$tmp/$name.out" 2>"$tmp/$name.err"
    echo $? >"$tmp/$name.exit"
  } &
  pids+=("$!")
}

# Waits for the started cases by their ids: a plain wait would also wait for the server.
finish() {
  wait "${pids[@]}"
  pids=()
}

said() {
  cat "$tmp/$1.out" "$tmp/$1.err" | tr '\n' ' ' | cut -c1-600
}

# expect <name> <exit status> <jq filter over the array of output lines>
expect() {
  local got
  cases=$((cases + 1))
  got=$(cat "$tmp/$1.exit")
  if [ "$got" != "$2" ]; then
    fail "$1: exit $got, expected $2: $(said "$1")"
  elif ! jq -s -e "$3" "$tmp/$1.out" >/dev/null 2>&1; then
    fail "$1: expected $3, got: $(said "$1")"
  fi
}

# --- The cases ----------------------------------------------------------------

color='getComputedStyle(document.querySelector("p")).color'
red='"rgb(255, 0, 0)"'
blue='"rgb(0, 0, 255)"'

start 404 --width 1200 "$U/none"
start em100 --width 1200 "$U/em" --eval "$color"
start em200 --width 1200 --text 200 "$U/em" --eval "$color"
start motion --width 1200 --media prefers-reduced-motion=reduce "$U/motion" --eval "$color"
start nojs --width 1200 --no-js "$U/js" --eval 'document.querySelector("#a").textContent' --shot "$tmp/shots"
start block-off --width 1200 "$U/block"
finish

start block-on --width 1200 --block '*beacon.js' "$U/block"
start asset --width 1200 "$U/missing-asset"
start run "$U/click" --run "$tmp/click.mjs"
start scale --width 1200 --scale 2 "$U/clean" --eval devicePixelRatio
PAGE_CHECK_LIMIT_MS=3000 start slow --width 1200 "$U/slow"
start refused --width 1200 "http://127.0.0.1:$closed_port/"
finish

start usage
start unknown-option --nope "$U/clean"
CHROME_PATH=$tmp/no-chrome start no-chrome "$U/clean"
start clean "$U/clean"
start error --width 1200 "$U/error"
start wide "$U/wide"
start route --width 1200 "$U/api" --run "$tmp/route.mjs"
start flag --width 1200 --chrome-arg=--user-agent=Tester/1 "$U/clean" --eval navigator.userAgent
finish

start writes-stopped --width 1200 --wait 1500 "$U/writes?stopped"
start writes-allowed --width 1200 --wait 1500 --allow-writes "$U/writes?allowed"
finish

start hidden "$U/hidden"
start dialogs --width 1200 "$U/dialogs" --eval 1
start redirect --width 1200 "$U/redirect"
start preload --width 1200 --no-js "$U/preload"
start crash --width 1200 "$U/clean" --run "$tmp/crash.mjs"
finish

expect hidden 0 'length == 2 and all(.[]; .overflow == {px: 0, by: null})'
expect dialogs 0 '.[0].stopped | length == 1 and (.[0] | endswith("dialogs-pagehide"))'
expect redirect 0 '.[0] | .title == "T" and .errors == []'
expect preload 0 '.[0].failed == []'
expect crash 2 'length == 0'
if [ -n "$(ls "$TMPDIR")" ]; then
  fail "these Chrome profiles were left behind: $(ls "$TMPDIR" | tr '\n' ' ')"
fi
expect 404 1 '.[0].status == 404'
expect em100 0 ".[0].eval == $blue"
expect em200 0 ".[0].eval == $red"
expect motion 0 ".[0].eval == $blue"
expect nojs 0 '.[0] | .eval == "off" and .cls == null'
[ -s "$tmp/shots/js-1200.png" ] || fail "nojs: --shot wrote no js-1200.png"
expect block-off 1 '.[0].errors == ["beacon ran"]'
expect block-on 0 '.[0] | .errors == [] and .failed == []'
expect asset 1 '.[0].failed | length == 1 and (.[0] | startswith("404 ") and endswith("/nope.png"))'
expect run 0 'length == 2 and .[0].run == {title: "hey coarse", early: 1} and .[1].run == {title: "hey fine", early: 1}'
expect scale 0 '.[0].eval == 2'
expect slow 1 '.[0].errors == ["page-check: not finished after 3 s"]'
expect refused 1 '.[0] | .status == null and (.errors[0] | contains("ERR_CONNECTION_REFUSED"))'

# Wrong usage, in three ways, is one case.
for name in unknown-option no-chrome; do
  [ "$(cat "$tmp/$name.exit")" = 2 ] || fail "usage, $name: exit $(cat "$tmp/$name.exit"), expected 2: $(said "$name")"
done
expect usage 2 'length == 0'
grep -q '^usage: check.mjs' "$tmp/usage.err" || fail "usage: no usage text on stderr: $(said usage)"

expect clean 0 'map(.width) == [390, 1440] and all(.[]; .status == 200 and .errors == [] and .failed == [] and .overflow.px == 0)'
expect error 1 '.[0].errors | .[0] == "boom" and (.[1] | startswith("TypeError"))'
expect wide 1 '.[0].overflow.px > 0 and .[0].overflow.by == "div.wide.card" and .[1].overflow == {px: 0, by: null}'
expect route 0 '.[0].run == {same: "42", cross: 7}'
expect flag 0 '.[0].eval == "Tester/1"'

sleep 0.3
sent='["beacon","fetch","frame","keepalive","pagehide","serviceworker","worker"]'
expect writes-stopped 0 "[.[0].stopped[] | split(\"-\") | last] | sort == $sent"
if grep -q 'stopped-' "$tmp/writes.log"; then
  fail "writes-stopped: these reached the server: $(grep 'stopped-' "$tmp/writes.log" | tr '\n' ' ')"
fi
expect writes-allowed 0 '.[0].stopped == []'
for name in beacon fetch keepalive pagehide; do
  grep -q "allowed-$name\$" "$tmp/writes.log" || fail "writes-allowed: the $name write never reached the server"
done

# Chrome must not outlive a node that was killed without a chance to clean up.
chromes() {
  pgrep -f "user-data-dir=$tmp/killed/" | wc -l | tr -d ' '
}
TMPDIR=$tmp/killed perl -e 'alarm shift; exec @ARGV' 60 node "$CHECK" --width 1200 "$U/slow" >/dev/null 2>&1 &
node_pid=$!
disown "$node_pid"
for _ in $(seq 100); do
  [ "$(chromes)" -gt 0 ] && break
  sleep 0.1
done
sleep 1
before=$(chromes)
kill -9 "$node_pid" 2>/dev/null
for _ in $(seq 50); do
  [ "$(chromes)" = 0 ] && break
  sleep 0.1
done
cases=$((cases + 1))
if [ "$before" = 0 ]; then
  fail "killed: no Chrome was running before node was killed"
elif [ "$(chromes)" != 0 ]; then
  fail "killed: $(chromes) Chrome processes outlive a killed node"
fi

if [ "$fails" -gt 0 ]; then
  echo "$fails page-check failure(s)"
  exit 1
fi
echo "all $cases page-check cases passed"
