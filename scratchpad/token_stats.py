import json, os, glob, datetime, collections

root = r"C:/Users/FEDYA/AppData/Roaming/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home/sessions"
MSK = datetime.timezone(datetime.timedelta(hours=3))

# day -> ws -> [inputOther, output, cacheRead, cacheCreate, requests]
stats = collections.defaultdict(lambda: collections.defaultdict(lambda: [0,0,0,0,0]))

files = glob.glob(os.path.join(root, "*", "*", "agents", "*", "wire.jsonl"))
print(f"wire.jsonl files: {len(files)}")
for f in files:
    ws = f.split(os.sep)[-5]
    try:
        with open(f, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                if '"usage"' not in line:
                    continue
                try:
                    rec = json.loads(line)
                except Exception:
                    continue
                u = rec.get("usage")
                if not isinstance(u, dict):
                    continue
                t = rec.get("time") or rec.get("created_at")
                if not t:
                    continue
                day = datetime.datetime.fromtimestamp(t/1000, MSK).strftime("%Y-%m-%d")
                s = stats[day][ws]
                s[0] += u.get("inputOther", 0)
                s[1] += u.get("output", 0)
                s[2] += u.get("inputCacheRead", 0)
                s[3] += u.get("inputCacheCreation", 0)
                s[4] += 1
    except Exception as e:
        print("ERR", f, e)

def fmt(n):
    if n >= 1_000_000: return f"{n/1_000_000:.1f}M"
    if n >= 1_000: return f"{n/1_000:.0f}K"
    return str(n)

for day in sorted(stats):
    print(f"\n=== {day} (МСК) ===")
    tot = [0,0,0,0,0]
    for ws, s in sorted(stats[day].items(), key=lambda kv: -(kv[1][0]+kv[1][1]+kv[1][2]+kv[1][3])):
        allin = s[0]+s[2]+s[3]
        print(f"  {ws:35s} req={s[4]:4d}  input={fmt(allin):>7s} (cache {fmt(s[2])})  output={fmt(s[1]):>7s}  total={fmt(allin+s[1]):>8s}")
        for i in range(5): tot[i] += s[i]
    allin = tot[0]+tot[2]+tot[3]
    print(f"  {'ИТОГО':35s} req={tot[4]:4d}  input={fmt(allin):>7s} (cache {fmt(tot[2])})  output={fmt(tot[1]):>7s}  total={fmt(allin+tot[1]):>8s}")
