# -*- coding: utf-8 -*-
"""Разбор сессий: сколько контента входит в контекст по источникам
(код / документы и инструкции / поиск / команды и GitHub) и сплит usage."""
import json, os, glob, sys, collections, datetime

ROOT = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions/wd_deepdive_5074e98a2589"
SINCE = datetime.datetime(2026, 11, 22).timestamp()

CODE_EXT = (".gd", ".tscn", ".tres", ".cs", ".gdshader", ".py", ".ps1", ".json")
CODE_DIRS = ("scripts/", "scenes/", "models/", "tools/", "tests/", "addons/")


def classify_role(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if '"turn.prompt"' not in line:
                continue
            try:
                rec = json.loads(line)
            except Exception:
                continue
            if rec.get("type") != "turn.prompt":
                continue
            txt = " ".join(p.get("text", "") for p in rec.get("input", []) if isinstance(p, dict))
            for key, role in (("живой мир", "поток Б"), ("корабль", "поток А"),
                              ("Тестер", "тестер"), ("Проект-менеджер", "ПМ")):
                if key in txt:
                    return role
            return "прочие"
    return "прочие"


def cat_of(tool, args):
    a = json.dumps(args or {}, ensure_ascii=False)
    if tool == "Read":
        path = (args or {}).get("path", "")
        p = path.replace("\\", "/").lower()
        if p.endswith(".md") or "changelog" in p:
            return "документы/инструкции"
        if p.endswith(CODE_EXT) or any(d in p for d in CODE_DIRS):
            return "код"
        return "прочее"
    if tool in ("Grep", "Glob"):
        return "поиск"
    if tool == "Bash":
        return "команды/git/GitHub"
    if tool.startswith("mcp__"):
        return "GitHub MCP"
    return "прочее"


def analyze(path):
    cats = collections.Counter()          # байты контента по категориям
    calls = collections.Counter()
    usage = collections.Counter()
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            try:
                rec = json.loads(line)
            except Exception:
                continue
            t = rec.get("type")
            if t == "context.append_loop_event":
                ev = rec.get("event", {})
                et = ev.get("type")
                if et == "tool.call":
                    name = ev.get("name", "?")
                    cat = cat_of(name, ev.get("args"))
                    calls[cat] += 1
                elif et == "tool.result":
                    res = ev.get("result", {})
                    out = res.get("output") or ""
                    # категория по родительскому вызову не видна — привяжем через toolCallId ниже
                    cats["__results__"] += len(out)
            elif t == "llm.request" or rec.get("usage"):
                u = rec.get("usage")
                if isinstance(u, dict):
                    for k in ("inputOther", "output", "inputCacheRead", "inputCacheCreation"):
                        usage[k] += u.get(k, 0)
    return cats, calls, usage


def analyze2(path):
    """с привязкой result→call по toolCallId."""
    call_cat = {}
    cats = collections.Counter()
    calls = collections.Counter()
    usage = collections.Counter()
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            try:
                rec = json.loads(line)
            except Exception:
                continue
            t = rec.get("type")
            if t == "context.append_loop_event":
                ev = rec.get("event", {})
                et = ev.get("type")
                if et == "tool.call":
                    cid = ev.get("toolCallId")
                    name = ev.get("name", "?")
                    cat = cat_of(name, ev.get("args"))
                    call_cat[cid] = cat
                    calls[cat] += 1
                elif et == "tool.result":
                    res = ev.get("result", {})
                    out = res.get("output") or ""
                    cat = call_cat.get(ev.get("toolCallId"), "прочее")
                    cats[cat] += len(out)
            else:
                u = rec.get("usage")
                if isinstance(u, dict):
                    for k in ("inputOther", "output", "inputCacheRead", "inputCacheCreation"):
                        usage[k] += u.get(k, 0)
    return cats, calls, usage


files = [f for f in glob.glob(os.path.join(ROOT, "*", "agents", "main", "wire.jsonl"))
         if os.path.getmtime(f) >= SINCE]
rows = []
for f in sorted(files, key=os.path.getmtime):
    role = classify_role(f)
    if role not in ("поток А", "поток Б"):
        continue
    cats, calls, usage = analyze2(f)
    total_chars = sum(cats.values())
    total_tok = sum(usage.values())
    rows.append((os.path.basename(os.path.dirname(os.path.dirname(f))), role, cats, calls, usage, total_chars, total_tok))

CATS = ["код", "документы/инструкции", "поиск", "команды/git/GitHub", "GitHub MCP", "прочее"]
for cid, role, cats, calls, usage, tc, tt in rows:
    print(f"\n=== {role} {cid}  (контент {tc/1e6:.1f}М симв., токены {tt/1e6:.2f}M)")
    for c in CATS:
        if cats[c] or calls[c]:
            print(f"  {c:24s} {cats[c]/1e6:6.2f}М симв. ({100*cats[c]/max(tc,1):4.1f}%)  вызовов: {calls[c]}")
    inp = usage["inputOther"] + usage["inputCacheRead"] + usage["inputCacheCreation"]
    print(f"  usage: вход новый {usage['inputOther']/1e6:.2f}M, cache-read {usage['inputCacheRead']/1e6:.2f}M, "
          f"cache-create {usage['inputCacheCreation']/1e6:.2f}M, выход {usage['output']/1e6:.2f}M")
    if inp:
        print(f"  доля повторного чтения истории (cache-read/вход): {100*usage['inputCacheRead']/inp:.0f}%")
