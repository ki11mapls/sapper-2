class_name EquipmentController
extends RefCounted

var selected=0
var expanded=false
const NAMES=["МД-01","Белые флажки","Красные флажки","Бумажная карта","Фонарь"]

func select(slot: int) -> void:
	selected=clampi(slot,0,4)
	expanded=false
