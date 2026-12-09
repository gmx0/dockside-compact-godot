extends Node2D

const INK := Color("#0c131c")
const PANEL := Color("#16232e")
const GRID := Color("#203340")
const LIGHT := Color("#e8f0eb")
const MUTE := Color("#9fb6bd")
const TEAL := Color("#75e1ca")
const GOLD := Color("#f4c477")
const HAZARD := Color("#ff856f")
const BLUE := Color("#a8b9ff")
const POINTS := [Vector2(104,344), Vector2(258,344), Vector2(442,344), Vector2(648,344), Vector2(812,344), Vector2(258,169), Vector2(458,169), Vector2(648,169), Vector2(487,491)]
const LABELS := ["BERTH","JUNCTION","LIFT CONSOLE","LOCK","EXTRACTION","GANTRY","CATWALK","SURVEY BEACON","SALVAGE PAD"]
const FIELD := Rect2(24,110,854,483)
const BAY := Rect2(898,110,198,483)
const DOCK_BUTTON := Rect2(914,526,166,44)
const WELD_CARD := Rect2(140,258,398,220)
const MAP_CARD := Rect2(582,258,398,220)
const INIT_SEED := 2517

var seed_code := INIT_SEED
var stage := 1
var phase := "field"
var paused := true
var elapsed := 0.0
var clock_left := 50.0
var units: Array[Dictionary] = []
var drones: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var selected := 0
var hire := ""
var credits := 0
var open_link := false
var service := 0.0
var feedback := ""
var font: Font
var heavy: Font

func _ready():
	font = ThemeDB.fallback_font
	var variation := FontVariation.new()
	variation.base_font = font
	variation.variation_embolden = 0.55
	heavy = variation
	reset(seed_code)

func member(tag: String, at: int, hp: float, speed: float, color: Color) -> Dictionary:
	return {"tag":tag,"pos":POINTS[at],"node":at,"route":[],"hp":hp,"max_hp":hp,"speed":speed,"color":color,"cooldown":0.0}

func guard(at: Vector2, hp: float) -> Dictionary:
	return {"pos":at,"hp":hp,"max_hp":hp,"cooldown":0.2}

func reset(value: int):
	seed_code = value
	stage = 1
	phase = "field"
	paused = true
	elapsed = 0.0
	clock_left = 50.0
	units = [member("Cutter",0,125.0,120.0,TEAL), member("Hauler",0,95.0,91.0,GOLD)]
	for i in units.size(): units[i].pos += slot_offset(i)
	var tilt := -18 if posmod(seed_code,2) == 0 else 18
	drones = [guard(Vector2(385,402 + tilt),55.0)]
	flashes.clear()
	selected = 0
	hire = ""
	credits = 0
	open_link = false
	service = 0.0
	feedback = "The Cutter clears the way. The Hauler recovers the core."
	queue_redraw()

func slot_offset(i: int) -> Vector2:
	return [Vector2(0,-10),Vector2(0,13),Vector2(14,0)][i]

func hire_contractor(choice: String):
	if phase != "dock" or credits < 4 or choice not in ["Welder","Surveyor"]: return
	hire = choice
	credits -= 4
	stage = 2
	phase = "field"
	paused = true
	elapsed = 0.0
	clock_left = 55.0
	for i in units.size():
		var u := units[i]
		u.pos = POINTS[0] + slot_offset(i)
		u.node = 0
		u.route = []
		u.cooldown = 0.0
	units.append(member(hire,0,78.0,115.0,BLUE))
	units[2].pos += slot_offset(2)
	var tilt := -18 if posmod(seed_code,2) == 0 else 18
	drones = [guard(Vector2(546,361 + tilt),55.0),guard(Vector2(750,364 - tilt),48.0)]
	selected = 2
	flashes.clear()
	feedback = "Escort the Welder to the Lift Console, then press Q." if hire == "Welder" else "Send the Surveyor to the Survey Beacon, then press Q."

