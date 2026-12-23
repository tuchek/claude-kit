---
name: page-check
description: Use to look at a web page in a real headless Chrome after a change to a page, style or script, such as screenshots at phone and desktop widths, console errors, failed requests, sideways scroll, layout shift, reduced motion, larger text, scripts off, or clicking through a flow. For any web project, without writing a browser script first.
user-invocable: true
---

# page-check

One script opens pages in the installed Chrome and reports what broke, one JSON line per page and width. It needs Node and Chrome (`CHROME_PATH` overrides the usual places), and no npm package. It does not start the site: start it the way the project's `verify` skill or `CLAUDE.md` says, then check its URL.

```bash
node ~/.claude/skills/page-check/check.mjs --shot <folder> http://127.0.0.1:<port>/ http://127.0.0.1:<port>/about/
```

Give `--shot` a scratch folder, not one in the repo, and read the PNGs: the JSON says what broke, not how the page looks.

## Options

| Option | What it does |
|---|---|
| `--width 390,1440` | one run per width, this is the default. Under 700 px a phone (mobile, touch, 844 px high), else 900 px high. `--height <px>` overrides both |
| `--text 200` | the browser's default font size in percent. Not the same as a root font size, which `em` media queries ignore |
| `--media k=v,k=v` | media features, such as `prefers-reduced-motion=reduce` or `prefers-color-scheme=dark` |
| `--no-js` | the page's scripts off |
| `--scale <n>` | a real device scale factor |
| `--chrome-arg=<flag>` | a Chrome launch flag, such as `--chrome-arg=--user-agent=Name/1` (repeatable) |
| `--block <pattern>` | a URL that is never loaded, `*` matches any text (repeatable) |
| `--allow-writes` | **without it every request except GET, HEAD and OPTIONS is stopped**, also one sent while the page closes |
| `--wait <ms or selector>` | what to wait for after load and fonts, default 300 ms. A selector is waited for up to 10 s |
| `--eval <js>` | print the value of an expression |
| `--run <file.mjs>` | run your own steps on the page (below) |
| `--shot <folder>` | a PNG per page and width: the viewport, the whole page with `--full`, one element with `--el <selector>` |
| `--allow-errors` | report failures and exit 0 anyway |

Dialogs (`alert`, `confirm`, `beforeunload`) are accepted at once, a "Delete?" too, which is harmless while writes are stopped.

Leave `--allow-writes` off unless the check is about a write and the site talks to data that may change. `--help` prints the same list.

## Reading the output

| Key | Holds |
|---|---|
| `url`, `width` | the run |
| `status`, `title` | the HTTP status of the page and its title. `status` is null when nothing answered |
| `overflow` | sideways scroll: `px`, and `by`, the last element in the document that sticks out. 0 when `html` or `body` hides it: what is cut off then shows in the PNG only |
| `errors` | console errors and uncaught exceptions. A line starting with `page-check:` is the tool's own: a page not finished after 30 s, a selector that matches nothing, a step that threw |
| `failed` | requests that got a status of 400 or more, or no answer |
| `stopped` | writes the tool stopped. They are not failures, but a page that logs a stopped write as its own error still shows it in `errors` |
| `cls` | cumulative layout shift, null with `--no-js` |
| `eval`, `run` | what `--eval` or the `--run` default export returned |
| `shot` | the PNG's path |

Exit 0 when every run is clean. 1 when a page answered with a status of 400 or more or did not answer, logged an error, had a failed request or scrolls sideways. 2 on wrong usage, no Chrome, or a `--run` file that throws outside its own `await` chain.

## Steps of your own

`--run` takes a module. Its default export runs after the page has loaded and returns what `run` shows. An optional `before(page)` runs ahead of the navigation, which is where a route or a script for the new document belongs.

```js
// Answers the site's data request, then submits the search form.
export const before = (page) => page.route('/rest/v1/places', { status: 200, body: [{ name: 'Test place' }] });

export default async (page) => {
  await page.click('#search');
  await page.type('test');
  await page.press('Enter');
  await page.wait('.result');
  await page.shot('results');
  return page.eval(() => document.querySelectorAll('.result').length);
};
```

| `page.` | Does |
|---|---|
| `route(match, { status, type, body })` | answers a matching request itself, so it never reaches a server. `match` is a part of the URL or a RegExp. `body` is a string, or a value sent as JSON. It answers the cross-origin preflight too |
| `eval(fn or string, ...args)` | runs in the page and returns the value |
| `click(selector)`, `type(text)`, `press(key)` | real input events. `press` knows Enter, Tab, Escape, ArrowUp and ArrowDown |
| `scroll(y)`, `wait(ms or selector)` | |
| `shot(label)` | a PNG named after the page, the width and the label, in the `--shot` folder (the current folder without one) |
| `send(method, params)`, `on(event, fn)` | the DevTools protocol, for anything else |

## Limits

- `status`, `errors` and `failed` come from the page itself. What goes wrong inside frames from other sites, popups and workers is not seen. Their writes are still stopped, and `--block` and `page.route` still apply to them.
- A WebSocket opens with a GET, so what a page sends over one is not stopped.
- With `--no-js` the page's timers don't run, so an `--eval` or `--run` step that waits on `setTimeout` inside the page never ends. Wait with `--wait` or `page.wait` instead.
- `status` is the one of the URL you gave. When a script redirects right after load, the rest is measured on the page it went to.
- `--full` does not scroll first, so lazy pictures and scroll-driven parts can be empty in the PNG: scroll through in an `--eval`. A PNG taller than 16,384 px repeats the top of the page past that row: use `--el` for what is further down.
- A site with no favicon fails on `404 /favicon.ico`: block it with `--block '*/favicon.ico'`.
- Headless Chrome is not Safari, Firefox or a phone: say what stays unchecked.
- One page at a time, each in a fresh profile with no cookies or storage, 30 s each at most.
