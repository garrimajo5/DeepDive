# -*- coding: utf-8 -*-
"""Ужатие контекста ролей (бережливый контекст, 20.11.2026).
Работает в worktree scratchpad/pm-ctx. Идемпотентность НЕ гарантируется — один прогон."""
import io, re, sys, os

WT = r'D:\AI\DeepDive\scratchpad\pm-ctx'

def read(p):
    with io.open(os.path.join(WT, p), encoding='utf-8') as f:
        return f.read().split('\n')

def write(p, lines):
    with io.open(os.path.join(WT, p), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines))

def rng(lines, a, b):
    """1-indexed inclusive slice."""
    return lines[a-1:b]

report = []

# ================= dev-b.md =================
lines = read('docs/roles/dev-b.md')
assert lines[80] == '## Текущий фокус', lines[80]
assert lines[83].startswith('- **Снято 20.11'), lines[83][:60]
assert lines[240].startswith('- **#738 закрыт**'), lines[240][:60]
assert lines[241].startswith('- **Не ждёт никого'), lines[241][:60]
assert lines[660].startswith('- **Что первым'), lines[660][:60]
assert 'mid_calm' in lines[709], lines[709][:60]
assert lines[753].strip().startswith('#1499'), lines[753][:60]
assert lines[754].startswith('- Удар подписан'), lines[754][:60]

archive_b = []
for a, b in [(101,132),(138,148),(153,164),(171,172),(176,183),(204,205),(221,226),(232,241),(711,754)]:
    archive_b += rng(lines, a, b) + ['']

# --- каталог п. 2: 242..660 ---
catalog = rng(lines, 242, 660)
sub_re = re.compile(r'^\s+\(([а-яё0-9]+)\)\s')
marker_re = re.compile(r'(Новый кандидат|У кандидата|Перед кандидатом|следующий кандидат|Тест «|Кандидат «)')
cat_out, cat_drop = [], []
skip = False
for ln in catalog:
    if sub_re.match(ln):
        cat_out.append(ln)
        skip = '— сделано' in ln
        continue
    if skip:
        if ln.strip() == '':
            cat_drop.append(ln); continue
        if not ln.startswith((' ', '\t')):
            skip = False
            cat_out.append(ln); continue
        if marker_re.search(ln):
            skip = False
            cat_out.append(ln); continue
        cat_drop.append(ln)
    else:
        cat_out.append(ln)

# --- правило бережливого чтения (после строки 16) ---
reading_rule = [
'5. **Бережливое чтение** (расход токенов, журнал паспорта 20.11): файл правил читай один раз за запуск; после',
'   своей правки файл не перечитывай целиком — проверяй место правки (Read по региону или Grep); после компакции',
'   читай только нужный раздел. История «Текущего фокуса» старше 3 дней — в архиве `docs/roles/archive/`,',
'   без нужды не открывай.',
]

new_b  = rng(lines, 1, 15)          # 1..15 (до конца п. 4 вводного списка — строка 16 пустая? нет: 15-16 это п.4)
new_b  = rng(lines, 1, 16)          # 1..16 включительно (п. 4 — строки 15-16)
new_b += reading_rule
new_b += rng(lines, 17, 81)         # 17..81 (## Текущий фокус)
new_b.append('_Ведёт проект-менеджер. Обновлено 20.11.2026, 16:00 МСК._')
new_b.append('')
new_b.append('> История фокуса старше 3 дней и вырезанные продолжения выполненных под-записей каталога п. 2 —')
new_b.append('> в `docs/roles/archive/dev-b-focus.md` (переносит проект-менеджер).')
new_b.append('')
for a, b in [(84,100),(133,137),(149,152),(165,170),(173,175),(184,203),(206,220),(227,231)]:
    new_b += rng(lines, a, b) + ['']
new_b += cat_out + ['']
for a, b in [(661,710),(755,760)]:
    new_b += rng(lines, a, b) + ['']
while new_b and new_b[-1] == '':
    new_b.pop()
new_b.append('')

write('docs/roles/dev-b.md', new_b)

arch_b = [
'# Архив «Текущего фокуса» потока Б (`docs/roles/dev-b.md`)',
'',
'Перенесено проект-менеджером 20.11.2026 (бережливый контекст — журнал паспорта 20.11):',
'датированные «Снято/Сделано/Было» старше 3 дней и вырезанные продолжения выполненных под-записей',
'каталога п. 2 (у каждой в фокусе осталась первая строка с номером PR).',
'',
'---',
'',
] + archive_b + [
'',
'---',
'',
'## Вырезанные продолжения выполненных под-записей каталога п. 2',
'',
] + cat_drop + ['']
write('docs/roles/archive/dev-b-focus.md', arch_b)
report.append(('dev-b.md', len('\n'.join(lines).encode('utf-8')), len('\n'.join(new_b).encode('utf-8'))))

# ================= dev-a.md =================
lines = read('docs/roles/dev-a.md')
assert lines[72] == '## Текущий фокус', lines[72]
assert lines[94].startswith('- **Очередь'), lines[94][:60]
assert lines[95].strip().startswith('0. **Снято 18.11'), lines[95][:60]
assert lines[107].strip().startswith('1. **Снято 17.11 (13:45)'), lines[107][:60]
assert lines[112].strip().startswith('2. **Ждёт повтора:**'), lines[112][:60]
assert lines[116].strip().startswith('- **Снято 19.11'), lines[116][:60]
assert lines[173].strip().startswith('- **#1757:**'), lines[173][:60]
assert lines[207].startswith('- **Сделано 13.11'), lines[207][:60]
assert lines[212].startswith('- **#727 ANIM-003'), lines[212][:60]
assert lines[250].startswith('- Сделано и снято 13.11 (05:50'), lines[250][:60]
assert lines[285].strip().startswith('`shot.gd` (PR #1585'), lines[285][:60]
assert lines[286].startswith('- CI-пробы'), lines[286][:60]

