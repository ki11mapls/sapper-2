# Prototype Audio Kit v0.1 · источники и титры

Файлы находятся в `clips/`. Цифры в диапазоне соответствуют исходникам в указанном порядке. Дата отбора 14 декабря 2026 года. Все записи адаптированы для проекта. Применены перевод в моно 32 кГц, обрезка, фильтрация, огибающие и выравнивание уровня. Для составных эффектов изменены скорость, баланс и задержки слоёв. Исходные авторы не связаны с проектом.

## Условия

- [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) позволяет копирование, изменение и коммерческое использование без обязательного указания автора.
- Для [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) и [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) при распространении сохраните имена авторов, ссылки на работы и лицензии, отметку об изменениях. Коммерческое использование и переработка разрешены. Не вводите дополнительные ограничения на эти материалы. Включите эти титры в поставку игры отдельно от PCK.
- Для записей Freesound ниже указаны и лицензия конкретного каталога в архиве, и лицензия на странице исходного звука. Для гравия сохранены также сведения о сборнике. Для двух синтезированных дорожек внешние записи не использовались.

## Библиотеки

| Код | Автор и ссылка | Условия |
|---|---|---|
| F | Fantozzi, публикация qubodup · [Fantozzi's Footsteps](https://opengameart.org/content/fantozzis-footsteps-grasssand-stone) | CC0 |
| D | TinyWorlds · [Different steps](https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud) | CC0 |
| S | congusbongus · [Footsteps on different surfaces](https://opengameart.org/content/footsteps-on-different-surfaces), footsteps_0.zip | Сборник CC BY 3.0. Сведения из license.txt по папкам ниже |
| G | swuing · [footstep-grass.wav](https://freesound.org/people/swuing/sounds/38874/) | S/grass CC BY 3.0, Freesound CC BY 4.0 |
| W | EminYILDIRIM · [Water Footsteps](https://freesound.org/people/EminYILDIRIM/sounds/608663/) и swuing · [footstep-concrete.wav](https://freesound.org/people/swuing/sounds/38873/) | S/water CC BY 3.0, оба оригинала на Freesound CC BY 4.0 |
| V | Ali_6868 · [Gravel Footsteps](https://freesound.org/people/Ali_6868/packs/21608/) | S/gravel CC0 по license.txt |
| K | Kenney.nl · [50 RPG sound effects](https://opengameart.org/content/50-rpg-sound-effects), каталог OGG | CC0 |
| I | Kenney.nl · [Interface Sounds](https://opengameart.org/content/interface-sounds) | CC0 |
| M | rubberduck · [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx) | CC0 |
| A | artisticdude · [Swishes Sound Pack](https://opengameart.org/content/swishes-sound-pack) | CC0 |
| C | themightyglider · [Iron Door](https://opengameart.org/content/iron-door), из [open the iron door.wav](https://freesound.org/people/forseti1121/sounds/319324/) автора forseti1121 | CC0 |
| R | bretbernhoft · [Frequency Static Sound Effects](https://opengameart.org/content/frequency-static-sound-effects) | CC0 |
| X | Spring Spring · [Mechanical Explosion](https://opengameart.org/content/mechanical-explosion) | CC0 |
| P | Thimras · [Park ambiences](https://opengameart.org/content/park-ambiences) | CC0 |

## Соответствие файлов

| Файлы | Исходники и изменения |
|---|---|
| grass0–4.wav | S + G, grass/0–4.ogg |
| water0–4.wav | S + W, water/0–4.ogg |
| gravel0–4.wav | S + V, gravel/0–4.ogg |
| dirt0–4.wav | F, Fantozzi-Sand L1, R1, L2, R2, L3.flac, скорость 92%, затем выделение одного контакта, растяжение на 12% и приглушение высоких частот |
| concrete0–4.wav | F, Fantozzi-Stone L1, R1, L2, R2, L3.flac, скорость 92% |
| mud0–4.wav | Те же пять слоёв Sand из F и D mud02.ogg с разными смещениями и скоростью 80–112%, затем сокращение хвоста, растяжение на 12% и приглушение высоких частот |
| gear0–2.wav | K cloth1, 2, 3 и beltHandle1, 2, 1 |
| flag0–2.wav | K cloth1–3, M wood_hit_01–03 и S + V gravel/5–7.ogg |
| swing0–1.wav | A swish-1, 2 и K clothBelt, clothBelt2 |
| throw0–1.wav | A swish-1, 2 и M keys_02, 03 |
| land0–1.wav | M metal_falling_01, 02 и S + V gravel/7, 8.ogg |
| rope0–1.wav | K clothBelt, clothBelt2 и cloth2, 3 |
| tug0–1.wav | K clothBelt, clothBelt2 и creak1, 2 |
| click0–1.wav | I switch_001, 002, замедление и ограничение полосы |
| static0–1.wav | R static1.wav, по 320 мс с 1-й и 2-й секунды |
| bubble0–1.wav | K cloth2, 3, короткий мягкий фрагмент |
| creak0–1.wav | C iron_door_0.ogg, скорости 67% и 82% |
| blast.wav | X mechanical_explosion.wav, понижение тона, низкочастотные отражения через 340, 610 и 900 мс |
| hook_blast.wav | X, отдельная версия blast.wav для крюка, усилены атака и низкие частоты |
| detector.wav | Синтез проекта, 870 Гц со второй гармоникой и мягкой огибающей, 83 мс |
| wind.ogg | P park_ambience_wind.wav, первые 22 с, склейка 3 с |
| river.ogg | P park_ambience_river.wav, первые 33 с, склейка 3 с |
| reeds.ogg | D leaves01, leaves02.ogg, нерегулярные наложения и фильтрация, склейка 3 с |
| drone.ogg | Синтез проекта, шесть медленно меняющихся частичных тонов от 73 до 330 Гц, склейка 3 с |
