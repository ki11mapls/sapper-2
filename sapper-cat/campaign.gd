extends Node

const SAVE_PATH := "user://campaign.cfg"
const ORDERS := [
	["Первый выезд", "Учебный участок. Освойте бросок кошки и зачистите лес.", 4],
	["Лесной маршрут", "Проверьте обе тропы и лес между ними. Обезвредьте все растяжки.", 5],
	["Дальний рубеж", "Обследуйте участок повышенной сложности. Проверяйте подходы между деревьями.", 7],
	["Последний обход", "Зачистите весь участок и вернитесь с докладом. Это последняя задача главы.", 8],
]

var stage := 0
var side_reports := 0
var order := -1
var vehicle := -1
var report := {}


func _ready() -> void:
	var save := ConfigFile.new()
	if save.load(SAVE_PATH) == OK:
		stage = clampi(int(save.get_value("campaign", "stage", 0)), 0, ORDERS.size())
		side_reports = maxi(0, int(save.get_value("campaign", "side_reports", 0)))
		var saved_order := int(save.get_value("campaign", "order", -1))
		if saved_order == stage and stage < ORDERS.size() or saved_order in [4, 5] and stage > 0:
			order = saved_order
		var saved_report: Variant = save.get_value("campaign", "report", {})
		if order >= 0 and saved_report is Dictionary and saved_report.has_all(["success", "cleared", "total"]):
			report = saved_report


func assigned_vehicle() -> int:
	return 1 if order == 4 else 2


func order_title() -> String:
	if order == 4:
		return "Дополнительный обход"
	if order == 5:
		return "Повторная тренировка"
	return ORDERS[order][0] if order >= 0 else "Нет активного приказа"


func trap_count() -> int:
	return 6 if order == 4 else (4 if order == 5 else int(ORDERS[order][2]))


func accept_report() -> String:
	var success: bool = report.get("success", false)
	var message := "Задание не выполнено. Приказ остаётся в силе. Можно выехать повторно."
	if success:
		if order == stage and stage < ORDERS.size():
			stage += 1
		elif order == 4:
			side_reports += 1
		order = -1
		message = "Доклад принят. Следующий приказ можно получить у командира."
		if stage == ORDERS.size():
			message = "Доклад принят. Сюжетная глава завершена. У командира можно выбрать повторное разминирование."
	report.clear()
	vehicle = -1
	if save_progress() != OK:
		message += " Не удалось записать прогресс на диск."
	return message


func save_progress() -> Error:
	var save := ConfigFile.new()
	save.set_value("campaign", "stage", stage)
	save.set_value("campaign", "side_reports", side_reports)
	save.set_value("campaign", "order", order)
	save.set_value("campaign", "report", report)
	return save.save(SAVE_PATH)
