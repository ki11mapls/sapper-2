# BUSHWHACKER — Pixel Studio Workflow

## Локальная установка на компьютере Алексея — 5 декабря 2026

Установлен официальный Pixel Studio из https://github.com/alanfrigo/pixel-studio
в `build/tools/pixel-studio/`; подключение агента — через установленный навык
`.agents/skills/pixel-studio/SKILL.md` и локальный HTTP API.
Это локальный инструмент, а не установка карточки из каталога ChatGPT Plugins.

- Интерфейс: http://127.0.0.1:3000, API: http://127.0.0.1:3000/api/v1.
- Запуск после перезагрузки: `./tools/start-pixel-studio.ps1`.
- Node 24.17.0, отдельный Python 3.14.10 / Pillow 13.0.0, схема SQLite 6.
- Каталог и файлы: `build/tools/pixel-studio-data/`; логи процессов:
  `build/tools/pixel-studio-runtime/`. Системный Python не менялся.
- Проверено: интерфейс HTTP 200, `health.ok=true`, `python.ok=true`,
  `worker.online=true`. Реальные генерации и платные вызовы не выполнялись.
- Доступ только через loopback; общая папка `build/` исключена из Git и
  содержит `.gdignore`, чтобы Godot не импортировал Node-зависимости.

Ниже сохранена история предыдущей установки и художественных исследований.


Проверено 4 декабря 2026 (Asia/Vladivostok).
Скилл: `.agents/skills/pixel-studio/SKILL.md`, основной справочник `references/core.md`.
Сервер: http://127.0.0.1:3000/api/v1. Установка: `C:\Users\Admin\pixel-studio`.
Изменения проектов, планов, заданий и экспорта выполняются через API.

После команды пользователя «генерируй» выполнен основной комплект Art Sandbox 02:
11 generation jobs codex-local, по одной отправке, 11 generation units по учёту API.
Необязательный composition preview не запускался. Все новые ревизии — candidate;
основная игра не менялась. Полный аудит и файлы: `art/production/sandbox_02/run_001/`.
Сборка и галерея находятся в отдельных generated.tscn/asset_gallery.tscn в tests/art_sandbox_02.
Ниже — исторические отчёты предыдущих этапов, где генерации ещё ожидали согласования.

Art Sandbox 02: `ART_SANDBOX_02.md`. Четыре размера персонажа получены локально
из raw через make_thumbnail + compose_layers; новые генерации не запускались.
Подготовлены 11 API-preview окружения и отдельный необязательный композиционный
preview. Палитра guided, без фиксированного бюджета цветов. Исправлена приписка
few colors в world/scenes компиляторах Pixel Studio; strict остаётся strict.
Никакие текущие значения масштаба/разрешений не утверждены. Старые рекомендации
16/24 цвета и scale=1 ниже относятся к предыдущему измерительному этапу.

Актуальное художественное направление изменено на top-down 3/4 без изометрии.
Активный стиль: `sty_a7ec0126bae64d1aa3595dc58dc6bb47`, projection=three_quarter,
cellSize=[32,32], tiltDeg=45 (условный параметр, ориентир — существующая сцена).
Последний этап: `art/production/direction_002/REVIEW.md`, отдельная сцена
`tests/art_review/review.tscn`, три локальных палитровых варианта и реальные
скриншоты Godot. Новых генераций на этом этапе нет. Старые брифы/preview с 90°
оставлены как история, использовать их для новых запусков нельзя.

Продолжение после подтверждения пользователя: одна реальная генерация выполнена,
статус candidate. Оригинал, обработка, масштабы и листы согласования находятся в
`art/production/reference_001/`; подробная оценка — `REVIEW.md` в этой папке.
Ниже сохранён отчёт первого инфраструктурного этапа, когда реальных запусков ещё не было.

## Итоги проверки инфраструктуры

- `health.ok=true`, worker online; SQLite schema 6/6.
- Python 3.14.3, Pillow 13.0.0, pipeline 0.1.0, protocol 1.
- Изначально список проектов пуст. Создан BUSHWHACKER.
- Project ID: `prj_ca49dbf625224f68b35ecbb66fb266b3`.
- Style ID: `sty_93ba28c53eef4da29423e3bde8238ebb`.
- Стиль: top_down, tiltDeg=0, tile 32×32, character 48×48,
  logical resolution 640×360, guided palette, binary alpha.
