#!/usr/bin/env node
// page-check: opens pages in the installed Chrome over the DevTools protocol and reports what
// broke. Node's standard library only, no npm package. SKILL.md beside this file says how to use it.

import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

// The most one page at one width may take. The variable lets the tests use a short limit.
const LIMIT_MS = Number(process.env.PAGE_CHECK_LIMIT_MS ?? 30000);
const SELECTOR_WAIT_MS = 10000;
const LEAVE_MS = 3000;
const LEAVE_SETTLE_MS = 200;
const PHONE_BELOW_PX = 700;
const SAFE_METHODS = ['GET', 'HEAD', 'OPTIONS'];
const KEY_CODES = { Enter: 13, Tab: 9, Escape: 27, ArrowUp: 38, ArrowDown: 40 };
const CHROME_PATHS = [
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome',
  '/usr/bin/chromium',
];

const USAGE = `usage: check.mjs [options] <url>...

  --width 390,1440     one run per width, this is the default. Under ${PHONE_BELOW_PX} px a phone
                       (mobile, touch, 844 px high), else 900 px high
  --height <px>        overrides both heights
  --text 200           the browser's default font size, in percent
  --media k=v,k=v      media features, such as prefers-reduced-motion=reduce
  --no-js              scripts off
  --scale <n>          a real device scale factor
  --chrome-arg=<flag>  a Chrome launch flag, such as a user agent (repeatable)
  --block <pattern>    a URL that is never loaded, * matches any text (repeatable)
  --allow-writes       without it every request except GET, HEAD and OPTIONS is stopped
  --wait <ms|selector> after load and fonts, default 300
  --eval <js>          print the value of an expression
  --run <file.mjs>     run steps: default export async (page), optional before(page)
  --shot <folder>      a PNG per page and width, of the viewport
  --full               the whole page in the PNG
  --el <selector>      one element in the PNG
  --allow-errors       report failures and exit 0 anyway
  --help               this text

Output: one JSON line per page and width.
Exit: 0 clean, 1 when a page failed, 2 wrong usage, no Chrome or a crashed --run file.`;

const OPTIONS = {
  width: { type: 'string', default: '390,1440' },
  height: { type: 'string' },
  text: { type: 'string' },
  media: { type: 'string' },
  'no-js': { type: 'boolean' },
  scale: { type: 'string' },
  'chrome-arg': { type: 'string', multiple: true },
  block: { type: 'string', multiple: true },
  'allow-writes': { type: 'boolean' },
  wait: { type: 'string', default: '300' },
  eval: { type: 'string' },
  run: { type: 'string' },
  shot: { type: 'string' },
  full: { type: 'boolean' },
  el: { type: 'string' },
  'allow-errors': { type: 'boolean' },
  help: { type: 'boolean' },
};

const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

// --- Command line -------------------------------------------------------------

function quit(message) {
  console.error(`page-check: ${message}`);
  process.exit(2);
}

function positiveNumber(name, text) {
  const number = Number(text);
  if (!(number > 0)) quit(`${name} takes a number above 0, not "${text}"`);
  return number;
}

function mediaFeature(pair) {
  const [name, value] = pair.split('=');
  if (!name || !value) quit(`--media takes name=value pairs, not "${pair}"`);
  return { name, value };
}

function checkUrl(url) {
  if (!/^(https?|file|data):/.test(url) || !URL.canParse(url)) {
    quit(`not a URL that starts with http://, https://, file:// or data: ${url}`);
  }
}

function parseCommandLine() {
  try {
    return parseArgs({ allowPositionals: true, options: OPTIONS });
  } catch (error) {
    return quit(`${error.message}\n\n${USAGE}`);
  }
}

