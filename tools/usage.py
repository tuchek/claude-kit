#!/usr/bin/env python3
"""Where the tokens go: usage by model, agent type and effort.

Reads the local Claude Code transcripts in ~/.claude/projects: each main
session (<project>/<session>.jsonl) and its subagents
(<project>/<session>/subagents/agent-*.jsonl with a .meta.json beside it).
Usage is counted once per API message id. A request's usage.iterations lists
one entry per model call: type "message" for the executor and type
"advisor_message" (with its own model) for an advisor call. The top-level usage
sums the executor entries only, so advisor calls are priced from their own
entries and reported as a third scope, adv, when the window holds any.

A main-session request's time runs from the timestamp of the user or assistant
line before it to the last line with its message id. One of 25 minutes or more
is left out.

    python3 tools/usage.py [since]        # since: YYYY-MM-DD, default 30 days ago

Dollar figures are API list prices. They are a common weight for comparing
models and agents, not a bill: a subscription is not charged this way.
Run it before and after a workflow change (effort, model, context habits) to
see what the change did.
"""
import glob
import json
import os
import statistics
import sys
from collections import defaultdict
from datetime import datetime, timedelta, timezone

ROOT = os.path.expanduser("~/.claude/projects")
HOME_PREFIX = "-" + os.path.expanduser("~").strip("/").replace("/", "-") + "-"

if len(sys.argv) > 1:
    SINCE = datetime.fromisoformat(sys.argv[1]).replace(tzinfo=timezone.utc)
else:
    SINCE = (datetime.now(timezone.utc) - timedelta(days=30)).replace(hour=0, minute=0, second=0, microsecond=0)

# $ per million tokens: input, output, cache read, 5-minute cache write, 1-hour cache write.
# List prices as of 2026-12. Add a row when a model changes; a model without one counts as $0
# and is named under the totals.
PRICES = {
    "claude-fable-5-2": (8, 40, 0.20, 10, 16),
    "claude-fable-5-1": (10, 50, 0.25, 12.5, 20),
    "claude-opus-5-6": (4, 20, 0.20, 5, 8),
    "claude-opus-5-5": (4, 20, 0.20, 5, 8),
    "claude-opus-5": (5, 25, 0.50, 6.25, 10),
    "claude-opus-4-8": (5, 25, 0.50, 6.25, 10),
    "claude-sonnet-5-6": (2, 10, 0.10, 2.5, 4),
    "claude-sonnet-5-5": (2, 10, 0.10, 2.5, 4),
    "claude-sonnet-5": (2, 10, 0.20, 2.5, 4),
    "claude-haiku-5-5": (0.10, 0.50, 0.01, 0.125, 0.20),
}


def cost(model, u):
    p = PRICES.get(model)
    if not p:
        return 0.0
    cc = u.get("cache_creation") or {}
    w1h = cc.get("ephemeral_1h_input_tokens", 0) or 0
    w5m = cc.get("ephemeral_5m_input_tokens", 0) or 0
    if w1h + w5m == 0:
        w5m = u.get("cache_creation_input_tokens", 0) or 0
    return (
        (u.get("input_tokens", 0) or 0) * p[0]
        + (u.get("output_tokens", 0) or 0) * p[1]
        + (u.get("cache_read_input_tokens", 0) or 0) * p[2]
        + w5m * p[3]
        + w1h * p[4]
    ) / 1e6


def tok(u):
    """fresh input, cache write, cache read, output, thinking"""
    return (
        u.get("input_tokens", 0) or 0,
        u.get("cache_creation_input_tokens", 0) or 0,
        u.get("cache_read_input_tokens", 0) or 0,
        u.get("output_tokens", 0) or 0,
        ((u.get("output_tokens_details") or {}).get("thinking_tokens", 0)) or 0,
    )


def executor_entries(u):
    """The executor's model calls in a usage: the usage itself when it has no iterations (older transcripts)."""
    its = u.get("iterations")
    if not its:
        return [u]
    return [e for e in its if e.get("type") != "advisor_message"] or [u]


