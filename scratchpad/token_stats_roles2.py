import json, os, glob, datetime, collections

root = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions/wd_deepdive_5074e98a2589"
MSK = datetime.timezone(datetime.timedelta(hours=3))

def classify(f):
    try:
        with open(f, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                if '"turn.prompt"' not in line:
                    continue
                try: rec = json.loads(line)
                except Exception: continue
                if rec.get("type") != "turn.prompt": continue
                txt = " ".join(p.get("text","") for p in rec.get("input",[]) if isinstance(p,dict))
                if "Проект-менеджер" in txt: return "ПМ"
                if "живой мир" in txt: return "поток Б"
                if "корабль" in txt: return "поток А"
                if "Тестер" in txt or "тестер" in txt: return "тестер"
                if "UX/UI" in txt: return "UX"
                return "прочие"
    except Exception:
        pass
    return "прочие"

stats = collections.defaultdict(lambda: collections.defaultdict(lambda: [0,0,0,0,0]))
sesscount = collections.defaultdict(lambda: collections.defaultdict(int))
sessdur = collections.defaultdict(lambda: collections.defaultdict(float))

files = glob.glob(os.path.join(root, "*", "agents", "*", "wire.jsonl"))
for f in files:
    role = classify(f)
    first_t = last_t = None
    with open(f, "r", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            has_u = '"usage"' in line
            if not has_u and '"created_at"' not in line and '"time"' not in line:
                continue
            try: rec = json.loads(line)
            except Exception: continue
            t = rec.get("time") or rec.get("created_at")
            if t:
                if first_t is None: first_t = t
                last_t = t
            u = rec.get("usage")
            if isinstance(u, dict) and t:
                day = datetime.datetime.fromtimestamp(t/1000, MSK).strftime("%Y-%m-%d")
                s = stats[day][role]
                s[0]+=u.get("inputOther",0); s[1]+=u.get("output",0)
                s[2]+=u.get("inputCacheRead",0); s[3]+=u.get("inputCacheCreation",0); s[4]+=1
    if first_t:
        day = datetime.datetime.fromtimestamp(first_t/1000, MSK).strftime("%Y-%m-%d")
        sesscount[day][role] += 1
        if last_t: sessdur[day][role] += (last_t-first_t)/60000.0

def fmt(n):
    if n>=1_000_000: return f"{n/1_000_000:6.1f}M"
    if n>=1_000: return f"{n/1_000:6.0f}K"
    return f"{n:7d}"

for day in sorted(stats):
    print(f"=== {day} (МСК) ===")
    tot=[0,0,0,0,0]
    for role,s in sorted(stats[day].items(), key=lambda kv:-(kv[1][0]+kv[1][1]+kv[1][2]+kv[1][3])):
        allin=s[0]+s[2]+s[3]
        nsess=sesscount[day].get(role,0)
        dur=sessdur[day].get(role,0)
        print(f"  {role:10s} sess={nsess:2d} ({dur:5.0f} мин) req={s[4]:4d}  total={fmt(allin+s[1])}  output={fmt(s[1]).strip()}")
        for i in range(5): tot[i]+=s[i]
    allin=tot[0]+tot[2]+tot[3]
    print(f"  {'ИТОГО':10s} sess={sum(sesscount[day].values()):2d} ({sum(sessdur[day].values()):5.0f} мин) req={tot[4]:4d}  total={fmt(allin+tot[1])}")
    print()
