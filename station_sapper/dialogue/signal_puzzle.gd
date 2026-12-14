extends RefCounted

const SAMPLES := 320
var max_amp := 4
var max_freq := 5
var threshold := 95.0
var waves := []
var target := PackedFloat32Array()
var result := PackedFloat32Array()
var score := 0.0

func reset(solution := [[3,2,1],[2,3,-1]]) -> void:
	max_amp=maxi(1,max_amp)
	max_freq=maxi(1,max_freq)
	threshold=clampf(threshold,0,100)
	var legal=[]
	waves.clear()
	for i in clampi(solution.size(),2,3):
		var source=solution[i] if i<solution.size() else [1,1,1]
		legal.append([clampi(source[0],0,max_amp),clampi(source[1],1,max_freq),-1 if source[2]<0 else 1])
		waves.append([legal[i][0],mini(i+1,max_freq),1])
	target = sample(legal)
	update()

func sample(sources: Array) -> PackedFloat32Array:
	var points := PackedFloat32Array()
	for i in SAMPLES:
		var y := 0.0
		for w in sources:
			y += w[2]*w[0]*sin(TAU*w[1]*i/SAMPLES)
		points.append(y/(max_amp*sources.size()))
	return points

func shift_frequency(i: int, step: int) -> void:
	var w = waves[i]
	w[1] = clampi(w[1]+step,1,max_freq)
	update()

func invert(i: int) -> void:
	waves[i][2] *= -1
	update()

func update() -> void:
	result = sample(waves)
	var error := 0.0
	for i in SAMPLES:
		error += pow(result[i]-target[i],2)
	score = 100.0*(1.0-sqrt(error/SAMPLES)) if error<SAMPLES else 0.0