func links(include_locked: bool = false) -> Array[Vector2i]:
	if stage == 1: return [Vector2i(0,1),Vector2i(1,8)]
	var edges: Array[Vector2i] = [Vector2i(0,1),Vector2i(1,2),Vector2i(1,5),Vector2i(5,6),Vector2i(6,7),Vector2i(3,4)]
	if include_locked or (open_link and hire == "Welder"): edges.append(Vector2i(2,3))
	if include_locked or (open_link and hire == "Surveyor"): edges.append(Vector2i(7,3))
	return edges

func route_between(start: int, goal: int) -> Array[int]:
	var pending: Array[int] = [start]
	var prior := {start:-1}
	var edges := links()
	while not pending.is_empty():
		var at: int = pending.pop_front()
		if at == goal:
			var result: Array[int] = []
			while at != start:
				result.push_front(at)
				at = int(prior[at])
			return result
		for edge in edges:
			var next := edge.y if at == edge.x else (edge.x if at == edge.y else -1)
			if next < 0 or prior.has(next): continue
			prior[next] = at
			pending.append(next)
	return []

func issue(goal: int):
	if selected < 0 or units[selected].hp <= 0: return
	var u := units[selected]
	var from_node: int = u.node
	# Complete the current rail segment before turning. Rejected orders leave it intact.
	var on_segment: bool = not u.route.is_empty() and (u.pos as Vector2).distance_to(POINTS[from_node] + slot_offset(selected)) > 0.1
	if on_segment: from_node = u.route[0]
	var next := route_between(from_node,goal)
	if next.is_empty() and from_node != goal:
		feedback = "No open route. Use %s at its console." % hire if stage == 2 else "That pad is not connected to this contract."
		return
	if on_segment: next.push_front(from_node)
	if selected == 2 and service > 0.0: service = 0.0
	u.route = next
	feedback = "%s / ordered to %s." % [u.tag,LABELS[goal].capitalize()]

func console_node() -> int:
	return 2 if hire == "Welder" else 7

func activate():
	if stage != 2 or selected != 2 or units[2].hp <= 0:
		feedback = "Select the contracted specialist [3] to service the route."
		return
	if open_link:
		feedback = "The contracted route is already open."
		return
	var worker := units[2]
	if worker.node != console_node() or not worker.route.is_empty():
		feedback = "Send %s to %s first." % [hire,LABELS[console_node()].capitalize()]
		return
	if service <= 0.0:
		service = 1.4
		feedback = "%s / working the console. Stay here." % hire

func node_near(at: Vector2) -> int:
	var visible_nodes := [0,1,8] if stage == 1 else [0,1,2,3,4,5,6,7]
	for i in visible_nodes:
		if at.distance_to(POINTS[i]) <= 31.0: return i
	return -1

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: reset(seed_code)
			KEY_N:
				if phase in ["won","lost"]: reset(seed_code + 1)
			KEY_SPACE:
				if phase == "field": paused = not paused
			KEY_1, KEY_2, KEY_3:
				var i: int = event.keycode - KEY_1
				if phase == "dock" and i < 2: hire_contractor(["Welder","Surveyor"][i])
				elif phase == "field" and i < units.size() and units[i].hp > 0: selected = i
			KEY_Q:
				if phase == "field": activate()
	if event is InputEventMouseButton and event.pressed:
		if phase == "dock" and event.button_index == MOUSE_BUTTON_LEFT:
			if WELD_CARD.has_point(event.position): hire_contractor("Welder")
			elif MAP_CARD.has_point(event.position): hire_contractor("Surveyor")
		elif phase == "field":
			if event.button_index == MOUSE_BUTTON_LEFT:
				if DOCK_BUTTON.has_point(event.position): paused = not paused
				else:
					for i in units.size():
						var u := units[i]
						if u.hp > 0.0 and ((u.pos as Vector2).distance_to(event.position) < 15.0 or Rect2(914,263+i*60,166,49).has_point(event.position)):
							selected = i
							break
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				var goal := node_near(event.position)
				if goal >= 0: issue(goal)