def advisor_entries(u):
    return [e for e in (u.get("iterations") or []) if e.get("type") == "advisor_message"]


def prompt_size(u):
    """The largest prompt (fresh input + cache write + cache read) among the executor's calls in a request."""
    return max(sum(tok(e)[:3]) for e in executor_entries(u))


def parse_ts(s):
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except (AttributeError, ValueError):
        return None


def read_requests(path, subagent=False):
    """One record per API message id, in file order, with the permission mode it ran in.

    "start" is the timestamp of the user or assistant line before the id's first line (None
    when there is none), "end" that of its last line.
    A subagent's own transcript is all sidechain lines; in a main session they are skipped.
    """
    seen, order, mode = {}, [], "default"
    prev = None  # the timestamp of the last user or assistant line
    try:
        fh = open(path, "r", encoding="utf-8", errors="replace")
    except OSError:
        return []
    with fh:
        for line in fh:
            if '"type":"permission-mode"' in line:
                try:
                    mode = json.loads(line).get("permissionMode") or mode
                except ValueError:
                    pass
                continue
            if '"type":"assistant"' not in line and '"type":"user"' not in line:
                continue
            try:
                d = json.loads(line)
            except ValueError:
                continue
            ts = parse_ts(d.get("timestamp"))
            if d.get("type") not in ("assistant", "user") or not ts or (d.get("isSidechain") and not subagent):
                continue
            before, prev = prev, ts
            m = d.get("message") or {}
            if d["type"] != "assistant":
                continue
            u, mid, model = m.get("usage"), m.get("id"), m.get("model")
            if not u or not mid or not model or model == "<synthetic>" or ts < SINCE:
                continue
            cm = '"name":"REPL"' in line  # Code Mode's tool_use; a message id spans lines, so flag the record
            rec = seen.get(mid)
            if rec is None:
                seen[mid] = {"model": model, "usage": u, "ts": ts, "start": before, "end": ts, "effort": d.get("effort"), "mode": mode, "cm": cm}
                order.append(mid)
            else:
                rec["end"] = ts
                rec["cm"] = rec["cm"] or cm
                if (u.get("output_tokens", 0) or 0) >= (rec["usage"].get("output_tokens", 0) or 0):
                    rec["usage"] = u
    return [seen[i] for i in order]


def k(n):
    return f"{n / 1000:,.0f}k"


def mil(n):
    return f"{n / 1e6:,.1f}M"


def short(model):
    return (model or "?").replace("claude-", "")


by_model = defaultdict(lambda: defaultdict(float))
adv_groups = defaultdict(lambda: {"n": 0, "$": 0.0, "in": []})  # (agent type or main, executor model) -> advisor calls
exec_spend = defaultdict(float)  # same key -> what the executor itself cost
weekly = defaultdict(lambda: defaultdict(lambda: [0, 0.0]))
by_effort = defaultdict(list)
by_time = defaultdict(lambda: [0, 0.0])  # (model, effort, plan or not) -> main-session requests, seconds
by_mode = defaultdict(lambda: [0, 0.0])
ctx_sizes = defaultdict(list)
cold = defaultdict(lambda: [0, 0, 0.0])
agents = defaultdict(list)
splits = []
approvals = []
main_sessions = 0
FRESH = 65_000  # what a new context holds before any work: system prompt, CLAUDE.md, a plan
TOO_LONG = 1500  # seconds: a longer "request" is a wait or a sleeping machine, not the model


def add(scope, rec, c):
    it, cw, cr, ot, th = tok(rec["usage"])
    b = by_model[(scope, rec["model"])]
    for key, val in (("n", 1), ("in", it), ("cw", cw), ("cr", cr), ("out", ot), ("th", th), ("$", c)):
        b[key] += val


