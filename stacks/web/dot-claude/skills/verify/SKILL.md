---
name: verify
description: Use after a change to a page, style or script, before saying it works. Starts this site, opens its pages in headless Chrome with page-check and looks at the result.
user-invocable: true
---

# Verify the site

[kit: run every command below once and keep only what worked. A command that cannot run yet is marked "untested" beside it]

## Start

Run in the background, from the repo root:

```bash
[kit: the command that serves the site on a port no other project on this machine uses. react-next and astro: the dev script, or build and preview where the dev server differs from what ships. static: npx http-server . -p PORT -c-1, which answers Range requests as python -m http.server does not, so video can seek]
```

- Up when: [kit: the line the server prints, or the URL that answers 200]
- Stop: the background task or process you started, never by name, because other sessions run servers too.

## Check

```bash
node ~/.claude/skills/page-check/check.mjs --shot <scratch folder> [kit: http://127.0.0.1:PORT/ and one URL for each other type of page]
```

It runs each URL at 390 and 1440 px and prints one JSON line per page and width. Exit 0 is clean. Open the URLs of the pages the change touches, then read the PNGs: the JSON cannot say that a page looks wrong.

- In the PNGs, look at: [kit: the parts of this site that break first, such as the header at 390 px]
- [kit: failures a local run always shows, such as a host's analytics script that answers 404, and how to leave them out with --block, or delete this line]

## States

A plain load does not show these. Run what the change touches:

| The change touches | Add |
|---|---|
| motion or animation | `--media prefers-reduced-motion=reduce` |
| type, spacing or a fixed height | `--text 200` |
| anything JavaScript draws or reveals | `--no-js` |
| [kit: this site's own states, one row each: a menu, a form, a filter, an empty or error state, with the flags or the --run steps that reach it, or delete this row] | |

## Traps

- Leave `--allow-writes` off: a form or an API call is then stopped and listed under `stopped`. Answer it with `page.route` when the page needs a reply.
- [kit: one line for each other thing that makes a check wrong on this site, such as a consent banner, lazy images or data that changes between runs, or delete this line]
- [kit: the agent_docs/ file that describes further checks, to read before them, or delete this line]

## Unverified

Headless Chrome is not Safari, Firefox or a phone. Name in your answer what stays unchecked, here: [kit: what this site has that it cannot show, such as video playback, touch scrolling or the host's headers and redirects]