- `simulated`: доступен; text_to_image, alpha_output, seed.
- `codex-local` / Codex ChatGPT Plus: доступен (`unavailable=null`);
  codex_cli, text_to_image, image_references, alpha_output, до 5 референсов.
  Доступность API не доказывает успешность реального image generation.
- Профили экспорта: portable-v1, tiled-v1, godot-v1, unity-v1, aseprite-v1, gif-v1.
  Godot поддерживает character/base и clip; протестирован godot-v1.
- Настройки провайдеров и авторизации не менялись; платные API не подключались.

Первое обращение к localhost из песочницы было запрещено. Доступ через повышенные
права затем разрешён. Начальная автоматическая проверка разрешения истекла
по тайм-ауту, повторная прошла. Не отключать loopback/origin-защиту сервера.

## Карта существующего Godot-проекта

`project.godot`: Godot 4.7 / GL Compatibility; название в конфигурации пока SAPPER.
Ребрендинг конфигурации не выполнялся. Точка входа `scenes/main.tscn` использует
`field/main.gd`; он создаёт `dugout.tscn` или `swamp_operation.tscn`.

`field/field_world.gd` рисует мир, использует `assets/field_atlas.png`,
тайлы 32×32 и декорации 64×64. Игрок — `scripts/player_controller.gd`:
движение/прицеливание, коллизия-круг radius=6, четыре направления,
по два кадра из `assets/atlas.png`. Текущий кадр 32×32 выводится со смещением
(-16,-25); инструменты частично рисуются примитивами.

`field/` содержит радио, детектор, взаимодействия, состояние миссии и UI;
`scripts/` — также прежние игровые системы; `data/` — данные;
`tests/` — проверки; `tools/` — служебные инструменты.
Старый атлас и работающие сцены не заменены. Переход на 48×48 потребует
согласованного pivot и адаптации визуального слоя после утверждения арта;
не переносить размер холста в коллизию автоматически.

## Пройденный Simulated smoke test

| Объект | ID / результат |
| --- | --- |
| Asset | `ast_961012e1a5764e4c95d6977142487d3e` |
| Название | `SMOKE_TEST_ONLY_sapper_48` |
| Generation job | `job_0bfce94de35e4dee8baefc1f70060f7a` |
| Revision | `rev_ab1666860d904137ac0c918254a50cb6` |
| Media file | `fil_b55023f7c4014de883c5fad41443e4d6` |
| Export | `exp_6d341e445a68483fba2a189fece0eebd` |
| Export job | `job_97348fffd72c4fafb6e6c14687943a61` |
| Финальные статусы | generation succeeded; export ready |

Первая обработка падала: `UnicodeEncodeError` в
`python/pixel_pipeline/protocol.py`, строка вывода JSON с `ensure_ascii=False`.
Windows stdout cp1251 не мог записать португальскую букву í из предупреждения.
Health проверял версию Python, поэтому не выявил ошибку до настоящей обработки.

Исправлена одна строка в установленном Pixel Studio: `ensure_ascii=True`.
JSON сохраняет те же Unicode-строки через escape-последовательности, но stdout
становится совместим с cp1251. Резервная копия исходника:
`art/production/stage1/protocol.py.before-fix.txt`.
Изменение не касается провайдера, авторизации или игровой логики.
API retry с `retryMayCharge=false` повторил только обработку сохранённого raw:
итого одна отправка Simulated, учётная стоимость 1 simulated generation.
Реальных генераций в этом этапе не было.

PNG проверен визуально и технически: RGBA 48×48, alpha {0,255},
729 видимых пикселей, 3 цвета, bbox [12,9,39,42], pivot (29,42).
Обработка identity, factor=1, lossless=true. Предупреждение guided palette:
729/729 пикселей вне палитры; цвета сохранены. Для тестовой заглушки ожидаемо.
Изображение — условная фигура; оно не является художественным эталоном.

Тестовая ревизия получила API-статус approved исключительно для проверки экспорта;
причина review явно запрещает считать её утверждённым игровым артом.
Не использовать её как approvedExample или референс настоящего персонажа.

