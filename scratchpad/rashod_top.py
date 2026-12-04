# -*- coding: utf-8 -*-
"""Детальный разбор самых дорогих сессий 25-26.11: потоки А/Б.
Для каждой: задача (первый issue из промпта), шаги, токены, cache-read, медиа,
доля мусора (повторные чтения одного файла)."""
import json, os, glob, collections, datetime, re

ROOT = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions/wd_deepdive_5074e98a2589"
MSK = datetime.timezone(datetime.timedelta(hours=3))

def classify_role_and_task(path):
    role, task = "прочие", ""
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
            for key, r in (("живой мир", "поток Б"), ("корабль", "поток А"),
                           ("Тестер", "тестер"), ("Проект-менеджер", "ПМ")):
                if key in txt:
                    role = r
                    break
            m = re.findall(r"#(\d{3,4})", txt)
            if m:
                task = "#" + ", #".join(m[:4])
            return role, task
    return role, task

def analyze(path):
    usage_all = 0
    cache_read = 0
    inp_other = 0
    steps = 0
    media = 0
    reads = collections.Counter()   # path -> count
    edits = 0
    bash_cmds = 0
    first_day = None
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
                usage_all += u.get("inputOther",0)+u.get("output",0)+u.get("inputCacheRead",0)+u.get("inputCacheCreation",0)
                cache_read += u.get("inputCacheRead",0)
                inp_other += u.get("inputOther",0)
            elif t == "llm.request":
                steps += 1
            elif t == "context.append_loop_event":
                ev = rec.get("event", {})
                if ev.get("type") == "tool.call":
                    name = ev.get("name","")
                    args = ev.get("args") or {}
                    if name == "ReadMediaFile":
                        media += 1
                    elif name == "Read":
                        p = args.get("path","")
                        reads[os.path.basename(p)] += 1
                    elif name in ("Edit","Write"):
                        edits += 1
                    elif name == "Bash":
                        bash_cmds += 1
    return first_day, usage_all, cache_read, inp_other, steps, media, edits, bash_cmds, reads

files = glob.glob(os.path.join(ROOT, "*", "agents", "main", "wire.jsonl"))
rows = []
for f in files:
    role, task = classify_role_and_task(f)
    if role not in ("поток А", "поток Б"):
        continue
    day, tok, cr, io_, steps, media, edits, bash_cmds, reads = analyze(f)
    if day is None or day < "2026-11-24":
        continue
    rows.append((tok, day, role, task, steps, cr, io_, media, edits, bash_cmds, reads))

rows.sort(reverse=True)
print(f"{'день':10s} {'роль':7s} {'токены':>7s} {'шаги':>5s} {'кэш%':>5s} {'медиа':>5s} {'правки':>6s} {'bash':>5s}  задача / топ повторных чтений")
for tok, day, role, task, steps, cr, io_, media, edits, bash_cmds, reads in rows[:14]:
    top = ", ".join(f"{k}×{v}" for k, v in reads.most_common(3))
    print(f"{day:10s} {role:7s} {tok/1e6:6.1f}M {steps:5d} {100*cr/max(tok,1):4.0f}% {media:5d} {edits:6d} {bash_cmds:5d}  {task} | {top}")
