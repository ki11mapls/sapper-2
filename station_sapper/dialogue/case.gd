extends RefCounted

var img=Image.create_empty(1000,590,false,Image.FORMAT_RGBA8)
var rng=RandomNumberGenerator.new()

func plate(x,y,w,h,r,color):
	for i in h:
		var dy=maxi(0,maxi(r-i,i-h+r))
		var inset=r-roundi(sqrt(r*r-dy*dy))
		img.fill_rect(Rect2i(x+inset,y+i,w-inset*2,1),Color(color))

func bevel(x,y,w,h,r,fill):
	plate(x-3,y-3,w+6,h+10,r+3,"151510")
	plate(x,y,w,h,r,"8a8167")
	plate(x,y+3,w,h-3,r,"28271e")
	plate(x+3,y+4,w-6,h-10,r-2,fill)

func texture():
	rng.seed=417
	bevel(32,34,939,550,34,"1e1e17")
	bevel(82,6,165,49,14,"333127")
	bevel(759,5,157,49,13,"3e392d")
	bevel(5,171,66,156,15,"24241e")
	bevel(23,23,954,545,29,"464638")
	bevel(155,15,726,554,26,"494938")
	plate(164,34,704,509,44,"888064")
	plate(164,31,704,509,44,"242118")
	plate(171,39,690,493,38,"111510")
	plate(177,46,678,479,32,"1b211a")
	for i in 16:
		plate(46,156+i*21,96,15,6,"78725d")
		plate(46,155+i*21,96,13,6,"13120f")
	for x in [50,949]:
		for y in [55,535]:
			bevel(x-13,y-13,26,26,13,"37352d")
			img.fill_rect(Rect2i(x-8,y-2,16,4),Color("0a0907"))
			img.fill_rect(Rect2i(x-2,y-8,4,16),Color("0a0907"))
	for i in 3:
		var y=192+i*134
		var r=39 if i<2 else 31
		bevel(936-r,y-r,r*2,r*2,r,"24231c")
		for j in 36:
			var v=Vector2.from_angle(j*TAU/36)*r
			plate(932+roundi(v.x),y-4+roundi(v.y),8,8,4,"191913")
		bevel(942-r,y-r+3,r*2-12,r*2-12,r-6,"302f28")
		img.fill_rect(Rect2i(928,y-r+8,15,r*2-26),Color("171610"))
	var noise=FastNoiseLite.new()
	noise.frequency=.076
	for y in 590:
		for x in 1000:
			var c=img.get_pixel(x,y)
			if not c.a:continue
			var n=rng.randf_range(-.025,.025)
			if x>177 and x<855 and y>46 and y<525:
				n=n*.2+(.008 if y%3==0 else 0.0)
			else:
				var wear=noise.get_noise_2d(x,y)
				n+=wear*.055+.016-y*.00012
				var edge=minf(minf(abs(x-155),abs(x-881)),minf(abs(y-23),abs(y-558)))
				if c.r>.2 and wear>.25+minf(edge*.034,.28) and rng.randf()<.32:c=Color("8b7757")
			img.set_pixel(x,y,Color(c.r+n,c.g+n,c.b+n))
	return ImageTexture.create_from_image(img)
