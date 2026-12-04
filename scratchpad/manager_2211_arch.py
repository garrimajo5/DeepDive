# -*- coding: utf-8 -*-
"""Менеджер 22.11: CHANGELOG 14.11 -> архив; журнал паспорта 13-14.11 -> архив; строка менеджера в CHANGELOG."""
import io

# ---------- CHANGELOG ----------
CP = "CHANGELOG.md"
AP = "docs/archive/changelog-2026-11.md"

src = io.open(CP, encoding="utf-8").read()
lines = src.split("\n")
i14 = next(i for i, l in enumerate(lines) if l.startswith("## 2026-11-14"))
section = lines[i14:]
# убрать секцию 14.11 из CHANGELOG (и висячие пустые строки в конце)
new_lines = lines[:i14]
while new_lines and new_lines[-1] == "":
    new_lines.pop()
src = "\n".join(new_lines) + "\n"

# строка менеджера в секцию 2026-11-22
anchor = "## 2026-11-22\n"
assert anchor in src
entry = ("- Менеджер: фокусы 22.11 (вечер) — поток А: френель снят (PR #2077), свои пункты grafika-plan.md\n"
         "  исчерпаны, следующая #1757 (встройка террасы врат); поток Б: п. 1 (тени флоры) снят (PR #2076),\n"
         "  дальше замеры телефона по ободку/биолюму/планктону (запрос тестеру — первая строка фокуса), каталог\n"
         "  п. 2 целиком в архиве (dev-b.md 74 → 37 КБ); ANIM-003 отложен по правилу 10 дней (PR #1690 закрыта,\n"
         "  ветка жива); CHANGELOG 14.11 и журнал паспорта 13–14.11 — в архив; qa.md — строка про gh в PATH.\n")
src = src.replace(anchor, anchor + entry, 1)
io.open(CP, "w", encoding="utf-8", newline="\n").write(src)

# архив: секцию 14.11 после шапки (новые сверху)
arch = io.open(AP, encoding="utf-8").read()
al = arch.split("\n")
ihdr = next(i for i, l in enumerate(al) if l.startswith("## 2026-11-13"))
arch = "\n".join(al[:ihdr] + section + [""] + al[ihdr:])
arch = arch.replace("# Архив CHANGELOG — ноябрь 2026 (01–13.11)", "# Архив CHANGELOG — ноябрь 2026 (01–14.11)")
io.open(AP, "w", encoding="utf-8", newline="\n").write(arch)

# ---------- PASSPORT ----------
PP = "docs/PASSPORT.md"
JP = "docs/archive/passport-journal.md"

psrc = io.open(PP, encoding="utf-8").read()
pl = psrc.split("\n")
# строки таблицы за 14.11 и 13.11 (после строки 16.11, до пустой строки-конца таблицы)
i_from = next(i for i, l in enumerate(pl) if l.startswith("| 14.11.2026 |"))
i_to = next(i for i in range(i_from, len(pl)) if not pl[i].startswith("| "))
moved = pl[i_from:i_to]
assert all(l.startswith("| 1") for l in moved), moved[0][:40]
pl = pl[:i_from] + pl[i_to:]
psrc = "\n".join(pl)
psrc = psrc.replace("> Записи журнала до 13.11.2026 — в `docs/archive/passport-journal.md`.",
                    "> Записи журнала до 14.11.2026 — в `docs/archive/passport-journal.md`.")
io.open(PP, "w", encoding="utf-8", newline="\n").write(psrc)

jsrc = io.open(JP, encoding="utf-8").read()
jl = jsrc.split("\n")
irow = next(i for i, l in enumerate(jl) if l.startswith("| 12.11.2026 |"))
jsrc = "\n".join(jl[:irow] + moved + jl[irow:])
jsrc = jsrc.replace("записи до 13.11.2026.", "записи до 14.11.2026.")
io.open(JP, "w", encoding="utf-8", newline="\n").write(jsrc)

print("OK: CHANGELOG секция 14.11 =", len(section), "строк; журнал паспорта:", len(moved), "записей")
