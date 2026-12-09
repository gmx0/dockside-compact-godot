extends SceneTree

var game
var failures := 0
const TICK := 1.0/60.0

func _initialize():
	call_deferred("run")

func check(ok: bool, note: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+note)

func key(k: int):
	var ev := InputEventKey.new()
	ev.keycode = k as Key
	ev.pressed = true
	root.push_input(ev,true)
	ev = InputEventKey.new()
	ev.keycode = k as Key
	root.push_input(ev,true)

func click(at: Vector2, which: MouseButton):
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.button_index = which
		ev.pressed = down
		root.push_input(ev,true)

func move_to(at: int):
	click(game.POINTS[at],MOUSE_BUTTON_RIGHT)

func advance(seconds: float):
	for _i in int(seconds/TICK):
		game.step(TICK)

func recover():
	var opening: Vector2 = game.units[0].pos
	move_to(1)
	advance(2.0)
	check(game.paused and game.units[0].route == [1] and game.units[0].pos == opening,"planning is frozen")
	key(KEY_SPACE)
	advance(2.0)
	check(game.units[0].node == 1,"Cutter traverses first rail")
	move_to(8)
	advance(3.0)
	check(game.drones[0].hp == 0.0,"Cutter clears the salvage sentry")
	check(game.phase == "field","Cutter alone cannot recover the core")
	key(KEY_2)
	move_to(8)
	advance(6.0)
	check(game.phase == "dock" and game.credits == 4,"Hauler unlocks hire")
	var time: float = game.clock_left
	advance(15.0)
	check(game.clock_left == time,"intermission has no timer")

func extraction(welder: bool):
	var prior_hull: float = game.units[0].hp
	click(Vector2(280,348) if welder else Vector2(700,348),MOUSE_BUTTON_LEFT)
	var name := "Welder" if welder else "Surveyor"
	var console := 2 if welder else 7
	var other := 7 if welder else 2
	check(game.phase == "field" and game.stage == 2 and game.hire == name and game.credits == 0,"exactly one hire carries into extraction")
	check(game.units.size() == 3 and game.units[0].hp == prior_hull and game.paused,"surviving hull carries forward")
	move_to(4)
	check(game.units[2].route.is_empty() and "No open route" in game.feedback,"locked extraction rejects order")
	key(KEY_Q)
	check(game.service == 0.0 and not game.open_link,"wrong place cannot start service")
	var wrong_path: Array = [1,5,6,7] if welder else [1,2]
	move_to(other)
	check(game.units[2].route == wrong_path,"other console itself is reachable")
	move_to(4)
	check(game.units[2].route == wrong_path and game.credits == 0,"rejected order keeps existing path and spend")
	# Move to the admitted console instead, then wait for physical arrival.
	move_to(console)
	if welder:
		key(KEY_1)
		move_to(2) # Escort the Welder: the direct console is inside sentry range.
		key(KEY_3)
	key(KEY_SPACE)
	advance(6.5)
	check(game.units[2].node == console and not game.open_link,"arrive at actual contracted console")
	key(KEY_Q)
	advance(0.5)
	check(game.service > 0.0 and not game.open_link,"service needs time")
	move_to(1)
	check(game.service == 0.0 and not game.open_link,"moving interrupts service")
	move_to(console)
	advance(6.5)
	key(KEY_Q)
	advance(2.0)
	check(game.open_link,"contractor opens the route")
	check(game.route_between(0,4) == ([1,2,3,4] if welder else [1,5,6,7,3,4]),"different actual route after hire")
	key(KEY_1)
	move_to(4)
	advance(10.0)
	check(game.units[0].hp > 0.0 and game.units[0].node == 4,"Cutter escorts through the selected route")
	check(game.phase == "field","Cutter cannot extract the core")
	click(Vector2(970,344),MOUSE_BUTTON_LEFT)
	check(game.selected == 1,"HUD crew click selects the hauler")
	move_to(4)
	advance(13.0)
	check(game.phase == "won" and game.units[1].hp > 0.0,"Hauler completes extraction via "+name)

func run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	recover()
	extraction(true)
	key(KEY_R)
	check(game.seed_code == 2517 and game.units.size() == 2 and game.hire == "" and not game.open_link and game.clock_left == 50.0,"same seed restart clears contract")
	recover()
	extraction(false)
	key(KEY_N)
	check(game.seed_code == 2518 and game.stage == 1 and game.drones[0].pos.y == 384.0,"next seed changes sentry position")
	recover()
	extraction(true)
	key(KEY_R)
	key(KEY_SPACE)
	advance(51.0)
	check(game.phase == "lost" and "expired" in game.feedback,"timeout fails clearly")
	key(KEY_R)
	check(game.stage == 1 and game.paused and game.clock_left == 50.0 and game.units[1].hp == 95.0,"defeat restart resets clock and hull")
	if failures == 0:
		print("DOCKSIDE COMPACT SMOKE PASSED: input, combat, hire alternatives, locks, interruption, hull carryover, both seeds, defeat, reset")
	quit(failures)