func step(delta: float):
	if phase != "field" or paused: return
	elapsed += delta
	clock_left = maxf(0.0,clock_left-delta)
	for i in units.size():
		var u := units[i]
		if u.hp <= 0.0: continue
		u.cooldown = maxf(0.0,u.cooldown-delta)
		if not u.route.is_empty():
			var to: Vector2 = POINTS[u.route[0]] + slot_offset(i)
			u.pos = (u.pos as Vector2).move_toward(to,float(u.speed)*delta)
			if u.pos == to: u.node = u.route.pop_front()
	if service > 0.0:
		service -= delta
		if service <= 0.0:
			open_link = true
			feedback = "Route open. Move the Hauler to Extraction."
	var cutter := units[0]
	if cutter.hp > 0.0 and cutter.cooldown <= 0.0:
		var closest := 170.0
		var target := -1
		for i in drones.size():
			var dist: float = (cutter.pos as Vector2).distance_to(drones[i].pos)
			if drones[i].hp > 0.0 and dist < closest:
				target = i
				closest = dist
		if target >= 0:
			var d := drones[target]
			d.hp = maxf(0.0,d.hp-22.0)
			cutter.cooldown = 0.46
			flashes.append({"a":cutter.pos,"b":d.pos,"color":TEAL,"end":elapsed+0.13})
	for d in drones:
		if d.hp <= 0.0: continue
		d.cooldown = maxf(0.0,d.cooldown-delta)
		if d.cooldown > 0.0: continue
		var closest := 141.0
		var target := -1
		for i in units.size():
			var u := units[i]
			var dist: float = (u.pos as Vector2).distance_to(d.pos)
			if u.hp > 0.0 and dist < closest:
				target = i
				closest = dist
		if target >= 0:
			var u := units[target]
			u.hp = maxf(0.0,u.hp-12.0)
			d.cooldown = 0.75
			flashes.append({"a":d.pos,"b":u.pos,"color":HAZARD,"end":elapsed+0.13})
	flashes = flashes.filter(func(f): return f.end >= elapsed)
	var hauler := units[1]
	if hauler.hp <= 0.0: fail("Hauler disabled. The core cannot leave.")
	elif stage == 2 and units[2].hp <= 0.0 and not open_link: fail("Contractor disabled before opening the route.")
	elif clock_left <= 0.0: fail("Undocking window expired.")
	elif hauler.route.is_empty():
		if stage == 1 and hauler.node == 8:
			phase = "dock"
			credits = 4
		elif stage == 2 and hauler.node == 4:
			phase = "won"
			feedback = "Core aboard. %s contract fulfilled." % hire

func fail(reason: String):
	phase = "lost"
	feedback = reason

func _process(delta: float):
	step(minf(delta,0.05))
	queue_redraw()

