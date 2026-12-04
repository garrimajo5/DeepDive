# -*- coding: utf-8 -*-
"""Доводка разбора: байты вывода bash, число компакций, длина сессий по шагам."""
import json, os, glob, collections, datetime

ROOT = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions/wd_deepdive_5074e98a2589"
MSK = datetime.timezone(datetime.timedelta(hours=3))
DAYS = ["2026-11-22", "2026-11-24", "2026-11-25", "2026-11-26"]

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

files = glob.glob(os.path.join(ROOT, "*", "agents", "main", "wire.jsonl"))
agg = collections.defaultdict(lambda: {"bash_bytes":0, "bash_calls":0, "compactions":0, "steps":0, "sessions":0, "long_sessions":0})
for f in files:
    role = classify_role(f)
    if role not in ("поток А", "поток Б", "тестер"):
        continue
    first_day = None
    bash_bytes = bash_calls = compactions = steps = 0
    call_is_bash = {}
    with open(f, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            try:
                rec = json.loads(line)
            except Exception:
                continue
            t = rec.get("type")
            if t == "usage.record" and first_day is None:
                first_day = datetime.datetime.fromtimestamp(rec["time"]/1000, MSK).strftime("%Y-%m-%d")
            elif t == "llm.request":
                steps += 1
            elif t == "context.apply_compaction":
                compactions += 1
            elif t == "context.append_loop_event":
                ev = rec.get("event", {})
                if ev.get("type") == "tool.call":
                    call_is_bash[ev.get("toolCallId")] = (ev.get("name") == "Bash")
                    if ev.get("name") == "Bash":
                        bash_calls += 1
                elif ev.get("type") == "tool.result" and call_is_bash.get(ev.get("toolCallId")):
                    bash_bytes += len(ev.get("result", {}).get("output") or "")
    if first_day is None or first_day < "2026-11-22":
        continue
    a = agg[(first_day, role)]
    a["bash_bytes"] += bash_bytes
    a["bash_calls"] += bash_calls
    a["compactions"] += compactions
    a["steps"] += steps
    a["sessions"] += 1
    if steps > 80:
        a["long_sessions"] += 1

print(f"{'день':10s} {'роль':8s} {'сессий':>6s} {'шагов':>6s} {'шагов/сесс':>10s} {'>80 шагов':>9s} {'компакций':>9s} {'bash МБ':>8s} {'КБ/вызов':>8s}")
for day in DAYS:
    for role in ("поток А", "поток Б", "тестер"):
        a = agg.get((day, role))
        if not a:
            continue
        print(f"{day:10s} {role:8s} {a['sessions']:6d} {a['steps']:6d} {a['steps']/a['sessions']:10.0f} "
              f"{a['long_sessions']:9d} {a['compactions']:9d} {a['bash_bytes']/1e6:8.2f} {a['bash_bytes']/max(a['bash_calls'],1)/1e3:8.1f}")
    print()