function readSettings() {
  const { values, positionals: urls } = parseCommandLine();
  if (values.help) {
    console.log(USAGE);
    process.exit(0);
  }
  if (urls.length === 0) quit(`no URL given\n\n${USAGE}`);
  urls.forEach(checkUrl);
  return {
    urls,
    widths: values.width.split(',').map((width) => positiveNumber('--width', width)),
    height: values.height && positiveNumber('--height', values.height),
    text: values.text && positiveNumber('--text', values.text),
    media: values.media?.split(',').map(mediaFeature),
    noJs: values['no-js'],
    scale: values.scale && positiveNumber('--scale', values.scale),
    chromeFlags: values['chrome-arg'] ?? [],
    block: values.block ?? [],
    allowWrites: values['allow-writes'],
    wait: values.wait,
    eval: values.eval,
    run: values.run,
    shot: values.shot,
    full: values.full,
    el: values.el,
    allowErrors: values['allow-errors'],
  };
}

async function loadSteps(file) {
  if (!file) return {};
  try {
    return await import(pathToFileURL(resolve(file)));
  } catch (error) {
    return quit(`cannot load --run ${file}: ${error.message}`);
  }
}

// --- Chrome over a pipe -------------------------------------------------------

function findChrome() {
  const path = process.env.CHROME_PATH ?? CHROME_PATHS.find(existsSync);
  if (!path || !existsSync(path)) quit('no Chrome found, set CHROME_PATH');
  return path;
}

