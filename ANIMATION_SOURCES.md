# Источники анимаций для station_sapper

## Quaternius — Universal Animation Library Standard

[Автор и описание](https://quaternius.com/packs/universalanimationlibrary.html) · [лицензия на itch.io](https://quaternius.itch.io/universal-animation-library) · [полученная версия glTF](https://github.com/J-Ponzo/gltf-universal-animation-library/tree/e24c23cf2a1323488a3faa226ea7ea21f644b73e)

Скачана бесплатная редакция от 10.06.2025 в представлении J-Ponzo. Автор Quaternius, в описании также указан Gonzalo Furnier. CC0 1.0 разрешает изменение и коммерческое применение. В [ual](animation_sources/ual/) лежат файлы AnimationLibrary_Godot_Standard.gltf и .bin, [лицензия](animation_sources/ual/LICENSE), описание и [превью](animation_sources/ual/Preview.png). Это одна общая библиотека. Манекен в игру не импортируется. Нет подтверждения, что эти движения сделаны методом motion capture.

Все десять клипов ниже получены в этом файле, импортированы в Blender и перенесены на FBX сапёра через промежуточные повороты в пространстве скелета. [Контрольные позы в Godot](animation_sources/review/candidates.jpg) идут в порядке таблицы.

| Action | Результат проверки и использования |
|---|---|
| Walk_Loop | Выбран короткий шаг. Перенесены таз и ноги, выровнена опора, цикл совмещён по фазе с руками текущей модели. Результат в station_sapper/sapper/stride.res |
| Walk_Formal_Loop | Похожий шаг, более жёсткая осанка. Отдельного выигрыша для персонажа с рюкзаком нет |
| Crouch_Fwd_Loop | Таз опускается примерно на 45 см. Слишком глубокое постоянное приседание |
| Jog_Fwd_Loop | Высокий подхват ног, заметная разница высоты таза на стыке цикла |
| Sprint_Loop | Большой вынос ног и наклон. Сохранили более спокойную основу из проекта |
| Idle_Loop | Положение рук после переноса менее нейтральное, чем в исходном idle |
| Idle_Talking_Loop | Широкая жестикуляция плохо сочетается с инструментом |
| Idle_Torch_Loop | Высокий односторонний хват, для низкого рабочего положения не подходит |
| PickUp_Table | Движение рассчитано на стол, заканчивается слишком высоко |
| Push_Loop | Упор вперёд и глубокий наклон противоречат движению назад при натяжении |

## Carnegie Mellon University Graphics Lab

[Архив и условия использования](https://mocap.cs.cmu.edu/) · [subject 34 и превью](https://github.com/Shriinivas/cmubvh/tree/3bc9c75c481ac6e622f3c378369b293d8de9be45/Sequence-030-034/34) · [условия конвертации, строки 171–184](animation_sources/cmu/READMEFIRST.txt#L171)

Данные CMU, конвертация MotionBuilder BVH Bruce Hahne, копия Shriinivas. Разрешено коммерческое использование, конвертер дополнительных ограничений не вводит. Сохранены [описания](animation_sources/cmu/README.md) и исходные ZIP с BVH, 120 кадров/с. Оба файла проверены в Blender по движению суставов.

| Запись | Результат |
|---|---|
| [34_01](animation_sources/cmu/34_01.zip), football throw and catch | Взяты кадры 389–424 движения снизу. Измерена кисть относительно плеча, исключено перемещение тела, длина руки приведена к 43 см. Вариант отклонён после проверки в игре из-за низкой позиции рук. В текущей версии используется собственная дуга броска от плеча |
| [34_02](animation_sources/cmu/34_02.zip), throw, catch, jump around | Выраженный подъём кистей и прыжки. Изучена траектория в Blender, не переносилась в игру |

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

## Исходные материалы проекта

В station_sapper/sapper/ сохранены sapper.fbx, карты материалов и motion.res. В FBX есть действие mixamo.com, в коде указано происхождение циклов Mixamo. Конкретные исходные карточки и документы предыдущего импорта в этой папке отсутствуют. Отдельно права на эти ранее добавленные ресурсы не подтверждались. Из motion.res берутся idle, руки walk и комбинация run/sprint. Новых моделей персонажа в сцене нет.

## Другие проверенные каталоги

- [Mixamo](https://www.mixamo.com/) — направления поиска Walking, Slow Jog, Breathing Idle, Throw. Для получения новых FBX нужен вход в Adobe и выбор клипа. Новые файлы и лицензии конкретных клипов не получены.
- [ActorCore](https://actorcore.reallusion.com/colo) — Normal Walk отображался платным. Не приобретался, не переносился. Для применения нужно выбрать формат и проверить лицензию покупки.
- [Rokoko Motion Library](https://support.rokoko.com/hc/en-us/articles/4410021302417-What-is-The-Motion-Library) — проверено описание каталога для поиска pull и throw. Открытого файла с подтверждёнными правами для этой задачи не получено. Для продолжения потребуется выбрать запись через Studio.
- [OpenGameArt](https://opengameart.org/) — выдача включала 2D-наборы, доступ к части каталога ограничен. Подходящий скелетный файл не использован.

Не загруженные позиции не считаются проверенными на персонаже. Платных покупок не было.