def advisor_calls(r, who):
    """Price and record the advisor calls inside one request; returns their dollars."""
    total = 0.0
    for e in advisor_entries(r["usage"]):
        c = cost(e.get("model"), e)
        add("adv", {"model": e.get("model"), "usage": e}, c)
        g = adv_groups[(who, r["model"])]
        g["n"] += 1
        g["$"] += c
        g["in"].append(sum(tok(e)[:3]))
        total += c
    return total


for proj in sorted(os.listdir(ROOT)):
    pdir = os.path.join(ROOT, proj)
    if not os.path.isdir(pdir):
        continue
    name = proj.replace(HOME_PREFIX, "")
    for f in glob.glob(os.path.join(pdir, "*.jsonl")):
        if os.path.getmtime(f) < SINCE.timestamp():
            continue
        split = defaultdict(float)
        recs = read_requests(f)
        main_sessions += bool(recs)
        prev = None
        for r in recs:
            c = cost(r["model"], r["usage"])
            add("main", r, c)
            split["advisor"] += advisor_calls(r, "main")
            exec_spend[("main", r["model"])] += c
            iso = r["ts"].isocalendar()
            w = weekly[f"{iso[0]}-W{iso[1]:02d}"][r["model"]]
            w[0] += 1
            w[1] += c
            it, cw, cr, ot, th = tok(r["usage"])
            by_effort[(r["model"], r["effort"])].append(ot)
            planning = "plan" if r["mode"] == "plan" else "not plan"
            secs = (r["end"] - r["start"]).total_seconds() if r["start"] else TOO_LONG
            if secs < TOO_LONG:
                t = by_time[(r["model"], r["effort"], planning)]
                t[0] += 1
                t[1] += secs
            m = by_mode[(planning, r["model"])]
            m[0] += 1
            m[1] += c
            ctx_sizes[r["model"]].append(prompt_size(r["usage"]))
            split["main"] += c
            if cw >= 30000 and cr < cw:  # most of the prompt was written, not read
                if prev is None:
                    cause = "session start or resume"
                elif prev["model"] != r["model"]:
                    cause = "model switch"
                elif (r["ts"] - prev["ts"]).total_seconds() > 3600:
                    cause = "idle over 1h"
                else:
                    cause = "other (compaction, a large read early on)"
                p = PRICES.get(r["model"])
                cold[cause][0] += 1
                cold[cause][1] += cw
                cold[cause][2] += cw * (p[4] if p else 0) / 1e6
            prev = r
        # each plan -> not-plan transition is an approved plan: what did carrying the
        # planning context cost until the next planning phase or the end of the session?
        i = 0
        while i < len(recs) - 1:
            if recs[i]["mode"] == "plan" and recs[i + 1]["mode"] != "plan":
                j = i + 1
                p0 = prompt_size(recs[j]["usage"])
                n, paid = 0, 0.0
                while j < len(recs) and recs[j]["mode"] != "plan":
                    carried = max(0, min(p0, prompt_size(recs[j]["usage"])) - FRESH)
                    p = PRICES.get(recs[j]["model"])
                    paid += carried * (p[2] if p else 0) / 1e6
                    n += 1
                    j += 1
                approvals.append({"p0": p0, "n": n, "$": paid})
                i = j
            else:
                i += 1
        sid = os.path.basename(f)[:-6]
        for af in glob.glob(os.path.join(pdir, sid, "subagents", "agent-*.jsonl")):
            try:
                with open(af[:-6] + ".meta.json") as mf:
                    meta = json.load(mf)
            except (OSError, ValueError):
                meta = {}
            arecs = read_requests(af, subagent=True)
            if not arecs:
                continue
            at = meta.get("agentType") or "?"
            run = defaultdict(float)
            peak = 0
            cm = any(r["cm"] for r in arecs)
            for r in arecs:
                c = cost(r["model"], r["usage"])
                add("sub", r, c)
                run["adv"] += advisor_calls(r, at)
                exec_spend[(at, r["model"])] += c
                it, cw, cr, ot, th = tok(r["usage"])
                run["$"] += c
                run["out"] += ot
                run["th"] += th
                peak = max(peak, prompt_size(r["usage"]))
            agents[at].append(
                {
                    "proj": name,
                    "date": arecs[0]["ts"].strftime("%m-%d %H:%M"),
                    "model": arecs[0]["model"],
                    "effort": arecs[0]["effort"],
                    "n": len(arecs),
                    "min": (arecs[-1]["ts"] - arecs[0]["ts"]).total_seconds() / 60,
                    "peak": peak,
                    "cm": cm,
                    "desc": (meta.get("description") or "")[:44],
                    **run,
                }
            )
            split[at] += run["$"]
            split["advisor"] += run["adv"]
        if split:
            splits.append(split)