// The pipe instead of a port: nothing listens on the network, and Chrome ends with this process.
function startChrome(path, flags) {
  const profile = mkdtempSync(join(tmpdir(), 'page-check-'));
  const child = spawn(path, [
    '--headless=new',
    '--remote-debugging-pipe',
    `--user-data-dir=${profile}`,
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-extensions',
    '--hide-scrollbars',
    '--mute-audio',
    ...flags,
    'about:blank',
  ], { stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe'] });
  const pending = new Map();
  const listeners = new Map();
  let lastId = 0;
  let ended = false;
  let buffered = '';

  const gone = new Promise((done) => {
    const end = () => {
      ended = true;
      for (const waiting of pending.values()) waiting.reject(new Error('Chrome ended'));
      pending.clear();
      done();
    };
    child.on('exit', end);
    child.on('error', end);
  });

  function send(method, params = {}, sessionId = undefined) {
    if (ended) return Promise.reject(new Error('Chrome ended'));
    lastId += 1;
    const id = lastId;
    return new Promise((done, reject) => {
      pending.set(id, { method, done, reject });
      child.stdio[3].write(`${JSON.stringify({ id, method, params, sessionId })}\0`);
    });
  }

  // Events of the browser itself have the session ''.
  function on(sessionId, method, listener) {
    const key = `${sessionId} ${method}`;
    listeners.set(key, [...(listeners.get(key) ?? []), listener]);
  }

  function receive(message) {
    if (!message.id) {
      const key = `${message.sessionId ?? ''} ${message.method}`;
      for (const listener of listeners.get(key) ?? []) listener(message.params);
      return;
    }
    const waiting = pending.get(message.id);
    pending.delete(message.id);
    if (message.error) waiting?.reject(new Error(`${waiting.method}: ${message.error.message}`));
    else waiting?.done(message.result);
  }

  child.stdio?.[3]?.on('error', () => {});
  child.stdio?.[4]?.setEncoding('utf8').on('data', (chunk) => {
    const messages = (buffered + chunk).split('\0');
    buffered = messages.pop();
    for (const message of messages) receive(JSON.parse(message));
  });

  async function close() {
    child.kill();
    const force = setTimeout(() => child.kill('SIGKILL'), 3000);
    await gone;
    clearTimeout(force);
    rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
  }

  return { send, on, close };
}

// --- Requests -----------------------------------------------------------------

// The parts between the stars must appear in the URL in this order.
function matchesPattern(url, pattern) {
  let from = 0;
  return pattern.split('*').every((part) => {
    const at = url.indexOf(part, from);
    from = at + part.length;
    return at >= 0;
  });
}

function matchesRoute(match, url) {
  return typeof match === 'string' ? url.includes(match) : match.test(url);
}

// A routed answer also has to pass the browser's cross-origin checks. So it names back what the
// request asked for ("*" would not cover an Authorization header or a request with cookies), and a
// preflight gets an empty 204 whatever status the route gives.
function fulfillment(requestId, request, { status = 200, type = 'application/json', body = '' }) {
  const asked = Object.fromEntries(
    Object.entries(request.headers).map(([name, value]) => [name.toLowerCase(), value]),
  );
  const preflight = request.method === 'OPTIONS' && 'access-control-request-method' in asked;
  const headers = {
    'content-type': type,
    'access-control-allow-origin': asked.origin ?? '*',
    'access-control-allow-credentials': 'true',
    'access-control-allow-headers': asked['access-control-request-headers'] ?? '*',
    'access-control-allow-methods': asked['access-control-request-method'] ?? '*',
  };
  const text = typeof body === 'string' ? body : JSON.stringify(body);
  return {
    requestId,
    responseCode: preflight ? 204 : status,
    responseHeaders: Object.entries(headers).map(([name, value]) => ({ name, value })),
    body: preflight ? '' : Buffer.from(text).toString('base64'),
  };
}

// Interception is on the whole browser, so it also covers popups, workers, service workers and
// frames from other sites, and a request sent while a page closes. `visit` is the page being checked.
async function handleRequest(chrome, settings, visit, { requestId, request }) {
  const route = visit?.routes.find((one) => matchesRoute(one.match, request.url));
  const stop = () => chrome.send('Fetch.failRequest', { requestId, errorReason: 'BlockedByClient' });
  try {
    if (settings.block.some((pattern) => matchesPattern(request.url, pattern))) {
      await stop();
    } else if (route) {
      await chrome.send('Fetch.fulfillRequest', fulfillment(requestId, request, route.answer))
        .catch((error) => visit.out.errors.push(`page-check: route: ${error.message}`));
    } else if (!settings.allowWrites && !SAFE_METHODS.includes(request.method)) {
      visit?.out.stopped.push(`${request.method} ${request.url}`);
      await stop();
    } else {
      await chrome.send('Fetch.continueRequest', { requestId });
    }
  } catch {
    // The page that sent it is gone.
  }
}

// --- The page object, also handed to --run ------------------------------------

function elementBox(selector) {
  const element = document.querySelector(selector);
  if (!element) return null;
  const box = element.getBoundingClientRect();
  return { x: box.x + scrollX, y: box.y + scrollY, width: box.width, height: box.height, scale: 1 };
}

function elementCenter(selector) {
  const element = document.querySelector(selector);
  if (!element) return null;
  element.scrollIntoView({ block: 'center', behavior: 'instant' });
  const box = element.getBoundingClientRect();
  return { x: box.x + box.width / 2, y: box.y + box.height / 2 };
}

function createPage(chrome, sessionId, name, settings, routes) {
  const send = (method, params) => chrome.send(method, params, sessionId);

  async function evaluate(script, ...args) {
    const expression = typeof script === 'function' ? `(${script})(...${JSON.stringify(args)})` : script;
    const reply = await send('Runtime.evaluate', {
      expression,
      awaitPromise: true,
      returnByValue: true,
      userGesture: true,
    });
    const thrown = reply.exceptionDetails;
    if (thrown) throw new Error(thrown.exception?.description ?? thrown.text);
    return reply.result.value;
  }

  async function wait(what) {
    if (/^\d+$/.test(String(what))) return sleep(Number(what));
    const end = Date.now() + SELECTOR_WAIT_MS;
    while (Date.now() < end) {
      if (await evaluate((selector) => !!document.querySelector(selector), what)) return undefined;
      await sleep(50);
    }
    throw new Error(`no element matches ${what}`);
  }

  async function find(script, selector) {
    const found = await evaluate(script, selector);
    if (!found) throw new Error(`no element matches ${selector}`);
    return found;
  }

  async function click(selector) {
    const point = await find(elementCenter, selector);
    for (const type of ['mousePressed', 'mouseReleased']) {
      await send('Input.dispatchMouseEvent', { type, ...point, button: 'left', clickCount: 1 });
    }
  }

  async function press(key) {
    const text = key === 'Enter' ? '\r' : undefined;
    const event = { key, code: key, windowsVirtualKeyCode: KEY_CODES[key], text };
    await send('Input.dispatchKeyEvent', { type: text ? 'keyDown' : 'rawKeyDown', ...event });
    await send('Input.dispatchKeyEvent', { type: 'keyUp', ...event });
  }

  const scroll = (top) => evaluate((y) => window.scrollTo({ top: y, behavior: 'instant' }), top);

  // undefined clips to nothing, which captures the viewport.
  async function clipFor(full, el) {
    if (el) return find(elementBox, el);
    if (!full) return undefined;
    const { cssContentSize, cssLayoutViewport } = await send('Page.getLayoutMetrics');
    return { x: 0, y: 0, width: cssLayoutViewport.clientWidth, height: cssContentSize.height, scale: 1 };
  }

  async function shot(label = '', { full = settings.full, el = settings.el } = {}) {
    const clip = await clipFor(full, el);
    const options = { format: 'png', ...(clip ? { clip, captureBeyondViewport: true } : {}) };
    const { data } = await send('Page.captureScreenshot', options);
    const folder = settings.shot ?? '.';
    const file = join(folder, `${name}${label && `-${label}`}.png`);
    mkdirSync(folder, { recursive: true });
    writeFileSync(file, Buffer.from(data, 'base64'));
    return file;
  }

  return {
    send,
    on: (method, listener) => chrome.on(sessionId, method, listener),
    route: (match, answer) => routes.unshift({ match, answer }),
    eval: evaluate,
    wait,
    click,
    type: (text) => send('Input.insertText', { text }),
    press,
    scroll,
    shot,
  };
}

// --- One page at one width ----------------------------------------------------

function watchNetwork(page, out, noJs) {
  const urls = new Map();
  let documentId;
  page.on('Network.requestWillBeSent', ({ requestId, request, type, redirectResponse }) => {
    urls.set(requestId, request.url);
    if (type === 'Document' && !redirectResponse) documentId ??= requestId;
  });
  page.on('Network.responseReceived', ({ requestId, response }) => {
    if (requestId === documentId) out.status = response.status;
    else if (response.status >= 400) out.failed.push(`${response.status} ${response.url}`);
  });
  page.on('Network.loadingFailed', ({ requestId, canceled, errorText, blockedReason }) => {
    // What page-check stopped or blocked itself is no failure.
    if (canceled || errorText.startsWith('net::ERR_BLOCKED_BY_CLIENT')) return;
    // With scripts off, Chrome refuses to preload one and calls it a policy block.
    if (noJs && blockedReason === 'csp') return;
    out.failed.push(`${errorText} ${urls.get(requestId)}`);
  });
}

function watchErrors(page, out) {
  page.on('Runtime.exceptionThrown', ({ exceptionDetails }) => {
    const text = exceptionDetails.exception?.description ?? exceptionDetails.text;
    out.errors.push(text.split('\n')[0]);
  });
  page.on('Runtime.consoleAPICalled', ({ type, args }) => {
    if (type === 'error') out.errors.push(args.map((arg) => arg.value ?? arg.description).join(' '));
  });
  page.on('Log.entryAdded', ({ entry }) => {
    // Failed requests are in `failed` already.
    if (entry.level === 'error' && entry.source !== 'network') out.errors.push(entry.text);
  });
}

async function emulate(page, width, settings) {
  const phone = width < PHONE_BELOW_PX;
  await page.send('Emulation.setDeviceMetricsOverride', {
    width,
    height: settings.height ?? (phone ? 844 : 900),
    // 0 leaves the factor of --force-device-scale-factor in place.
    deviceScaleFactor: settings.scale ? 0 : 1,
    mobile: phone,
  });
  if (phone) await page.send('Emulation.setTouchEmulationEnabled', { enabled: true });
  if (settings.text) {
    const factor = settings.text / 100;
    await page.send('Page.setFontSizes', { fontSizes: { standard: 16 * factor, fixed: 13 * factor } });
  }
  if (settings.media) await page.send('Emulation.setEmulatedMedia', { features: settings.media });
  if (settings.noJs) await page.send('Emulation.setScriptExecutionDisabled', { value: true });
}

async function navigate(page, url) {
  const loaded = new Promise((done) => page.on('Page.loadEventFired', done));
  const { errorText } = await page.send('Page.navigate', { url });
  if (errorText) throw new Error(errorText);
  await loaded;
}

// Runs in the page. The element named is the last one in the document that sticks out.
function measureOverflow() {
  const width = document.documentElement.clientWidth;
  // The viewport takes its overflow from <html>, or from <body> when <html> sets none. A page that
  // hides it cannot scroll sideways, though scrollWidth still counts what sticks out.
  const rootOverflow = getComputedStyle(document.documentElement).overflowX;
  const viewportOverflow = rootOverflow === 'visible' && document.body
    ? getComputedStyle(document.body).overflowX
    : rootOverflow;
  const cannotScroll = viewportOverflow === 'hidden' || viewportOverflow === 'clip';
  const px = cannotScroll ? 0 : document.documentElement.scrollWidth - width;
  const clipped = (element) => {
    for (let box = element.parentElement; box && box !== document.documentElement; box = box.parentElement) {
      if (box !== document.body && getComputedStyle(box).overflowX !== 'visible') return true;
    }
    return false;
  };
  const sticksOut = (element) => element.getBoundingClientRect().right + scrollX > width + 0.5 && !clipped(element);
  const describe = (element) => {
    const id = element.id && `#${element.id}`;
    const names = typeof element.className === 'string' ? element.className.trim().split(/\s+/) : [];
    return element.tagName.toLowerCase() + id + names.filter(Boolean).map((name) => `.${name}`).join('');
  };
  const widest = px > 0 ? [...(document.body?.querySelectorAll('*') ?? [])].filter(sticksOut).at(-1) : null;
  return { title: document.title, overflow: { px, by: widest ? describe(widest) : null } };
}

// Runs in the page: the layout shifts so far that no input caused.
function layoutShift() {
  return new Promise((done) => {
    let sum = 0;
    const observer = new PerformanceObserver((list) => {
      for (const entry of list.getEntries()) if (!entry.hadRecentInput) sum += entry.value;
    });
    observer.observe({ type: 'layout-shift', buffered: true });
    setTimeout(() => done(Math.round(sum * 1000) / 1000), 60);
  });
}

// A page can redirect by script in the middle of a measurement. Then the page it went to is measured.
async function settled(work) {
  try {
    return await work();
  } catch (error) {
    if (!/navigated or closed|context was destroyed|cannot find .*context/i.test(error.message)) throw error;
    await sleep(300);
    return work();
  }
}

// Runs in the page.
function loadFinished() {
  return new Promise((done) => {
    if (document.readyState === 'complete') done(true);
    else addEventListener('load', () => done(true));
  });
}

async function inspect(page, url, width, settings, steps, out) {
  for (const domain of ['Page', 'Runtime', 'Network', 'Log']) await page.send(`${domain}.enable`);
  await emulate(page, width, settings);
  await steps.before?.(page);
  await navigate(page, url);
  await settled(() => page.eval('document.fonts.ready.then(() => true)'));
  await settled(() => page.wait(settings.wait));
  if (!settings.noJs) await settled(() => page.eval(loadFinished));
  if (settings.eval) out.eval = await settled(() => page.eval(settings.eval));
  if (steps.default) out.run = await steps.default(page);
  Object.assign(out, await settled(() => page.eval(measureOverflow)));
  out.cls = settings.noJs ? null : await settled(() => page.eval(layoutShift));
  if (settings.shot) out.shot = await page.shot();
}

async function withinLimit(work, ms = LIMIT_MS) {
  let timer;
  const limit = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(`not finished after ${ms / 1000} s`)), ms);
  });
  try {
    return await Promise.race([work, limit]);
  } finally {
    clearTimeout(timer);
  }
}

