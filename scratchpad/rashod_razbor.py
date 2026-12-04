# -*- coding: utf-8 -*-
"""Разбор всплеска расхода: сравнение дней 22 vs 25-26.11.
Для каждой сессии: роль, день (по usage.record, МСК), токены, шаги LLM,
вызовы инструментов по категориям, байты ответов, число чтений медиа."""
import json, os, glob, collections, datetime

ROOT = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions/wd_deepdive_5074e98a2589"
MSK = datetime.timezone(datetime.timedelta(hours=3))
DAYS = ["2026-11-22", "2026-11-23", "2026-11-24", "2026-11-25", "2026-11-26"]

CODE_EXT = (".gd", ".tscn", ".tres", ".cs", ".gdshader", ".py", ".ps1", ".json")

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
    if tool == "Read":
        p = (args or {}).get("path", "").replace("\\", "/").lower()
        if p.endswith(".md"):
            return "read:md"
        if p.endswith(CODE_EXT):
            return "read:code"
        if "wire.jsonl" in p:
            return "read:wire"
        return "read:прочее"
    if tool in ("Grep", "Glob"):
        return "поиск"
    if tool == "Bash":
        return "bash"
    if tool == "ReadMediaFile":
        return "медиа"
    if tool == "Edit" or tool == "Write":
        return "запись"
    if tool.startswith("mcp__"):
        return "github-mcp"
    return tool.lower()

def analyze(path):
    role = classify_role(path)
    # день сессии = день первого usage.record
    usage = collections.Counter()   # per-day tokens
    calls = collections.Counter()
    res_bytes = collections.Counter()
    steps = 0
    first_day = None
    call_cat = {}
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            try:
                rec = json.loads(line)
            except Exception:
                continue
            t = rec.get("type")
            if t == "usage.record":
                day = datetime.datetime.fromtimestamp(rec["time"]/1000, MSK).strftime("%Y-%m-%d")
                if first_day is None:
                    first_day = day
                u = rec["usage"]
                usage[day] += u.get("inputOther",0)+u.get("output",0)+u.get("inputCacheRead",0)+u.get("inputCacheCreation",0)
            elif t == "llm.request":
                steps += 1
            elif t == "context.append_loop_event":
                ev = rec.get("event", {})
                et = ev.get("type")
                if et == "tool.call":
                    c = cat_of(ev.get("name","?"), ev.get("args"))
                    call_cat[ev.get("toolCallId")] = c
                    calls[c] += 1
                elif et == "tool.result":
                    out = ev.get("result", {}).get("output") or ""
                    res_bytes[call_cat.get(ev.get("toolCallId"), "?")] += len(out)
    return role, first_day, usage, calls, res_bytes, steps

files = glob.glob(os.path.join(ROOT, "*", "agents", "main", "wire.jsonl"))
rows = []
for f in files:
    role, day, usage, calls, res_bytes, steps = analyze(f)
    if day is None or role == "прочие":
        continue
    if day < "2026-11-21":
        continue
    rows.append((day, role, usage, calls, res_bytes, steps))

# агрегат по дням и ролям
agg = collections.defaultdict(lambda: {"tok":0, "sessions":0, "steps":0,
                                       "calls":collections.Counter(), "res":collections.Counter()})
for day, role, usage, calls, res_bytes, steps in rows:
    tok_total = sum(usage.values())
    a = agg[(day, role)]
    a["tok"] += tok_total
    a["sessions"] += 1
    a["steps"] += steps
    a["calls"].update(calls)
    a["res"].update(res_bytes)

print(f"{'день':10s} {'роль':8s} {'токены':>8s} {'сессий':>6s} {'шагов':>6s} {'ток/шаг':>8s} {'медиа':>5s} {'read md':>7s} {'read code':>9s} {'bash':>5s} {'медиа МБ':>8s} {'md МБ':>7s} {'code МБ':>7s}")
for day in DAYS:
    for role in ("поток А", "поток Б", "тестер", "ПМ"):
        a = agg.get((day, role))
        if not a:
            continue
        tok_per_step = a["tok"]/max(a["steps"],1)
        print(f"{day:10s} {role:8s} {a['tok']/1e6:7.1f}M {a['sessions']:6d} {a['steps']:6d} {tok_per_step:8.0f} "
              f"{a['calls']['медиа']:5d} {a['calls']['read:md']:7d} {a['calls']['read:code']:9d} {a['calls']['bash']:5d} "
              f"{a['res']['медиа']/1e6:8.2f} {a['res']['read:md']/1e6:7.2f} {a['res']['read:code']/1e6:7.2f}")
    print()
