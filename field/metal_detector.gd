class_name MetalDetector
extends Node

signal signal_changed(reading: Dictionary)
var state: WorldState
var objects: Array[Dictionary]=[]
var coil=Vector2.ZERO
var clock=0.0
var strength=0.0
var needle=0.0
var envelope=0.0
var profile="steady"
var paused=false
var powered=false
var interference=0.0

func _process(delta: float) -> void:
	if state==null or paused: return
	clock+=delta
	interference=maxf(0,interference-delta)
	powered=bool(state.data.detector_power) and float(state.data.battery)>0
	var reading=FieldAnomalies.signal_at(objects,coil,clock,float(state.config.detector.reach))
	var desired=float(reading.strength) if powered else 0.0
	strength=lerpf(strength,desired,1-exp(-delta*float(state.config.detector.response)))
	envelope=float(reading.envelope)
	profile=reading.profile
	needle=lerpf(needle,strength*(0.25+0.75*envelope),1-exp(-delta*12))
	if powered:
		state.data.battery=maxf(0,float(state.data.battery)-delta/(float(state.config.detector.battery_seconds)*float(state.data.battery_multiplier)))
	signal_changed.emit({"strength":strength,"needle":needle,"profile":profile,"envelope":envelope,"powered":powered})
