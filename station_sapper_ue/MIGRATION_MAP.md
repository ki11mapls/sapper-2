# Карта переноса насосной

Эталон — коммит 2d535f6, сцена station_sapper/game.tscn, режим balanced. Корневая сцена blockout3d/main.tscn, старое задание survey.tscn и style_lab не входят в игровой маршрут. README описывает упрощённый финал. В коде свободного подъёма победа требует разговора с оператором и доклада. Обязательной разметки пути нет.

| Godot | UE 5.9 | Покрытие |
|---|---|---|
| game.tscn, level.tscn, generated/*.glb, StationArt.glb | Valley.umap, Tools/export.gd, create_map.py | 2 676 исходных узлов в манифесте. Объединение по веткам и материалам, иерархия не редактируется пообъектно |
| level.gd, physics.gd, markers.tscn | Landscape.cpp, CollisionWatershed, CollisionOutcrops, CollisionMains | 14 маркеров, 245 простых форм и три поверхности. Цилиндры приближены капсулами |
| megascans.gd, ground.gdshader, patina.gdshader, understory.gdshader | Environment/M_Landscape_Master, MI_Valley_Landscape, Surfaces, Foliage | 14 257 экземпляров, 18 типов Foliage. Вода отдельным мешем |
| evening.gd, WorldEnvironment | Light, SkyAtmosphere, ExponentialHeightFog, PostProcessVolume | Три варианта для сравнения. Старые A/B/C не воспроизведены буквально |
| sapper/player.gd, core/player.gd, motion.res, stride.res | BP_Walker, AStationWalker, Enhanced Input, Sapper | Капсула 64 × 180 см, idle, walk, run. StationPose.cpp добавляет дыхание, взгляд, поворот ног, IK рук, работу с инструментами и флагом |
| level.follow, view_menu.gd, dialogue/staging.gd | CameraTick и InputTick | Ортографическая и перспективная камеры, приближение, сохранение, скрытие крыши, вступление и оператор. Частично |
| free.gd, free.json, core/main.gd, hazard_session.gd | MissionTick, Checkpoint, Retry, Data/world.json | 7 этапов, необязательные промежуточные точки, игровой проигрыш. Размещение зафиксировано для balanced |
| cat_tool.gd, cat_finds.gd, kit.gd, FieldKit.glb | Equipment.cpp, Kit* | Заряд, полёт, проверка препятствия, три ввода, возврат, видимые объекты, флаги, условный сигнал. Частично |
| dialogue/manager.gd, station.gd, station.json, signal_puzzle.gd | Story.cpp, Data/station.json, StationPanel.cpp | 12 диалогов, 136 реплик, выбор, гармоники, доклад. Очередь и постановка упрощены |
| free_hud.gd, dialogue/presenter.gd, case.gd | UStationPanel | UMG, Slate, модель orion.scn в Orion, SceneCapture2D, три страницы, ползунки, история и выбор ответов |
| audio/kit.gd, ground.gd, clips | StationAudio.cpp, Audio/* и steps.bin | 57 WAV, 3 акцента из .res и 4 фоновых слоя OGG. Шаги по 6 типам поверхности с сеткой 0,5 м |
| dialogue/staging.gd | StageDirection.cpp, Bench*, Roadster, Boards, signs.json | Повороты головы и корпуса, рука, реакции, велосипед и таблички |
| verify_free.gd, verify_cat.gd, verify_view.gd | RouteTest.cpp, StationReview, Tools/verify.py | Регрессия двух путей, проверка ассетов и съёмка. Не заменяет ручное прохождение |

В old_pumping_station/asset_handoff/README.md перечислены архивы Fab и road.zip. Архивы оставлены целыми. Для экспорта взяты рабочие материалы активной сцены, включая ресурсы из станционного megascans и созданные во время запуска объекты. При распространении проверить права на исходные ассеты. Ветки старых прототипов не подмешивались.
