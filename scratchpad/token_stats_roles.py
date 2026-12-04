import json, os, glob, datetime, collections

root = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions/wd_deepdive_5074e98a2589"
MSK = datetime.timezone(datetime.timedelta(hours=3))

ROLES = [
    ("Проект-менеджер", "ПМ"),
    ("Dev: корабль", "поток А"),
    ("Dev поток А", "поток А"),
    ("поток А", "поток А"),
    ("Dev: живой мир", "поток Б"),
    ("Dev поток Б", "поток Б"),
    ("поток Б", "поток Б"),
    ("Тестер", "тестер"),
    ("тестер", "тестер"),
    ("UX/UI", "UX"),
    ("сценарист", "сценарист(?)"),
]

def classify(f):
    try:
        with open(f, "r", encoding="utf-8", errors="replace") as fh:
            head = fh.read(200000)
    except Exception:
        return "?"
    for pat, name in ROLES:
        if f"роль «{pat}»" in head or f"Роль: {pat}" in head or f"роль \"{pat}\"" in head:
            return name
    if "Погружение: Тестер" in head or "qa_runner" in head or "tools/qa" in head:
        return "тестер"
    if "UX/UI-дизайнер" in head:
        return "UX"
    if "живой мир" in head:
        return "поток Б"
    if "менеджер" in head.lower():
        return "ПМ"
    return "ручные/прочие"

# day -> role -> [inOther, out, cacheR, cacheC, req]
stats = collections.defaultdict(lambda: collections.defaultdict(lambda: [0,0,0,0,0]))
sesscount = collections.defaultdict(lambda: collections.defaultdict(int))

files = glob.glob(os.path.join(root, "*", "agents", "*", "wire.jsonl"))
print(f"deepdive wire.jsonl: {len(files)}")
for f in files:
    role = classify(f)
    sess_day = None
    with open(f, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if '"usage"' not in line:
                if sess_day is None and '"created_at"' in line:
                    try:
                        t = json.loads(line).get("created_at")
                        if t: sess_day = datetime.datetime.fromtimestamp(t/1000, MSK).strftime("%Y-%m-%d")
                    except Exception: pass
                continue
            try:
                rec = json.loads(line)
            except Exception:
                continue
            u = rec.get("usage")
            if not isinstance(u, dict): continue
            t = rec.get("time")
            if not t: continue
            day = datetime.datetime.fromtimestamp(t/1000, MSK).strftime("%Y-%m-%d")
            s = stats[day][role]
            s[0]+=u.get("inputOther",0); s[1]+=u.get("output",0)
            s[2]+=u.get("inputCacheRead",0); s[3]+=u.get("inputCacheCreation",0); s[4]+=1
    if sess_day:
        sesscount[sess_day][role] += 1

def fmt(n):
    if n>=1_000_000: return f"{n/1_000_000:6.1f}M"
    if n>=1_000: return f"{n/1_000:6.0f}K"
    return f"{n:7d}"

for day in sorted(stats):
    print(f"\n=== {day} (МСК) ===")
    tot=[0,0,0,0,0]
    for role,s in sorted(stats[day].items(), key=lambda kv:-(kv[1][0]+kv[1][1]+kv[1][2]+kv[1][3])):
        allin=s[0]+s[2]+s[3]
        nsess = sesscount[day].get(role, 0)
        print(f"  {role:16s} sess={nsess:2d} req={s[4]:4d}  total={fmt(allin+s[1])}  (output {fmt(s[1]).strip()})")
        for i in range(5): tot[i]+=s[i]
    allin=tot[0]+tot[2]+tot[3]
    print(f"  {'ИТОГО':16s} sess={sum(sesscount[day].values()):2d} req={tot[4]:4d}  total={fmt(allin+tot[1])}")
