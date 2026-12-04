import json

raw = open(r"D:/AI/DeepDive/scratchpad/last_comments.txt", encoding="utf-8").read()
start = raw.find("[")
data = json.loads(raw[start:])
print("count", len(data))
for c in data[-10:]:
    body = c["body"][:700].replace("\n", " | ")
    print("---", c["created_at"], c["html_url"].rsplit("-", 1)[-1])
    print(body)
    print()
