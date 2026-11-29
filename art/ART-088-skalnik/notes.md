# ART-088 — скальник

Заказ [#2169](https://github.com/garrimajo5/DeepDive/issues/2169), база `main` `a07761f143a473de234b6fd39f357ec4f0f15ac3`. Основа — бестиарий, `docs/world.md`, `EcoSkalnik` и `SkalnikView`.

| Файл | Содержание |
|---|---|
| `01-list-rakursov.png` | Бок, верх, фронт, силуэт и линейка. На виде сверху четыре щупальца с каждой стороны и два рога над глазами. |
| `02-kozha.png` | Одна поверхность при маскировке, в переходе и после снятия маскировки. |
| `03-pozy.png` | Камень у норы кольчужника, раскрытие, ход и бросок к захвату. Врезка показывает добычу над мантией. |
| `04-vid-iz-nosa.jpg` | Сравнение вида с ориентировочных 2,5 м при выключенном и включённом прожекторе. |
| `05-vid-na-telefone.jpg` | Полноэкранный концепт 1280×720 с раскладкой кнопок по `Touch.Layout` для безопасной области во весь кадр. |

## Габариты и материалы

- Рабочий ориентир по габаритам раскрытой особи — около 2 м по размаху щупалец. Мантия с головой около 0,95 × 0,65 × 0,55 м (длина × ширина × высота). Рога 0,12–0,18 м по изгибу, в позе «камень» высота с рогами около 0,65 м. Пропорции предложены для 3D. Размер по листу сверху относится к раскрытой позе.
- Два коротких рога продолжают складки над глазами. В укрытии передний край опущен, глаза и присоски в тени, щупальца сложены под мантией. На листе укрытия скальник показан перед камнями соседней норы для сравнения фактуры. Игровое логово скальника находится примерно в 7 м от норы кольчужника.
- Маскировка `#4F4A5C`, тёмные прожилки `#34303D`, светлые пятна `#81778B`. Без маскировки кожа `#B8553C`, присоски `#A48A7B`, слабая тёплая эмиссия `#1F0805` (приближение цветов канала `GLOW`), эмиссия маскировки `#000000`. Переход пятнами на общей UV, самые крупные полосы читаются через муть. В глазах только отражение света. Октаэдр `#9DFFD0` — существующий образец игры, отдельный объект.
- До 5 000 треугольников, карты цвета, нормалей и эмиссии, одна особь. Крупные рога, сужение щупалец и чашечки, заметные у стекла, заложить в форму. Остальные присоски, поры и мелкие складки передать картой нормалей. На «Экономно» оставить восемь щупалец, два рога и читаемый край мантии, упростить чашечки и поперечные сечения.

## Риг и проверка

Восемь независимых цепочек у основания головы. Ориентир для первой раскладки — по четыре управляющих сегмента на щупальце, с мягким доворотом сужающегося кончика. Варьировать длину и фазу между цепочками. Движение вдоль дна тянет концы за телом. При броске ведущая цепочка раскрывается к захвату, остальные собираются в поток позади. Точка переноса образца — над мантией между рогами. Мантия дышит от опоры снизу (в игре высота ±5 %, ширина ±2,5 %, период 4,5 c), в маскировке около 30 % обычного размаха.

Сверены восемь щупалец сверху, два рога, цветовые состояния и четыре позы. На сравнительном носовом кадре часть щупалец перекрывается, для моделирования основной ракурс — вид сверху. Дистанция и муть заданы художественно. Маскировку рядом с реальными камнями и видимость с 2–3 м нужно проверить в игре после встройки. Файлы декодируются, каждый меньше 2 МБ.

## Генерация

Встроенный ImageGen, первый ракурсный лист использован как референс формы. Линейка, подписи сравнения и раскладка управления сделаны при экспорте в Pillow 13.0.0.

<details>
<summary>Ракурсы</summary>

16:9 dark charcoal studio production sheet for original DeepDive game, stylized realism, three separated views of exactly same alien cephalopod: true left profile, true top-down, frontal. Russian captions «СБОКУ», «СВЕРХУ», «СПЕРЕДИ». Low asymmetrical pear-shaped broad octopus mantle, two short blunt rear-slanted horns integrated into head just above two dark ochre eyes, wrinkled skin muted burnt terracotta #b8553c with slate freckles. Eight arms total, no other limbs and no squid fins, each gently tapers to a flexible soft point. TOP VIEW rigorous readable count with FOUR discrete arms rooted at each side of the head around the crown, all 8 tips clearly spaced, thickness varies gently. Side and front show small twin rows of scalloped suckers underneath, no open mouth; grey highlights on dorsal mantle folds. Shape leans horizontally, suggest real deep sea animal hiding as a rock, muted organic material and subtle warm subsurface tint. Fine realism in folds but strong shape reads. Keep large margins at all edges and room beneath art for precise scale.

</details>

<details>
<summary>Кожа</summary>

Use provided production sheet as the visual identity of a stylized realistic original game creature: squat pear-shaped mantle, exactly two short integrated horn flaps above the eyes, eight tapering suckered arms, no fins. Preserve this anatomy and colors. 16:9 material breakdown against charcoal slate, three matched magnified crops of the same area around mantle shoulder and horn, eyes barely visible, ordered left to right. First camouflaged cool gray violet #4F4A5C with broad dark and pale patches matching bordering local stone, rough microrelief; middle transitional irregular patches of slate breaking up into subdued warm ochre as local exposure returns, both patterns on SAME skin; right fully revealed low-saturation burnt copper #B8553C with slate freckles and extremely faint warm glow in the body folds, no red lights. Fine pores wrinkles and broad skin folds on all. Under each view only «КАМЕНЬ», «ПЕРЕХОД», «КОЖА».

</details>

<details>
<summary>Позы</summary>

Use provided production sheet as the visual identity of a stylized realistic original game creature: squat pear-shaped mantle, exactly two short integrated horn flaps above the eyes, eight tapering suckered arms, no fins. Preserve this anatomy and colors. 16:9 two-by-two pose storyboard concept sheet. Upper left «КАМЕНЬ»: slate-gray mantle at foot of an opening in five flattened violet-gray stones, same markings as neighbors, short horns align with rock chips, eyes shaded, all arms fully folded under the body with little silhouette evidence. Upper right «РАСКРЫТИЕ»: same compact animal lifting mantle with arms unfurling radially, oxidized copper skin returns in patches, light puff of silt. Lower left «ХОД»: mantle glides low toward left, long tapered arms stream behind to right, a thin dust trail touches floor, no jet or legs. Lower right «БРОСОК»: mantle and arms stream in diagonal upward lunge with long forward arm aimed at the expediton sub manipulator jaw, plus a small clearly outlined offset after-action vignette showing the captured pale mint green octahedron balanced over the mantle between the horns. Four clean separate panels equal size, minimal environment, no panels overlap one another, Russian text exactly the four labels.

</details>

<details>
<summary>Сравнение из окна</summary>

Use provided production sheet as the visual identity of a stylized realistic original game creature: squat pear-shaped mantle, exactly two short integrated horn flaps above the eyes, eight tapering suckered arms, no fins. Preserve this anatomy and colors. 16:9 realistic underwater gameplay concept seen from eye level inside warm dark ochre submarine cockpit looking through its wide nose window. A curious 2 meter octopus about 2.5 meters from glass, broad silhouette with two unmistakable short horns, eyes curious, eight softly drifting arms, low burnished rust warm color, tiny rim reflections, no threatening red glow. Split screen two exposures of exactly the same camera and same creature pose: on left lights off, readable as a darker horned profile with faint cold ambient and muted copper shape; on right cold white spotlight passes through drifting fine silt, reveals the animal's pale amber eye reflection and rows of suckers, same scale and framing. Character occupies central 46 percent width of each half; no other characters. Wide dark blue-violet water with faint stone ground and ribbon weeds well beyond subject. Thin clean split, no GUI and no typography.

</details>

<details>
<summary>Правка маскировки</summary>

Edit this exact four-panel storyboard. Change ONLY upper-left panel «КАМЕНЬ». Make its central octopus camouflage nearly indistinguishable from the stones, matching the violet slate of the stones and irregular bands, roll the mantle slightly to the side until the eyes are fully shaded and the two horn tips look like small chipped rock corners, all arms completely underneath. Put the resting animal on the ground just outside and to one side of the dark rock crevice, touching neighbouring rubble. Preserve all other panels, composition, and Russian labels.

</details>

<details>
<summary>Полный кадр из окна</summary>

Use supplied sheet as visual identity only. Original underwater exploration game full width 16:9 first person pilot view through one wide nose port with thin dark ochre metal sill at extreme edges. Curious alien horned octopus a realistic 2.5 m from the glass, occupying about 40 percent of screen width, centered slightly left and slightly above midline. EXACTLY two low horns, dark eyes, broad low oval pear-shaped terracotta mantle behind the eyes, eight tapered curling suckered arms angled down and sideways, relaxed. Cool white searchlight from below window falls on the animal through dense blue-grey underwater silt, with dim stones and sea grass far below. Small amount of ambient cyan, readable silhouette, authentic video game contrast. No split screen, no interface, no text.

</details>