grand = sum(b["$"] for b in by_model.values()) or 1.0
print(f"=== Totals since {SINCE:%Y-%m-%d} ({main_sessions} main sessions), API list prices ===")
print(f"{'scope':5} {'model':12} {'reqs':>6} {'input':>7} {'cache wr':>9} {'cache rd':>9} {'output':>8} {'think':>6} {'$':>7} {'share':>6}")
for (scope, model), b in sorted(by_model.items(), key=lambda x: -x[1]["$"]):
    th = 100 * b["th"] / b["out"] if b["out"] else 0
    print(
        f"{scope:5} {short(model):12} {int(b['n']):>6} {mil(b['in']):>7} {mil(b['cw']):>9} {mil(b['cr']):>9} {mil(b['out']):>8} {th:>5.0f}% {b['$']:>7.0f} {100 * b['$'] / grand:>5.1f}%"
    )
for scope in ("main", "sub", "adv") if adv_groups else ("main", "sub"):
    s = sum(b["$"] for (sc, _), b in by_model.items() if sc == scope)
    print(f"  {scope}: ${s:,.0f} ({100 * s / grand:.0f}%)")
unpriced = sorted({short(m) for _, m in by_model if m not in PRICES})
if unpriced:
    print(f"  no price in PRICES, counted as $0: {', '.join(unpriced)}")

print("\n=== Main session per ISO week ===")
for wk in sorted(weekly):
    print(f"{wk}: " + " | ".join(f"{short(m)} {n} req ${c:.0f}" for m, (n, c) in sorted(weekly[wk].items())))

print("\n=== Main session: plan mode or not ===")
tot = sum(v[1] for v in by_mode.values()) or 1.0
for (mode, model), (n, c) in sorted(by_mode.items(), key=lambda x: -x[1][1]):
    print(f"{mode:9} {short(model):12} {n:>6} req ${c:>6.0f} {100 * c / tot:>5.1f}%")

print("\n=== Main session: output tokens per request by effort ===")
for (model, effort), xs in sorted(by_effort.items(), key=lambda x: (x[0][0], -len(x[1]))):
    if len(xs) >= 30:
        print(f"{short(model):12} {str(effort):6} {len(xs):>6} req  mean {statistics.mean(xs):>6.0f}  median {statistics.median(xs):>5.0f}")

print("\n=== Main session: time per request by effort ===")
for (model, effort, planning), (n, secs) in sorted(by_time.items(), key=lambda x: -x[1][1]):
    if n >= 30:
        print(f"{short(model):12} {str(effort):6} {planning:9} {n:>6} req {secs / 3600:>6.1f} h  mean {secs / n:>5.1f} s")

print("\n=== Main session: prompt size per request ===")
for model, xs in sorted(ctx_sizes.items(), key=lambda x: -len(x[1])):
    if len(xs) < 30:
        continue
    xs = sorted(xs)
    print(f"{short(model):12} median {k(xs[len(xs) // 2]):>6}  p90 {k(xs[int(0.9 * len(xs))]):>6}  max {k(xs[-1]):>7}")

print("\n=== Main session: cold cache writes (30k+ tokens written, less read) ===")
for cause, (n, t, c) in sorted(cold.items(), key=lambda x: -x[1][2]):
    print(f"{cause:44} {n:>4} times {mil(t):>7} tokens ${c:>5.0f}")

