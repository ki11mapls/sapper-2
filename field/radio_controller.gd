class_name RadioController
extends Node

signal message_received(id: String)
const FIRST="Крот, это Север. Приём.\n\nНам нужно попасть к старой насосной станции. Прямой дороги больше нет. Район затоплен, сведений об обстановке почти никаких.\n\nОбозначь проход от южной окраины леса до станции. Когда закончишь, возвращайся.\n\nСвязь нестабильная. Повтори приём."
const ENDING="Крот, Север на связи. Журнал получили. Люди выйдут по твоей линии с рассветом. В насосной ещё оставалась сухая бумага… Значит, кто-то был там недавно. Отдыхай. Конец связи."
var state: WorldState
var powered=false
var channel=0
var volume=0.6
var quality=0.0
var receiving=false
var message=""
var message_id="first"
var visible_text=""
var cursor=0.0
var time=0.0

func listen(id: String = "first") -> bool:
	if not powered or channel!=1: return false
	message_id=id
	message=FIRST if id=="first" else ENDING
	if id=="ending" and not state.data.report.is_empty():
		message+="\n\nПолевой журнал: отметок — %d; ошибок — %d. Катушка: израсходовано %d условных делений." % [int(state.data.report.get("flags",0)),int(state.data.report.get("mistakes",0)),int(state.data.report.get("cord_used",0))]
	cursor=0
	visible_text=""
	receiving=true
	return true

func archive() -> String:
	var text=""
	for id in state.data.messages:
		text+=(FIRST if id=="first" else ENDING)+"\n\n"
	return text if text!="" else "Записей пока нет."

func _process(delta: float) -> void:
	time+=delta
	quality=clampf((0.72+sin(time*2.3)*0.12+sin(time*9.7)*0.08) if powered and channel==1 else 0.1,0,1)
	if not powered or channel!=1 or not receiving: return
	cursor+=delta*(30 if quality>0.6 else 13)
	visible_text=message.substr(0,int(cursor))
	if int(cursor)>=message.length():
		receiving=false
		if not message_id in state.data.messages: state.data.messages.append(message_id)
		if message_id=="first" and state.data.mission=="unassigned": state.data.mission="assigned"
		if message_id=="ending": state.data.tutorial["ending_heard"]=true
		state.save()
		message_received.emit(message_id)
