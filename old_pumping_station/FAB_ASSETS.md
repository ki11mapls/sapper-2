# Старая насосная — 3D-модели Quixel Megascans на Fab

Подборка от 14 декабря 2026 для [игрового подъёма](game.tscn). Основа — [план уровня](../level_pipeline/config/level_config.json), [генератор растительности](../level_pipeline/generators/environment.py), [станция](../level_pipeline/config/station.json) и 25 GLB из generated. В подборке 27 моделей. В карточках заявлены glTF и FBX. Для первой проверки скачать glTF среднего качества (Mid / 2K, если есть). Размеры приведены в порядке Fab, прочерк означает отсутствие данных. Перед тиражированием проверить масштаб, материалы и вид из камеры. Цены и наличие в личной библиотеке неизвестны. Форматы указаны по карточкам Fab, импорт архивов не проверялся.

## Что уже есть

Игровой участок 200 × 140 м. Серпантин длиной около 321 м поднимается с отметки 1 м до 30 м. На юго-востоке река, на склонах выходы сланца, хвойные рощи, остатки построек и террасы. Вверху двор 40 × 35 м и корпус 12 × 8 м. Отдельный пояс окружения шириной 40 м и дальний фон можно оставить упрощёнными.

В Vegetation.glb 139 стволов и 556 частей крон по четыре на дерево. 492 элемента Scrub образуют 164 группы. В Rocks.glb 935 элементов Shale. В Ruins.glb 118 частей, в Terraces.glb ещё 39. Это количество частей сцены. Для разнообразия достаточно повторять несколько моделей с разным масштабом и поворотом.

В здании уже есть два насоса, операторская, мебель, щитовая аппаратура, светильники и трубы. Снаружи два резервуара, шесть секций ограды общей длиной 139 м, четыре створки ворот, четыре фонаря, пять бочек и пять грузовых мест. Геометрию корпуса, резервуаров, ограды и крыши стоит сохранить. Для них сначала проверить материалы из приложения.

## 1. Первый проход по серпантину и залу