// Leaving runs pagehide while what it sends can still be listed, or sent with --allow-writes.
// Closing the context right after would drop those requests unseen.
async function leave(page) {
  await withinLimit(page.send('Page.navigate', { url: 'about:blank' }), LEAVE_MS).catch(() => {});
  await sleep(LEAVE_SETTLE_MS);
}

async function check(chrome, settings, steps, { url, width, name }, visits) {
  const out = {
    url, width, status: null, title: null, overflow: null, errors: [], failed: [], stopped: [], cls: null,
  };
  const routes = [];
  // A context of its own: no cookie, storage or cache from the page before.
  const { browserContextId } = await chrome.send('Target.createBrowserContext');
  const { targetId } = await chrome.send('Target.createTarget', { url: 'about:blank', browserContextId });
  const { sessionId } = await chrome.send('Target.attachToTarget', { targetId, flatten: true });
  const page = createPage(chrome, sessionId, name, settings, routes);
  visits.current = { out, routes };
  watchNetwork(page, out, settings.noJs);
  watchErrors(page, out);
  // An open dialog stops the page, and a beforeunload one keeps it from leaving.
  page.on('Page.javascriptDialogOpening', () => {
    page.send('Page.handleJavaScriptDialog', { accept: true }).catch(() => {});
  });
  try {
    await withinLimit(inspect(page, url, width, settings, steps, out));
  } catch (error) {
    out.errors.push(`page-check: ${error.message.split('\n')[0]}`);
  }
  await leave(page);
  await chrome.send('Target.disposeBrowserContext', { browserContextId });
  return out;
}

