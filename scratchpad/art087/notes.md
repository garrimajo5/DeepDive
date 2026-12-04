# ART-087 — кольчужник

Заказ [#2149](https://github.com/garrimajo5/DeepDive/issues/2149), база `main` `7d9421444e067872d61da9e36739bb08f2584bcc`. Источники — бестиарий, `docs/world.md`, `EcoKrab` и `KrabView`. Масштаб на листе относится к панцирю особи около 1 м. Коэффициент 1,25 в текущей сцене учесть при подгонке в игре.

| Файл | Содержание |
|---|---|
| `01-list-rakursov.png` | Бок, верх, фронт и силуэт. Шесть ходильных ног и две отдельные клешни. |
| `02-igly-i-pantsir.png` | Игла шипоёжа отдельно, крепление в разрезе и внешний вид узла. |
| `03-pozy.png` | Охрана у пяти плоских камней, раскол шипоёжа, ход по дну с мутью у стоп. |
| `04-vid-iz-nosa.jpg` | Иллюстрация угрозы в свете прожектора на ориентировочных 10 м. |
| `05-vid-na-telefone.jpg` | Тот же вид в 1280×720 с кругами по геометрии `Touch.Layout` для безопасной области во весь кадр. |

## Габариты и сборка модели

- Рабочий размер панциря около 1,0 × 1,1 м в плане. Продольный размер близок к 1 м после игрового множителя, поперечный в текущем макете выходит шире. Размах стоп в рабочей позе ≈ 1,7–1,9 м, клешня с щипцами ≈ 0,4–0,45 м, с вытянутой рукой ≈ 0,65 м. Высота входа в нору ≈ 1,1 м, внешний силуэт группы камней ≈ 1,7 м. Это ориентиры концепта, на встройке сверить с исходными позами и существующей норой.
- Купол и нижний обод — два крупных яруса хитина. Ступени внешнего контура, крупные сколы и гнёзда игл задать геометрией. Поры, мелкие наросты и борозды передать картой нормалей.
- 3–10 игл по возрасту. На виде сверху показаны шесть. Фиолетовый стержень входит в шов между щитками и зажат хитиновым буртиком. Разная посадка и длина подчёркивают, что иглы собраны у шипоежей. Держать иглы отдельными элементами для появления по ходу игры. Свечение на коротком кончике.
- Риг. Шесть ног, по три на борт, отдельные корни, сгибы и стопы. У двух клешней независимые подъём у основания, локтевой сгиб, поворот кисти и подвижная половина щипцов. В охране щипцы подняты над панцирем. При расколе сведены к дну вокруг шипоёжа диаметром около 0,5 м. Дыхание — мягкое расширение купола с закреплёнными иглами. Стопы сохраняют опору на грунте.
- Бюджет до 4 000 треугольников на особь, карты цвета, нормалей и эмиссии. Для «Экономно» оставить контуры клешней, ног и игл, убрать мелкие зубцы и рельеф гнёзд. Отдельные LOD в заказ не входят.

## Палитра и проверка

`#8A4A2E` панцирь, `#6A3A26` ноги, `#C06A3A` клешни, `#1A0804` слабая тёплая эмиссия панциря, `#4D2666` стержни, `#8CF2FF` эмиссия кончиков, `#4F4A5C` камни норы. Глаза тёмные со слабым отражением.

Сверены шесть опор на виде сверху, форма гнезда и различие охраны и хода по силуэту. На кадре с кнопками «Всплыть» касается крайней правой стопы, обе клешни и иглы читаются. Кадр задаёт художественную цель. Видимость в штатной камере при 7, 10 и 12 м нужно проверить после встройки. Все пять картинок декодируются и весят менее 2 МБ.

## Генерация

Встроенный ImageGen. Первый лист служил референсом формы для деталей, поз и кадра из окна. Размеры, масштабная линейка и раскладка кнопок доведены при экспорте в Pillow 13.0.0.

<details>
<summary>Ракурсы</summary>

Stylized realism videogame production model sheet, 16:9. Original one-meter abyssal crab 'Кольчужник', identical subject in three true orthographic views side, top, front, visibly spaced on matte dark blue charcoal background. Copper brown broad flattened oval double-lip chitin carapace with dark pitting, six walking legs total (exactly three segmented legs per side, plus two separate powerful orange-brown pincers in front), tapered flat feet, two small recessed eyes. In the overhead view make a rigorous count: 3 feet along each side, 2 distinct open claws at the front with open dust-free space between them. Exactly six clearly foreign needle-like urchin spines, inserted at irregular shallow angles into a few obvious slots between shell plates like mended armor; sparse long deep purple shafts with only tiny pale cyan tips. Copper chitin natural arcade-realism, dull purple and cyan glints, no red light. Bold broad claw silhouette, low crab posture. Labels in Russian exactly «СБОКУ», «СВЕРХУ», «СПЕРЕДИ» and no other lettering, no arrows, no scales, spare bottom margin for precise scale. Quiet studio lighting, game-ready design detail. All panels fully within margins.

</details>

<details>
<summary>Иглы</summary>

Use provided crab sheet as identity reference. Same low broad double-lip copper chitin European-urchin-shell pitting, six walking legs with flat feet and two broad front pincers, deep purple foreign urchin needles with minute ice-cyan tips, no red emission. Stylized realism for an original underwater game. 16:9 production detail illustration on uniform dark slate. Left: isolated single purple urchin needle horizontal with tiny cyan distal tip and blunt proximal base, with space and small Russian labels «СТЕРЖЕНЬ» and «КОНЧИК». Right: an enlarged oblique sectional detail of a single needle mechanically wedged at a shallow angle between two overlapping copper chitin plates, chitin collar retaining the base, shaft clearly different material, coarse chipped plate rim modeled, fine pits on surface. Label «КРЕПЛЕНИЕ». Accompany exposed cutaway and assembled view without additional labels. Matte background.

</details>

<details>
<summary>Позы</summary>

Use provided crab sheet as identity reference. Same low broad double-lip copper chitin European-urchin-shell pitting, six walking legs with flat feet and two broad front pincers, deep purple foreign urchin needles with minute ice-cyan tips, no red emission. Stylized realism for an original underwater game. Landscape 16:9 three-panel pose sheet on dark slate with separate scenes, same size crab with six legs plus claws. Left «ОХРАНА»: stands in front of low entrance framed by five flat gray-purple rocks, both pincers pointed up and open over brow, lower feet clearly planted. Middle «РАСКОЛ»: pincers gripping opposite sides of one intact and slightly cracked purple spiny urchin half body-width at the floor, crab lowered, no gore. Right «ХОД»: crabs side-on with staggered segmented legs, pincers carried low away from brow, light sediment puffs beneath footsteps. Make silhouettes especially distinct at small size, bodies and paws fully in frame. Only these Russian labels.

</details>

<details>
<summary>Кадр из окна</summary>

Use provided crab sheet as identity reference. Same low broad double-lip copper chitin European-urchin-shell pitting, six walking legs with flat feet and two broad front pincers, deep purple foreign urchin needles with minute ice-cyan tips, no red emission. Stylized realism for an original underwater game. Landscape 16:9 cinematic frame looking straight out an expedition submarine's central forward viewport; dark muted ochre metal edges only in outermost frame. Ten meters ahead from the pilot is a roughly one meter alien crab guarding a narrow burrow built from five horizontal flattened purple-gray stones beside coarse eelgrass. Creature about 12 percent frame width, slightly right of center and below midline, silhouette of BOTH pincers raised high over brow and open is prominent against a light patch of silt and rock, six segmented low legs. Tiny cool pale blue pinlights on foreign needles distinguish the body from the den. Narrow cool-white headlamp slants across the sand and cloud of drifting sediment, underwater teal deep garden. Exclude UI and text, no huge close-up, realistic game visibility rather than poster lighting.

</details>