if approvals:
    print(f"\n=== After plan approval: the planning context carried into execution ({len(approvals)} plans) ===")
    print(
        f"median context at approval {k(statistics.median(a['p0'] for a in approvals))}, "
        f"median requests after it {statistics.median(a['n'] for a in approvals):.0f}"
    )
    print(
        f"re-reading what a fresh {k(FRESH)} context would not hold: ${sum(a['$'] for a in approvals):.0f} total, "
        f"median ${statistics.median(a['$'] for a in approvals):.2f} per plan (what clearing at approval would save)"
    )

print("\n=== Subagents by type, model and effort ===")
print(f"{'type':26} {'model':11} {'effort':6} {'runs':>4} {'med min':>7} {'med req':>7} {'med $':>6} {'total $':>8}")
rows = []
for at, runs in agents.items():
    groups = defaultdict(list)
    for r in runs:
        groups[(r["model"], r["effort"])].append(r)
    for (model, effort), rs in groups.items():
        total = sum(r["$"] for r in rs)
        rows.append(
            (
                total,
                f"{at[:26]:26} {short(model)[:11]:11} {str(effort):6} {len(rs):>4} {statistics.median(r['min'] for r in rs):>7.1f} {statistics.median(r['n'] for r in rs):>7.0f} {statistics.median(r['$'] for r in rs):>6.2f} {total:>8.1f}",
            )
        )
for _, line in sorted(rows, key=lambda x: -x[0])[:24]:
    print(line)

if adv_groups:
    print("\n=== Advisor calls by agent type and executor model ===")
    print(f"{'agent':26} {'executor':11} {'calls':>5} {'med prompt':>10} {'$':>7} {'of exec $':>9}")
    for (who, model), g in sorted(adv_groups.items(), key=lambda x: -x[1]["$"]):
        ex = exec_spend[(who, model)]
        share = f"{100 * g['$'] / ex:>8.0f}%" if ex else f"{'-':>9}"
        print(f"{who[:26]:26} {short(model)[:11]:11} {g['n']:>5} {k(statistics.median(g['in'])):>10} {g['$']:>7.1f} {share}")

print("\n=== Implementer runs ===")
print(f"{'date':11} {'project':28} {'model':10} {'eff':6} {'min':>6} {'req':>4} {'out':>6} {'think':>6} {'peak':>6} {'$':>6} {'adv':>6} {'cm':>2}  description")
impl_runs = [r for at, rs in agents.items() if at.startswith("implementer") for r in rs]
for r in sorted(impl_runs, key=lambda x: x["date"]):
    print(
        f"{r['date']:11} {r['proj'][-28:]:28} {short(r['model'])[:10]:10} {str(r['effort']):6} {r['min']:>6.1f} {r['n']:>4} {k(r['out']):>6} {k(r['th']):>6} {k(r['peak']):>6} {r['$']:>6.2f} {r['adv']:>6.2f} {'cm' if r['cm'] else '':>2}  {r['desc']}"
    )

if any(r["cm"] for r in impl_runs):
    for label, rs in (("with Code Mode", [r for r in impl_runs if r["cm"]]), ("without", [r for r in impl_runs if not r["cm"]])):
        if rs:
            print(
                f"  {label:15} {len(rs):>3} runs  median {statistics.median(r['n'] for r in rs):.0f} req, "
                f"{statistics.median(r['min'] for r in rs):.1f} min, ${statistics.median(r['$'] for r in rs):.2f}"
            )

with_impl = [s for s in splits if any(a.startswith("implementer") for a in s)]
agg = defaultdict(float)
for s in with_impl:
    for a, c in s.items():
        agg[a] += c
tot = sum(agg.values()) or 1.0
print(f"\n=== Sessions that ran an implementer ({len(with_impl)}): where the ${tot:,.0f} went ===")
for a, c in sorted(agg.items(), key=lambda x: -x[1])[:10]:
    print(f"  {a:26} ${c:>7.1f} {100 * c / tot:>5.1f}%")
