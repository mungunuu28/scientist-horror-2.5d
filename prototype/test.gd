extends SceneTree

func _initialize():
	run.call_deferred()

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
	for dir in [1,-1,1]:
		for step in 300:
			if game.nearby():
				break
			game.advance(dir,1.0/60)
		assert(game.nearby())
		var prev = game.phase
		var key = InputEventKey.new()
		key.pressed = true
		key.physical_keycode = KEY_E
		game._unhandled_key_input(key)
		await create_timer(0.12).timeout
		assert(game.phase == prev+1)
	assert(game.phase == 3)
	var end_x = game.x
	game.advance(1,1)
	assert(game.x == end_x)
	game.reset()
	assert(game.x == 610 and game.phase == 0)
	game.queue_free()
	await create_timer(0.1).timeout
	print("PASS: distance, bounds, movement, interactions, ending, restart")
	quit()
