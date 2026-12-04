# -*- coding: utf-8 -*-
"""Архивация: CHANGELOG секции <= 19.11 -> changelog-2026-11.md; журнал паспорта 18-20.11 -> passport-journal.md."""
import io, sys

ROOT = r"D:/AI/DeepDive"

# --- 1. CHANGELOG: sections 2026-11-19 and 2026-11-18 -> archive ---
cl_path = ROOT + "/CHANGELOG.md"
with io.open(cl_path, encoding="utf-8") as f:
    cl = f.read()

lines = cl.split("\n")
# find section start offsets
starts = [i for i, l in enumerate(lines) if l.startswith("## ")]
sec = {}
for idx, i in enumerate(starts):
    end = starts[idx + 1] if idx + 1 < len(starts) else len(lines)
    sec[lines[i].strip()] = (i, end)

targets = ["## 2026-11-19", "## 2026-11-18"]
missing = [t for t in targets if t not in sec]
if missing:
    print("MISSING CHANGELOG SECTIONS:", missing); sys.exit(1)

# extract in target order (newest of the two first)
extracted = []
for t in targets:
    i, end = sec[t]
    extracted.append("\n".join(lines[i:end]).rstrip("\n"))
block_cl = "\n\n".join(extracted) + "\n"

# remove from CHANGELOG (from bottom to top)
for t in sorted(targets, key=lambda t: sec[t][0], reverse=True):
    i, end = sec[t]
    del lines[i:end]
with io.open(cl_path, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines).rstrip("\n") + "\n")

# prepend to archive after header (first 3 lines: title + blank + note)
ar_path = ROOT + "/docs/archive/changelog-2026-11.md"
with io.open(ar_path, encoding="utf-8") as f:
    ar = f.read()
ar_lines = ar.split("\n")
# header: lines 0..2 = title, blank, note; then blank line at 3
insert_at = 4 if ar_lines[3].strip() == "" else 3
new_ar = "\n".join(ar_lines[:insert_at]) + "\n" + block_cl + "\n" + "\n".join(ar_lines[insert_at:]).lstrip("\n")
# update title range and note
new_ar = new_ar.replace(
    "# Архив CHANGELOG — ноябрь 2026 (01–17.11)",
    "# Архив CHANGELOG — ноябрь 2026 (01–19.11)", 1)
new_ar = new_ar.replace(
    "секция 17.11 дописана 25.11.2026 (новые сверху).",
    "секция 17.11 дописана 25.11.2026; секции 18–19.11 дописаны 27.11.2026 (новые сверху).", 1)
with io.open(ar_path, "w", encoding="utf-8", newline="\n") as f:
    f.write(new_ar.rstrip("\n") + "\n")
print("CHANGELOG archived:", ", ".join(targets))

# --- 2. PASSPORT journal: rows 20.11/19.11/18.11 -> archive ---
pp_path = ROOT + "/docs/PASSPORT.md"
with io.open(pp_path, encoding="utf-8") as f:
    pp = f.read()

pp_lines = pp.split("\n")
prefixes = ("| 20.11.2026 |", "| 19.11.2026 |", "| 18.11.2026 |")
moved, kept = [], []
for l in pp_lines:
    if l.startswith(prefixes):
        moved.append(l)
    else:
        kept.append(l)
if len(moved) != 9:
    print("EXPECTED 9 JOURNAL ROWS, GOT", len(moved)); sys.exit(1)

with io.open(pp_path, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(kept).rstrip("\n") + "\n")

# order for archive: 20.11 first, then 19.11, then 18.11 (newest on top)
moved_sorted = sorted(moved, key=lambda l: l.split("|")[1].strip(), reverse=True)
block_pp = "\n".join(moved_sorted) + "\n"

pj_path = ROOT + "/docs/archive/passport-journal.md"
with io.open(pj_path, encoding="utf-8") as f:
    pj = f.read()
pj_lines = pj.split("\n")
# find table header end: line starting with "| --- |" then insert after it
hdr_idx = next(i for i, l in enumerate(pj_lines) if l.startswith("| --- |"))
insert_at = hdr_idx + 1
new_pj = "\n".join(pj_lines[:insert_at]) + "\n" + block_pp + "\n" + "\n".join(pj_lines[insert_at:]).lstrip("\n")
new_pj = new_pj.replace(
    "дописано 25.11.2026: записи 17.11.2026 (старше недели).",
    "дописано 25.11.2026: записи 17.11.2026 (старше недели); дописано 27.11.2026: записи 18–20.11.2026 (старше недели).", 1)
with io.open(pj_path, "w", encoding="utf-8", newline="\n") as f:
    f.write(new_pj.rstrip("\n") + "\n")

# update the pointer line in PASSPORT.md
pp2 = io.open(pp_path, encoding="utf-8").read()
pp2 = pp2.replace(
    "> Записи журнала до 17.11.2026 включительно — в `docs/archive/passport-journal.md`.",
    "> Записи журнала до 20.11.2026 включительно — в `docs/archive/passport-journal.md`.")
io.open(pp_path, "w", encoding="utf-8", newline="\n").write(pp2)
print("PASSPORT journal archived: 20.11 x4, 19.11 x3, 18.11 x2")