ZIP: `art/production/stage1/simulated-godot-v1.zip`.
SHA-256: `16c331c9a5b9a4ef3e7b2366c89fbead3745af22ef91462809a4b5a52a94197a`.
Пакет содержит portable manifest/PNG и автономный Godot-проект с gallery,
Sprite2D-сценой, AtlasTexture и pivot. Пути ZIP проверены перед распаковкой.
`manifest.profile=portable-v1` описывает базовый manifest внутри godot-v1 пакета.

Изолированная копия интегрирована в игровой проект:
`assets/art_tests/pixel_studio/simulated_sapper_48.png` и `.tscn`.
В сцене адаптирован только путь res:// к PNG. Игровые сцены на неё не ссылаются.
`art/.gdignore` исключает производственные материалы и вложенный проект из импорта.

Godot 4.7.1 выполнил headless import в игровом проекте без ошибок.
`art/production/stage1/verify-import.gd` загрузил и создал сцену, проверил
текстуру 48×48, Nearest, revision ID, pivot (29,42) и offset (-29,-42):
`PIXEL_STUDIO_IMPORT_OK` в `godot-verify.log`.
Первый запуск автономного импорта столкнулся с ограничением AppData песочницы;
повторная проверка использовала APPDATA/LOCALAPPDATA внутри stage1/runtime
только для процесса проверки. Системные переменные пользователя не менялись.
Полный игровой прогон не проводился: механики не изменялись.

## Рабочий цикл производства

1. GET health; GET settings/providers?for=creation; GET projects/{id};
   GET projects/{id}/assets. Проверить worker и актуальный style revision.
2. Подготовить бриф с явной камерой, размером, прозрачностью, оборудованием и
   палитрой. Preview: POST projects/{id}/generation-plans.
3. Проверить destination, compiled prompt, sources, parts и estimate.
   Preview не отправляет генерацию. Не редактировать возвращённые plan/digest.
4. Для реального запуска получить подтверждение пользователя. Затем создать
   подходящий target asset и отправить точные plan и planDigest через jobs,
   с постоянным Idempotency-Key на один логический запуск.
5. Poll конкретный job с интервалом несколько секунд и ограничением времени;
   queued/running не означают успех. На failed/needs_attention изучить ошибку
   и retryMayCharge; не отправлять новый платный запрос автоматически.
6. На succeeded получить revision и normalized/view по files[].id, проверить
   technicalReport и визуальный результат. fileKey не равен media file ID.
7. Показать кандидат. Только после утверждения арта выполнить review approve
   с актуальным expectedActiveRevisionId, затем экспортировать revisionIds.
8. Для Godot выбрать godot-v1, дождаться ready, скачать ZIP, проверить hash,
   manifest и пути. Сохранить исходный пакет; перенести ресурсы в отдельную
   папку игры с корректировкой res:// путей и проверкой import/pivot/filter.
9. Подключать в рабочие сцены только после отдельного утверждения графики.

Скрипты setup/run-simulated предназначены для данного этапа и защищены от
случайного повторного запуска после сохранения результата.
`prepare-reference.ps1` делает только preview; скрипта автоматического запуска
реального провайдера не создано. Не запускать setup заново для обновления стиля.

## Готовность первого реального запуска

Бриф: `art/production/stage1/reference-brief.txt`.
Запрос: `reference-input.json`; ответ: `reference-preview.json` в той же папке.
Назначение: codex-local / Codex ChatGPT Plus / codex_cli; один кадр, один вариант,
character/base, 48×48, transparent=true, без референсов.
Digest: `9bb41686d87f7bbca3f0e6563223754c19df6cdb9d7f49b4d765037b145a64d1`.
Estimate: 1 generation / один ход Codex из квоты плана по описанию провайдера;
денежная стоимость не установлена. Профиль и авторизация оставлены как настроены.
При изменении стиля или брифа получить новый preview и проверить его перед запуском.

План: один кандидат S → визуальная приёмка и pivot → утверждение эталона →
остальные направления → idle/ходьба → снаряжение → утверждённый экспорт и интеграция.
Реальная генерация ожидает явного подтверждения пользователя.