| № | Модель Quixel Megascans на Fab | Габариты, м | Применение |
|---|---|---|---|
| 1 | [Forest Nordic Rock Mossy Stone Small 01](https://www.fab.com/listings/116f8f78-4d17-4762-9019-ab8f839493ae) | 1,03 × 1,21 × 0,67 | Замшелый камень у колеи |
| 2 | [Forest Nordic Rock Boulder Stone Medium 05](https://www.fab.com/listings/08599508-d4e7-406c-87e8-1d8bdce4bd7a) | 4,23 × 6,88 × 1,33 | Скалистый выступ на внешнем склоне |
| 3 | [Wild Grass](https://www.fab.com/listings/50d9a417-73ed-4132-9421-6be3d4f7432e) | — | Куртины травы по краям дороги |
| 4 | [Fern](https://www.fab.com/listings/bc67dbc4-912f-46ca-ab17-197211fa5d3f) | — | Папоротник в тени деревьев |
| 5 | [Bilberry](https://www.fab.com/listings/0fe0b0f0-c39a-4162-808a-4aafea7a1d7b) | — | Черника для низкого подлеска |
| 6 | [Fallen Pine Tree](https://www.fab.com/listings/18dbc9ec-bc39-496a-b54f-59d08c5853a1) | 1,1 × 3,58 × 0,94 | Поваленная сосна в завале |
| 7 | [Industrial Purification Plant Pump Metal Rusty 02](https://www.fab.com/listings/6456d7b7-977c-4bde-86b3-74943648df34) | 0,66 × 2,08 × 0,59 | Основной кандидат на оба насосных основания |
| 8 | [Industrial Purification Plant Pipe Metal Rusty 02](https://www.fab.com/listings/d5e49f3e-a0d7-4a28-8aba-bee87ff9dcaf) | 1,32 × 1,84 × 0,78 | Узел труб рядом с насосом |
| 9 | [Industrial Purification Plant Valve Metal Rusty 04](https://www.fab.com/listings/12f36b6b-a3d1-4aa9-aa39-769a9038448a) | 0,89 × 1,11 × 0,85 | Крупный вентиль на магистрали |
| 10 | [Industrial Purification Plant Console Metal Rusty 02](https://www.fab.com/listings/3e6602be-db92-4e75-a1be-76284d210acb) | 0,7 × 2,23 × 0,36 | Пульт в операторской |

## 2. Лес, берег и руины

| № | Модель Quixel Megascans на Fab | Габариты, м | Применение |
|---|---|---|---|
| 11 | [Forest Nordic Rock Mossy Stone Small 02](https://www.fab.com/listings/54fb3182-6b1e-4b7d-945d-61102114c22d) | 1,06 × 1,21 × 0,68 | Вариант камня для чередования с № 1 |
| 12 | [Forest Nordic Rock Boulder Stone Medium 02](https://www.fab.com/listings/aff86ea1-6c5b-473e-abab-0f5725b7ad5e) | 3,5 × 9,53 × 1,04 | Длинная каменная гряда между витками |
| 13 | [Tundra Nordic Rock Boulder Stone Small](https://www.fab.com/listings/ae0ec0aa-6add-4c0b-83de-1adc46c44462) | 0,17 × 0,31 × 0,07 | Мелкий камень у реки |
| 14 | [Bog Bilberry](https://www.fab.com/listings/3b23a3ad-6d00-4355-86c8-e9f0c8622f39) | — | Голубика в сырой низине |
| 15 | [Dead Shrubs](https://www.fab.com/listings/d8fbec55-5d03-41ba-bce3-1c7ee42512a4) | — | Сухие кусты у руин |
| 16 | [Forest American Tree Stump Wood Medium 01](https://www.fab.com/listings/896d8b1f-6362-4e19-8ead-5c6d28d79b14) | 0,6 × 0,64 × 0,51 | Пень на опушке |
| 17 | [Fallen Pine Branches](https://www.fab.com/listings/0bce5364-71f2-4539-b7ea-faa0870e8d97) | 3,21 × 4,19 × 0,63 | Ветки вокруг поваленной сосны |
| 18 | [Urban Ruin Wall Concrete M 04](https://www.fab.com/listings/7916bd52-a359-4d0b-8e6f-dad1d2af2fb8) | 0,69 × 2,91 × 1,01 | Сломанная бетонная стена у площадки |
| 19 | [Broken Wall](https://www.fab.com/listings/bc721d21-609c-4b43-b17e-0837ac4eeb83) | 1,38 × 2,44 × 0,95 | Угловой фрагмент в западных руинах |

## 3. Двор и оборудование

| № | Модель Quixel Megascans на Fab | Габариты, м | Применение |
|---|---|---|---|
| 20 | [Industrial Purification Plant Pump Metal Rusty 03](https://www.fab.com/listings/4cdc8786-a547-4665-8629-f888ec6d038d) | 0,74 × 1,05 × 0,58 | Более компактный вариант насоса, если № 7 не поместится |
| 21 | [Industrial Purification Plant Pipe Metal Rusty 03](https://www.fab.com/listings/138c9adf-1ec3-4d72-8018-f05867064257) | 1,87 × 3,5 × 1,34 | Крупный узел наружного трубопровода |
| 22 | [Industrial Purification Plant Valve Metal Rusty 01](https://www.fab.com/listings/5011d382-a947-4e44-add4-4465cfdfa4aa) | 0,17 × 0,25 × 0,09 | Небольшой вентиль для ответвления |
| 23 | [Industrial Purification Plant Switchbox Metal Rusty 02](https://www.fab.com/listings/0a49914b-4bb8-4d45-9e58-d9deebe76f0c) | 0,51 × 0,54 × 0,26 | Щиток на стену машинного зала |
| 24 | [Electrical Box](https://www.fab.com/listings/3ca67971-229f-4db2-90d6-3fa4e969e42c) | 0,34 × 0,48 × 1,78 | Высокий электрический шкаф |
| 25 | [Rusty Metal Barrel](https://www.fab.com/listings/c90d1663-33f0-43e6-bac2-5bb153c77bdd) | 0,58 × 0,58 × 0,87 | Ржавая бочка для пяти мест во дворе |
| 26 | [Wooden Pallet](https://www.fab.com/listings/6622c5d8-691b-4f1b-a29c-80c0e9d54af8) | 1,18 × 1,24 × 0,14 | Поддон для складской зоны |
| 27 | [Old Wooden Crate](https://www.fab.com/listings/25fcaec7-bcfe-4c8d-801e-df004ae2c958) | 0,51 × 0,94 × 0,46 | Грузовой ящик у навеса |

## Что пока оставить из блокаута

Для взрослых елей 5–12 м, фургона и двух резервуаров подходящие полные модели Megascans с glTF не подтвердились. Пни, стволы и атласы не заменяют живое дерево. Насосы и трубы проверить по месту в Blender, у отдельных сканов соединения могут не совпасть. Для игровых вентилей сохранить независимое вращение маховиков.

## Приложение — материалы поверхностей из прежней подборки

Эти позиции не входят в число моделей. Для них выбрать набор текстур 2K.

| № | Страница на Fab | Тип | Где применить |
|---|---|---|---|
| T1 | [Forest Path](https://www.fab.com/listings/336b9b16-84f8-4691-89d4-2e94a74ee17f) | Карты | Основное полотно шириной 3,6 м. Скан 2 × 4 м, края смешать с грунтом. |
| T2 | [Patchy Grass on Soil](https://www.fab.com/listings/6edf2d03-1f16-4860-8115-f61b34822017) | Карты | Проплешины травы на открытых склонах, обочины. |
| T3 | [Forest Floor](https://www.fab.com/listings/bd4d9c76-4ad1-4716-83cf-2920c75821af) | Карты | Хвоя и лесная подстилка под деревьями. Скан 3 × 3 м. |
| T4 | [Slate Rock](https://www.fab.com/listings/fef0b97f-3bfe-434c-8952-1cb3749c0f45) | Карты | Сланец на срезах склона и существующих камнях. Скан 2 × 2 м. |
| T5 | [Cracked Concrete Floor](https://www.fab.com/listings/30dd9b46-3eeb-4dec-a4eb-883f0a05429f) | Карты | Площадки A и B, плиты двора, подпорные стенки, фундаменты. |
| T6 | [Damaged Brick Wall Plaster](https://www.fab.com/listings/62579cbe-2670-4050-bd3b-4caf8a376a59) | Карты | Осыпающаяся штукатурка и кирпич на фасадах и в руинах. Скан 1 × 1 м, избегать заметных повторов. |
| T7 | [Rusty Painted Metal Sheet](https://www.fab.com/listings/c1918354-da73-4eb2-9db6-059e96d83870) | Карты | Резервуары, двери, ворота и навес. На ограде использовать отдельные фрагменты без швов листа. |
| T8 | [Old Tiles](https://www.fab.com/listings/926fec60-80c8-484b-8337-7a9dd127f398) | Карты | Плитка машинного зала. Сохранить существующие лотки и основания. |
| T9 | [River Cobblestone](https://www.fab.com/listings/b2a51ce2-0371-406a-accd-9e5310729d7a) | Карты | Каменистая кромка реки. Скан 2 × 2 м. |

## Как проверять в Godot

1. На одном повороте подъёма совместить дорогу, траву, подстилку, скалу, ели и подлесок. Проверить с [игровой камеры](level.gd) при размере 15 снаружи и 9 внутри. Сравнить с [подъёмом](../level_pipeline/output/godot_previews/03_ascent.png), [двором](../level_pipeline/output/godot_previews/06_yard.png) и [залом](../level_pipeline/output/godot_previews/07_hall.png).
2. Для строк «Карты» брать Texture Set. Начать с Base Color, Normal и Roughness в 2K, для мелких объектов попробовать 1K. Проверить направление нормалей и каналы упакованных карт. Для моделей предпочесть GLB с текстурами либо FBX с отдельными картами.
3. Ни в одном из 25 GLB нет TEXCOORD_0. [Шейдер земли](ground.gdshader) читает цвет вершин. Для грунта подготовить маски из генератора и наложение в мировых координатах, на крутых склонах использовать трипланарную проекцию. Для стен и металла нужна проекция по граням или UV в Blender.
4. При замене деревьев обновить скрытие крон Fir перед героем. Сохранить раздельное скрытие крыши, фасадов и дверей, проверить проходы и [коллизии](physics.gd). Новые модели подключать вне generated, поскольку повторный экспорт перезаписывает эту папку.