func label(at: Vector2, value: String, size: int = 18, color: Color = LIGHT, bold: bool = false):
	draw_string(heavy if bold else font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func fill_panel(rect: Rect2, bg: Color, border: Color):
	draw_rect(rect,bg)
	draw_rect(rect,border,false,1.0)

func bar(at: Vector2, width: float, value: float, tint: Color, height: float = 4.0):
	draw_rect(Rect2(at,Vector2(width,height)),GRID)
	draw_rect(Rect2(at,Vector2(width*clampf(value,0,1),height)),tint)

func _draw():
	draw_rect(Rect2(0,0,1120,720),INK)
	label(Vector2(25,29),"OFFWORLD SALVAGE SERVICE  /  CONTRACT %04d" % seed_code,14,TEAL,true)
	label(Vector2(24,72),"Dockside Compact",39,LIGHT,true)
	label(Vector2(596,42),"01  RECOVERY     /     02  EXTRACTION",16,MUTE,true)
	bar(Vector2(596,59),499,0.5 if stage == 1 else 1.0,TEAL,3)
	fill_panel(FIELD,Color("#111e29"),GRID)
	fill_panel(BAY,PANEL,GRID)
	for x in range(42,875,24): draw_line(Vector2(x,111),Vector2(x,591),Color("#1c2a36"))
	for y in range(120,594,24): draw_line(Vector2(25,y),Vector2(877,y),Color("#1c2a36"))
	draw_rect(Rect2(44,199,155,94),Color("#182e39"))
	draw_rect(Rect2(60,214,123,64),GRID,false)
	label(Vector2(65,249),"DOCK  //  03",15,MUTE,true)
	draw_rect(Rect2(312,232,402,60),Color("#233340"))
	for x in range(324,714,24): draw_line(Vector2(x,234),Vector2(x-11,290),Color("#314557"),2)
	label(Vector2(389,268),"STATION HULL  /  NO TRANSIT",14,MUTE,true)
	var passable := links()
	for edge in links(true):
		var unlocked := edge in passable
		var color := Color("#385562") if unlocked else Color("#7b4d43")
		draw_line(POINTS[edge.x],POINTS[edge.y],color,6,true)
		draw_line(POINTS[edge.x],POINTS[edge.y],TEAL if unlocked and (edge == Vector2i(2,3) or edge == Vector2i(7,3)) else PANEL,2,true)
		if not unlocked:
			var p: Vector2 = POINTS[edge.x].lerp(POINTS[edge.y],0.5)
			draw_rect(Rect2(p-Vector2(5,5),Vector2(10,10)),HAZARD)
			label(p+Vector2(8,-10),"LOCKED",12,HAZARD,true)
	if selected >= 0 and selected < units.size() and phase == "field":
		var u := units[selected]
		if u.hp > 0.0:
			var p: Vector2 = u.pos
			for i in u.route:
				var to: Vector2 = POINTS[i] + slot_offset(selected)
				draw_dashed_line(p,to,u.color,2.0,9.0,true,true)
				p = to
	var visible_nodes := [0,1,8] if stage == 1 else [0,1,2,3,4,5,6,7]
	for i in visible_nodes:
		var at: Vector2 = POINTS[i]
		var focus: bool = i == (8 if stage == 1 else 4) or (stage == 2 and i == console_node())
		var tint := GOLD if focus else MUTE
		draw_circle(at,18 if focus else 14,PANEL)
		draw_arc(at,18 if focus else 14,0,TAU,24,tint,1.4,true)
		draw_circle(at,3.0,tint)
		label(at + Vector2(-24,36),LABELS[i],13,tint,focus)
	for d in drones:
		var at: Vector2 = d.pos
		if d.hp > 0.0:
			draw_circle(at,141,Color(1,0.36,0.24,0.045))
			draw_arc(at,141,0,TAU,64,Color(1,0.4,0.25,0.20),1,true)
			draw_colored_polygon(PackedVector2Array([at+Vector2(-13,0),at+Vector2(0,-13),at+Vector2(13,0),at+Vector2(0,13)]),HAZARD)
			bar(at+Vector2(-15,-20),30,d.hp/d.max_hp,HAZARD)
		else:
			draw_line(at-Vector2(5,5),at+Vector2(5,5),MUTE,1)
			draw_line(at-Vector2(-5,5),at+Vector2(-5,5),MUTE,1)
	for f in flashes: draw_line(f.a,f.b,f.color,2,true)
	for i in units.size():
		var u := units[i]
		var at: Vector2 = u.pos
		var tint: Color = u.color if u.hp > 0.0 else Color("#52616c")
		if i == selected and u.hp > 0.0: draw_arc(at,15,0,TAU,24,LIGHT,1.8,true)
		if i == 0: draw_colored_polygon(PackedVector2Array([at+Vector2(10,0),at+Vector2(-8,-8),at+Vector2(-8,8)]),tint)
		elif i == 1: draw_rect(Rect2(at-Vector2(9,7),Vector2(18,14)),tint)
		else: draw_circle(at,8,tint)
		bar(at+Vector2(-10,-18),20,u.hp/u.max_hp,tint,3)
	if service > 0.0: bar((units[2].pos as Vector2)+Vector2(-19,-27),38,1.0-service/1.4,BLUE)
	label(Vector2(914,138),"FIELD STATUS",14,TEAL,true)
	label(Vector2(914,176),"%02d s" % ceili(clock_left),30,HAZARD if clock_left < 10.0 else LIGHT,true)
	label(Vector2(914,202),"PAUSED" if paused and phase == "field" else "UNDOCK WINDOW",13,MUTE,true)
	bar(Vector2(914,218),166,clock_left/(50.0 if stage == 1 else 55.0),GOLD)
	label(Vector2(914,247),"CREW  /  click to select",13,MUTE)
	for i in units.size():
		var u := units[i]
		var at := Vector2(914,263 + i*60)
		fill_panel(Rect2(at,Vector2(166,49)),INK,LIGHT if i == selected else GRID)
		label(at+Vector2(10,22),"%d  %s" % [i+1,u.tag],17,u.color,true)
		bar(at+Vector2(10,33),146,u.hp/u.max_hp,u.color)
	fill_panel(DOCK_BUTTON,INK,TEAL)
	label(DOCK_BUTTON.position+Vector2(12,28),"Resume [Space]" if paused else "Pause [Space]",16,TEAL,true)
	label(Vector2(27,625),"RECOVER THE CORE" if stage == 1 else ("EXTRACT THE CORE" if open_link else "OPEN A ROUTE TO EXTRACTION"),22,GOLD,true)
	label(Vector2(27,654),feedback,18,LIGHT)
	label(Vector2(27,690),"1–3 / Click: select   •   Right-click a ring: move   •   Space: pause   •   Q: service console   •   R: restart",16,MUTE)
	if phase == "dock": draw_dock()
	elif phase in ["won","lost"]: draw_result()

func draw_dock():
	draw_rect(Rect2(0,0,1120,720),Color(0.02,0.04,0.07,0.87))
	fill_panel(Rect2(101,139,918,429),PANEL,TEAL)
	label(Vector2(139,181),"THE COMPACT  /  ONE CONTRACT  /  4 CREDITS",15,TEAL,true)
	label(Vector2(137,227),"Core aboard. Hire your way out.",35,LIGHT,true)
	fill_panel(WELD_CARD,INK,GOLD)
	fill_panel(MAP_CARD,INK,BLUE)
	label(Vector2(160,294),"[1]  WELDER",23,GOLD,true)
	label(Vector2(602,294),"[2]  SURVEYOR",23,BLUE,true)
	label(Vector2(160,330),"Restore the direct cargo lift.",19)
	label(Vector2(602,330),"Authorize the northern gantry.",19)
	label(Vector2(160,366),"Short route. Escort the Welder.",16,MUTE)
	label(Vector2(602,366),"Longer route around the inner sentry.",16,MUTE)
	label(Vector2(160,420),"Q at Lift Console    /    4 credits",16,GOLD,true)
	label(Vector2(602,420),"Q at Survey Beacon    /    4 credits",16,BLUE,true)
	label(Vector2(139,522),"The same crew carries forward with its remaining hull. Click a card or press 1 / 2.",17,LIGHT)

func draw_result():
	draw_rect(Rect2(0,0,1120,720),Color(0.02,0.04,0.07,0.84))
	var tint := TEAL if phase == "won" else HAZARD
	fill_panel(Rect2(245,234,630,240),PANEL,tint)
	label(Vector2(282,278),"END OF CONTRACT  /  %04d" % seed_code,15,tint,true)
	label(Vector2(280,336),"Extraction complete" if phase == "won" else "Contract lost",40,tint,true)
	label(Vector2(282,379),feedback,18,LIGHT)
	label(Vector2(282,430),"R  Replay this contract     /     N  Next layout",17,MUTE,true)
