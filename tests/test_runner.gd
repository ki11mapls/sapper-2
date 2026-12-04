extends SceneTree

var checks=0
var failures=0

func check(condition: bool, description: String) -> void:
	checks+=1
	if not condition:
		failures+=1
		printerr("FAIL: "+description)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	SaveManager.PATH="user://test_progress.json"
	var game=GameState.new()
	game.new_game()
	var grid=WorldGrid.new(Vector2i(8,8))
	grid.objects[grid.index(Vector2i(2,2))]=WorldGrid.ObjectType.DANGER
	grid.objects[grid.index(Vector2i(3,3))]=WorldGrid.ObjectType.BENIGN
	check(MeasurementSystem.evaluate(grid,Vector2i(2,2),"pulse")==[2],"3x3 sum")
	check(MeasurementSystem.evaluate(grid,Vector2i(2,2),"classify")==[1,1],"classifier split")
	check(MeasurementSystem.evaluate(grid,Vector2i(0,0),"distance")==[4],"Manhattan distance")
	check(MeasurementSystem.evaluate(grid,Vector2i(0,0),"pulse")==[0],"boundary clipping")
	var scans=MeasurementSystem.new()
	scans.measure(grid,Vector2i(2,2),"pulse")
	grid.deactivate(Vector2i(2,2))
	scans.refresh(grid)
	check(scans.records[0].values==[1],"measurement refresh after removal")
	check(grid.objects[grid.index(Vector2i(2,2))]==2,"truth separate from survey")
	grid.deactivate(Vector2i(3,3))
	check(MeasurementSystem.evaluate(grid,Vector2i.ZERO,"distance")==[-1],"empty distance sentinel")
	var gear=EquipmentSystem.new(game)
	check(gear.use("pulse"),"starter usable")
	check(not gear.use("pulse"),"cooldown enforced")
	gear.tick(1)
	check(gear.use("pulse"),"cooldown recovery")
	check(not gear.use("distance"),"unowned blocked")
	check(InventorySystem.buy(game,"distance",200),"purchase")
	check(game.progress.credits==300,"purchase balance")
	check(not InventorySystem.buy(game,"distance",200),"duplicate blocked")
	check(not InventorySystem.buy(game,"classify",350),"unaffordable blocked")
	game.found_benign=2
	game.contract_id="clearance"
	EconomySystem.settle(game,true)
	check(game.progress.credits==680,"reward + benign bonus")
	var loaded=GameState.new()
	check(loaded.progress.credits==680 and "distance" in loaded.progress.owned and loaded.progress.completed==1,"save roundtrip")
	game.progress.credits=12
	EconomySystem.settle(game,false)
	check(game.progress.credits==0,"failure floor")
	gear.refill(true)
	check(gear.charge.pulse==320,"free recovery avoids economy lock")
	for map_seed in range(100):
		var a=AnomalyGenerator.create(map_seed,game.config.generation)
		var b=AnomalyGenerator.create(map_seed,game.config.generation)
		check(a.objects==b.objects and a.terrain==b.terrain,"deterministic seed %d"%map_seed)
		check(a.objects.count(2)==22 and a.objects.count(1)==14,"counts %d"%map_seed)
		check(a.reachable(a.spawn,a.goal,true),"safe route %d"%map_seed)
		check(a.reachable(a.spawn,a.sector.position-Vector2i(1,0),true),"safe sector approach %d"%map_seed)
		check(ContractManager.remaining(a)==8,"sector threats %d"%map_seed)
		var valid=true
		for y in range(a.size.y):
			for x in range(a.size.x):
				var p=Vector2i(x,y)
				if a.active(p)!=0 and (not a.walkable(p) or (p-a.spawn).length()<=5): valid=false
		check(valid,"no blocked/start anomalies %d"%map_seed)
		var route={}
		for y in range(8,41): route[Vector2i(5,y)]=true
		for x in range(5,39): route[Vector2i(x,8)]=true
		check(ContractManager.validate_route(a,route),"valid corridor %d"%map_seed)
		route.erase(Vector2i(5,20))
		check(not ContractManager.validate_route(a,route),"disconnected route rejected %d"%map_seed)
		check(solve_sector(a),"sector deducible from M01 only %d"%map_seed)
	# Damage, neutralizer resources, no rewards for failure.
	grid=WorldGrid.new(Vector2i(8,8))
	grid.objects[0]=2
	game.health=100
	check(AnomalySystem.enter(grid,game,Vector2i.ZERO) and game.health==66,"nonfatal first error")
	check(not AnomalySystem.enter(grid,game,Vector2i.ZERO),"event cannot retrigger")
	grid.objects[1]=1
	game.modules=1
	AnomalySystem.neutralize(grid,game,Vector2i(1,0))
	check(game.modules==0 and grid.active(Vector2i(1,0))==0,"module consumption / benign removal")
	AnomalySystem.neutralize(grid,game,Vector2i(2,0))
	check(grid.survey[2]==0,"empty modules prohibit interaction")
	var danger_grid=WorldGrid.new()
	var route={}
	for y in range(8,41): route[Vector2i(5,y)]=true
	for x in range(5,39): route[Vector2i(x,8)]=true
	danger_grid.objects[danger_grid.index(Vector2i(5,20))]=2
	check(not ContractManager.validate_route(danger_grid,route),"unsafe corridor rejected")
	danger_grid.objects.fill(0)
	route[Vector2i(20,20)]=true
	check(not ContractManager.validate_route(danger_grid,route),"disconnected extra route rejected")
	print("TESTS: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

# Gaussian elimination uses only legal 3x3 readings and the disclosed empty border.
# This certificate proves that the starter equipment suffices without guessing.
func solve_sector(grid: WorldGrid) -> bool:
	var n=grid.sector.size.x
	var count=n*n
	var matrix: Array=[]
	for i in range(count):
		var cell=grid.sector.position+Vector2i(i%n,i/n)
		var row: Array=[]
		for j in range(count):
			var other=grid.sector.position+Vector2i(j%n,j/n)
			row.append(1.0 if absi(cell.x-other.x)<=1 and absi(cell.y-other.y)<=1 else 0.0)
		row.append(float(MeasurementSystem.evaluate(grid,cell,"pulse")[0]))
		matrix.append(row)
	for col in range(count):
		var pivot=col
		while pivot<count and absf(matrix[pivot][col])<0.00001: pivot+=1
		if pivot==count: return false
		var swap=matrix[col]
		matrix[col]=matrix[pivot]
		matrix[pivot]=swap
		var coefficient: float=matrix[col][col]
		for j in range(col,count+1): matrix[col][j]/=coefficient
		for i in range(count):
			if i==col: continue
			var factor: float=matrix[i][col]
			for j in range(col,count+1): matrix[i][j]-=matrix[col][j]*factor
	for i in range(count):
		var cell=grid.sector.position+Vector2i(i%n,i/n)
		if roundi(matrix[i][count])!=int(grid.active(cell)!=0): return false
	return true