// --- All of them --------------------------------------------------------------

// The names of the PNG files: the path and the width, numbered when two URLs share a path.
function planRuns({ urls, widths }) {
  const taken = new Set();
  return urls.flatMap((url) => {
    const path = new URL(url).pathname.replace(/^\/|\/$/g, '').replace(/[^\w.-]+/g, '-').slice(0, 80);
    let base = path || 'home';
    for (let n = 2; taken.has(base); n += 1) base = `${path || 'home'}-${n}`;
    taken.add(base);
    return widths.map((width) => ({ url, width, name: `${base}-${width}` }));
  });
}

function hasFailed({ status, errors, failed, overflow }) {
  return status === null || status >= 400 || errors.length > 0 || failed.length > 0 || overflow?.px > 0;
}

async function checkAll(chrome, settings, steps) {
  const visits = { current: null };
  chrome.on('', 'Fetch.requestPaused', (paused) => handleRequest(chrome, settings, visits.current, paused));
  await withinLimit(chrome.send('Fetch.enable', { patterns: [{ urlPattern: '*' }] }));
  let failures = 0;
  for (const run of planRuns(settings)) {
    const result = await check(chrome, settings, steps, run, visits);
    if (hasFailed(result)) failures += 1;
    console.log(JSON.stringify(result));
  }
  return failures > 0 && !settings.allowErrors ? 1 : 0;
}

async function main() {
  const settings = readSettings();
  const steps = await loadSteps(settings.run);
  const scaleFlags = settings.scale ? [`--force-device-scale-factor=${settings.scale}`] : [];
  const chrome = startChrome(findChrome(), [...scaleFlags, ...settings.chromeFlags]);
  for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) {
    process.on(signal, async () => {
      await chrome.close();
      process.exit(130);
    });
  }
  // What a --run file throws outside its own await chain, such as in a page.on listener.
  for (const event of ['uncaughtException', 'unhandledRejection']) {
    process.on(event, async (error) => {
      console.error(`page-check: ${error?.stack ?? error}`);
      await chrome.close();
      process.exit(2);
    });
  }
  let code;
  try {
    code = await checkAll(chrome, settings, steps);
  } catch (error) {
    console.error(`page-check: ${error.message}`);
    code = 2;
  }
  await chrome.close();
  // Exit by hand, because steps that ran out of time may still hold a timer.
  process.stdout.write('', () => process.exit(code));
}

await main();
