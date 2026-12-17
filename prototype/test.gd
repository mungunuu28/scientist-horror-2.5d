extends SceneTree

func _initialize():
	run.call_deferred()

func press(code: Key):
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	root.push_input(event, true)

func mouse(at: Vector2, pressed: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)

func move_mouse(at: Vector2):
	var event := InputEventMouseMotion.new()
	event.position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func swipe(from: Vector2, distance: float):
	mouse(from,true)
	move_mouse(from + Vector2.DOWN * distance)
	mouse(from + Vector2.DOWN * distance,false)

func run():
	var game = load("res://hall.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var regions := []
	for member in game.BACK_ROW + game.FRONT_ROW:
		assert(Rect2(Vector2.ZERO, game.TEAM.get_size()).encloses(member[0]))
		for region in regions:
			assert(not member[0].intersects(region))
		regions.append(member[0])
	assert(regions.size() == 5)
	assert(game.light_strength(game.MACHINE_LIGHT.x, game.MACHINE_LIGHT, game.LIGHT_RADIUS) == 1.0)
	assert(game.light_strength(game.MACHINE_LIGHT.x - 200, game.MACHINE_LIGHT, game.LIGHT_RADIUS) == game.light_strength(game.MACHINE_LIGHT.x + 200, game.MACHINE_LIGHT, game.LIGHT_RADIUS))
	assert(game.light_strength(game.MACHINE_LIGHT.x, game.CEILING, 630) == 0.0)
	game.interact()
	assert(game.phase == 0)
	game.advance(-1,10)
	assert(game.x == 125)
	game.advance(1,10)
	assert(game.x == 1735)
	game.reset()
	await process_frame
	var badge = game.badge
	var door = game.door
	press(KEY_I)
	assert(not badge.visible)
	game.x = 1590
	press(KEY_SPACE)
	assert(door.state == door.LOCKED and not badge.visible and door.feedback > 0)
	game.scan_badge(2)
	assert(door.state == door.LOCKED)
	game.advance(0,3)
	assert(door.message.is_empty())
	game.x = 1150
	assert(game.nearby())
	press(KEY_E)
	assert(badge.visible and badge.current == 2)
	game.advance(1,1)
	press(KEY_R)
	assert(game.x == 1150 and badge.visible)
	mouse(Vector2(930,374), true)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(100,50)
	drag.position = Vector2(1030,424)
	root.push_input(drag,true)
	mouse(drag.position,false)
	assert(badge.angles.x > 0 and badge.angles.y < 0 and not badge.dragging)
	press(KEY_SPACE)
	await create_timer(0.55).timeout
	assert(cos(badge.angles.x) < -0.99 and is_zero_approx(badge.angles.y))
	assert(game.phase == 0)
	press(KEY_ESCAPE)
	assert(not badge.visible and game.nearby_badge() == 2)
	for index in [0,3,1,2,4]:
		game.x = [202,827,1150,449,1590][index]
		press(KEY_E)
		assert(badge.visible and badge.current == index and badge.angles == Vector2.ZERO)
		assert(badge.material_3d.get_shader_parameter("sheet") == badge.CARDS[index])
		if index == 0:
			mouse(badge.take.get_rect().get_center(),true)
			mouse(badge.take.get_rect().get_center(),false)
		else:
			press(KEY_F)
		assert(not badge.visible and game.nearby_badge() == -1)
	assert(badge.collected == [0,3,1,2,4])
	game.x = 610
	game.scan_badge(2)
	assert(door.state == door.LOCKED)
	press(KEY_I)
	assert(badge.visible and badge.current == 0)
	press(KEY_F)
	assert(badge.visible and badge.collected.size() == 5)
	for index in [3,1,2,4,0]:
		press(KEY_TAB)
		assert(badge.current == index)
	press(KEY_I)
	assert(not badge.visible)
	game.x = 1590
	var reader = badge.reader
	var start: Vector2 = reader.START.get_center()
	press(KEY_SPACE)
	assert(reader.visible and badge.current == 0)
	press(KEY_F)
	press(KEY_SPACE)
	swipe(start,0)
	swipe(start - Vector2(300,0),reader.TRAVEL)
	swipe(start,-100)
	assert(not reader.denied and door.feedback == 0 and reader.offset == 0)
	mouse(start,true)
	move_mouse(start + Vector2(0,150))
	press(KEY_TAB)
	assert(badge.current == 0 and reader.dragging and reader.offset == 150)
	mouse(start + Vector2(0,150),false)
	await create_timer(0.25).timeout
	assert(reader.offset == 0 and not reader.dragging and door.feedback == 0)
	press(KEY_ESCAPE)
	assert(not badge.visible and door.state == door.LOCKED)
	for n in [0,1,2,4]:
		press(KEY_SPACE)
		assert(badge.visible and reader.visible)
		for i in n:
			press(KEY_TAB)
		assert(badge.current != 2)
		swipe(start,reader.TRAVEL + 10)
		assert(door.feedback > 0 and reader.denied and badge.collected.size() == 5)
		assert(door.state == door.LOCKED and door.progress == 0)
		assert(not door.panel.get_shader_parameter("unlocked"))
		press(KEY_ESCAPE)
	press(KEY_SPACE)
	for i in 3:
		mouse(badge.next.get_rect().get_center(),true)
		mouse(badge.next.get_rect().get_center(),false)
	assert(badge.current == 2 and reader.visible)
	swipe(start,reader.TRAVEL - 10)
	assert(door.state == door.LOCKED)
	await create_timer(0.25).timeout
	swipe(start,reader.TRAVEL)
	assert(reader.granted and door.state == door.APPROACH)
	press(KEY_TAB)
	assert(badge.current == 2)
	await create_timer(0.65).timeout
	assert(not badge.visible)
	game.advance(0,absf(game.x - door.STAND_X)/game.SPEED + 0.01)
	assert(door.state == door.OPENING and door.panel.get_shader_parameter("unlocked"))
	press(KEY_I)
	game.advance(1,0.2)
	assert(not badge.visible and door.progress == 0 and game.x == door.STAND_X and game.frame == 0)
	game.advance(0,0.8)
	assert(door.progress > 0 and door.progress < 1)
	game.advance(0,1)
	assert(door.state == door.OPEN and door.progress == 1 and game.phase == 0)
	assert(badge.collected.size() == 5)
	press(KEY_R)
	assert(badge.collected.is_empty())
	assert(door.state == door.LOCKED and not door.panel.get_shader_parameter("unlocked"))
	game.x = game.STONE.x
	press(KEY_E)
	assert(game.phase == 1)
	game.reset()
	for dir in [1,-1,1]:
		for step in 300:
			if game.nearby():
				break
			game.advance(dir,1.0/60)
		assert(game.nearby())
		var prev = game.phase
		press(KEY_SPACE)
		await create_timer(0.12).timeout
		assert(game.phase == prev+1)
	assert(game.phase == game.EXIT)
	game.x = 1150
	press(KEY_E)
	press(KEY_F)
	game.x = 1590
	press(KEY_SPACE)
	assert(badge.current == 2 and reader.visible and not badge.next.visible)
	press(KEY_F)
	assert(door.state == door.LOCKED)
	swipe(start,reader.TRAVEL)
	await create_timer(0.65).timeout
	game.advance(0,1)
	game.advance(0,2)
	assert(door.state == door.OPEN and game.phase == game.EXIT)
	game.x = 1700
	press(KEY_SPACE)
	assert(game.phase == game.END)
	var end_x = game.x
	game.advance(1,1)
	assert(game.x == end_x)
	game.reset()
	assert(game.x == 610 and game.phase == 0)
	game.queue_free()
	await create_timer(0.1).timeout
	print("PASS: swipe, movement, badges, mouse, reader, rejection, unlock, swing, tasks, exit, restart")
	quit()
