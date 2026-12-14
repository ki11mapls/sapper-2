extends RefCounted

const SAMPLES := 320
var max_amp := 4
var max_freq := 5
var threshold := 85.0
var waves := []
var target := PackedFloat32Array()
var result := PackedFloat32Array()
var peak := .48
var score := 0.0

func reset(solution := [[3,2,1],[2,3,-1]]) -> void:
	max_amp=maxi(1,max_amp)
	max_freq=maxi(1,max_freq)
	threshold=clampf(threshold,0,100)
	var legal=[]
	# Each slider mixes one harmonic. A signed level covers both polarities.
	var bands=[]
	waves.clear()
	for i in clampi(solution.size(),2,3):
		var source=solution[i] if i<solution.size() else [1,1,1]
		var freq=clampi(source[1],1,max_freq)
		legal.append([clampf(source[0],0,max_amp),freq,-1 if source[2]<0 else 1])
		bands.append(freq)
	target=sample(legal)
	for freq in range(1,max_freq+1):
		if bands.size()>=3:break
		if not bands.has(freq):bands.append(freq)
	bands.sort()
	for i in bands.size():
		waves.append([max_amp*[.35,.30,-.125][i],bands[i],1])
	update()

func sample(sources: Array) -> PackedFloat32Array:
	var points := PackedFloat32Array()
	for i in SAMPLES:
		var y := 0.0
		for w in sources:
			y += w[2]*w[0]*sin(TAU*w[1]*i/SAMPLES)
		points.append(y/(max_amp*3.))
	return points

func tune(i: int, fraction: float) -> void:
	waves[i][0]=max_amp*(clampf(fraction,0.,1.)*2.-1.)
	update()

func matched() -> bool:
	return score>=threshold

func update() -> void:
	result = sample(waves)
	var error := 0.0
	peak=.48
	var energy := 0.0
	for i in SAMPLES:
		peak=maxf(peak,maxf(absf(result[i]),absf(target[i])))
		energy+=target[i]*target[i]
		error += pow(result[i]-target[i],2)
	# Compare RMS deviation with the reference, so silence can't win.
	score=100.*maxf(0.,1.-sqrt(error/maxf(energy,.000001)))