archive_a = []
for a, b in [(96,110),(119,125),(128,131),(135,139),(145,152),(155,157),(163,163),(171,173),(208,212),(251,286)]:
    archive_a += rng(lines, a, b) + ['']

new_a  = rng(lines, 1, 16)
new_a += reading_rule
new_a += rng(lines, 17, 73)         # до ## Текущий фокус включительно (строка 73)
new_a.append('_Ведёт проект-менеджер. Обновлено 20.11.2026, 16:00 МСК._')
new_a.append('')
new_a.append('> История фокуса старше 3 дней — в `docs/roles/archive/dev-a-focus.md` (переносит проект-менеджер).')
new_a.append('')
new_a += rng(lines, 76, 95)         # вводные правила + этапы + «Очередь — бери сверху вниз»
new_a += [
'  0. **Снято 18.11 (22:00) — п. 0 целиком:** макет ART-085 v3 проверен полностью (PR #1994, #2002, #2006,',
'     #2012, #2018). **Мяч у уровней и ГД:** до сводного вывода в #1788 `world.md` и код корабля не менять;',
'     после вывода — MOD-заказ художнику (черновик открыт, art.md), правка `world.md` — PR гейм-дизайнера.',
'     Подробности — в архиве.',
'  1. **Снято 17.11 — п. 1 целиком:** #1966 (PR #1968), #1970 (PR #1973, ждёт приёмки UX), отчёты тестера,',
'     #1958 (PR #1961), #1964 (PR #1965), `tests/vremya.txt` (PR #1963). Подробности — в архиве.',
] + rng(lines, 111, 118) + ['']     # Правило 111-112, п. 2, Снято 19.11
for a, b in [(126,127),(132,134),(140,144),(153,154),(158,162),(164,170),(174,207)]:
    new_a += rng(lines, a, b) + ['']
new_a += rng(lines, 213, 250) + ['']
new_a += rng(lines, 287, 288) + ['']
while new_a and new_a[-1] == '':
    new_a.pop()
new_a.append('')
write('docs/roles/dev-a.md', new_a)

arch_a = [
'# Архив «Текущего фокуса» потока А (`docs/roles/dev-a.md`)',
'',
'Перенесено проект-менеджером 20.11.2026 (бережливый контекст — журнал паспорта 20.11):',
'датированные «Снято/Сделано» старше 3 дней (в фокусе п. 0 и п. 1 очереди заменены строками-итогами).',
'',
'---',
'',
] + archive_a + ['']
write('docs/roles/archive/dev-a-focus.md', arch_a)
report.append(('dev-a.md', len('\n'.join(lines).encode('utf-8')), len('\n'.join(new_a).encode('utf-8'))))

# ================= PASSPORT.md =================
lines = read('docs/PASSPORT.md')
assert lines[192] == '## Журнал ключевых решений', lines[192]
assert lines[198].startswith('| Дата |'), lines[198][:40]
assert lines[200].startswith('| 20.11.2026 | Частота запусков'), lines[200][:60]
assert lines[220].startswith('| 13.11.2026 | SND-009'), lines[220][:60]
assert lines[221].startswith('| 12.11.2026 | Chrome'), lines[221][:60]
assert lines[244].startswith('| 19.10.2026 |'), lines[244][:60]
assert lines[245] == '', repr(lines[245])

journal_old = rng(lines, 222, 245)  # 12.11.2026 .. 19.10.2026

new_row = ('| 20.11.2026 | Бережливый контекст ролей (расход токенов ~200M/день, 94–97 % — входной контекст): '
'«Текущий фокус» dev-a/dev-b ужат — датированные «Снято/Сделано» старше 3 дней и продолжения выполненных '
'под-записей каталога перенесены в `docs/roles/archive/`, записи журнала до 13.11 — в `docs/archive/passport-journal.md`; '
'в файлы ролей добавлено правило бережливого чтения (файл правил — раз за запуск, после правки и компакции — только нужный раздел). '
'Оценка эффекта — с замером расхода через неделю (решение 20.11 о частоте запусков) | владелец (чат 20.11, «прими меры») | '
'`docs/roles/dev-a.md`, `dev-b.md`, `docs/roles/archive/`, `docs/archive/` |')

new_p  = rng(lines, 1, 197)
new_p += ['> Записи журнала до 13.11.2026 — в `docs/archive/passport-journal.md`.', '']
new_p += rng(lines, 199, 200)       # шапка таблицы
new_p += [new_row]
new_p += rng(lines, 201, 221)       # 20.11..13.11
new_p += ['']
new_p += rng(lines, 247, 281)       # примечание 27.10 и далее до конца
write('docs/PASSPORT.md', new_p)

arch_p = [
'# Архив журнала ключевых решений (`docs/PASSPORT.md`)',
'',
'Перенесено проект-менеджером 20.11.2026 (бережливый контекст — журнал паспорта 20.11): записи до 13.11.2026.',
'Актуальный журнал — в `docs/PASSPORT.md`, новые записи — сверху там же.',
'',
'| Дата | Решение | Кто | Где |',
'| --- | --- | --- | --- |',
] + journal_old + ['']
write('docs/archive/passport-journal.md', arch_p)
report.append(('PASSPORT.md', len('\n'.join(lines).encode('utf-8')), len('\n'.join(new_p).encode('utf-8'))))

for name, before, after in report:
    print(f'{name}: {before} -> {after} байт (-{100 - after*100//before} %)')
print('cat_drop строк:', len(cat_drop), 'байт:', len('\n'.join(cat_drop).encode('utf-8')))
print('OK')
