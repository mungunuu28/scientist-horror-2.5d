extends Control

signal dismissed
signal scanned(index: int)

# Same ordering as the five rows in team.png.
const CARDS = [
	preload("res://badges/01-barsbold.png"),
	preload("res://badges/02-jargaltsetseg.png"),
	preload("res://badges/03-munguntsooj.png"),
	preload("res://badges/04-misheel.png"),
	preload("res://badges/05-sunduijav.png"),
]
const GOLD = Color("f1c384")
const CENTER = Vector2(930, 374)
var collected: Array[int] = []
var current := -1
var angles := Vector2.ZERO
var dragging := false
var turning: Tween
var opening: Tween
var surface := ColorRect.new()
var material_3d := ShaderMaterial.new()
var reader := preload("res://swipe_reader.gd").new()
var flip_button: Button
var take: Button
var next: Button
var exit: Button

func _ready():
	size = Vector2(1860,846)
	hide()
	surface.size = Vector2(1300,780)
	surface.position = CENTER - surface.size / 2
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	material_3d.shader = preload("res://badge.gdshader")
	surface.material = material_3d
	add_child(surface)
	add_child(reader)
	reader.size = size
	reader.hide()
	reader.swiped.connect(func(): scanned.emit(current))
	reader.accepted.connect(close)
	flip_button = add_button(514, 292, "Space   Эргүүлэх", flip)
	take = add_button(822, 258, "F   Хураах", collect)
	next = add_button(822, 258, "Tab   Дараах", cycle)
	exit = add_button(1096, 250, "Esc   Хаах", close)

func add_button(left: float, width: float, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.position = Vector2(left,722)
	button.size = Vector2(width,64)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",25)
	button.add_theme_color_override("font_color",GOLD)
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("17202f") if state == "normal" else Color("33425a")
		style.border_color = Color("596580")
		style.set_border_width_all(1)
		style.set_corner_radius_all(7)
		button.add_theme_stylebox_override(state,style)
	button.pressed.connect(action)
	add_child(button)
	return button

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.018,0.034,0.88))
	if reader.visible:
		return
	var title := "ICARUS    /    АЖИЛТНЫ ҮНЭМЛЭХ      ·      Цуглуулсан %d / %d" % [collected.size(), CARDS.size()]
	draw_string(ThemeDB.fallback_font,Vector2(0,65),title,HORIZONTAL_ALIGNMENT_CENTER,1860,25,GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(0,684),"Хулганаар чирж эргүүлнэ    ·    ← → ↑ ↓",HORIZONTAL_ALIGNMENT_CENTER,1860,24,Color("c5cfdf"))

func inspect(index: int):
	current = index
	surface.show()
	flip_button.show()
	next.position = Vector2(822,722)
	exit.position = Vector2(1096,722)
	dragging = false
	stop_turn()
	set_angles(Vector2.ZERO)
	material_3d.set_shader_parameter("sheet",CARDS[index])
	take.visible = not collected.has(index)
	next.visible = not take.visible
	next.disabled = collected.size() < 2
	next.text = "Хураасан" if next.disabled else "Tab   Дараах"
	if opening:
		opening.kill()
	opening = create_tween()
	set_reveal(0.82)
	opening.tween_method(set_reveal,0.82,1.0,0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	show()
	queue_redraw()

func set_reveal(value: float):
	material_3d.set_shader_parameter("reveal",value)

func stop_turn():
	if turning:
		turning.kill()

func set_angles(value: Vector2):
	angles = value
	material_3d.set_shader_parameter("angles",value)

func flip():
	dragging = false
	stop_turn()
	var back_visible := cos(angles.x)*cos(angles.y) < 0
	var goal := 0.0 if back_visible else PI
	var turn := wrapf(goal - angles.x,-PI,PI)
	turning = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turning.tween_method(set_angles,angles,Vector2(angles.x+turn,0),0.42)

func close():
	dragging = false
	stop_turn()
	reader.reset()
	reader.hide()
	hide()
	current = -1
	dismissed.emit()

func collect():
	if current >= 0 and not collected.has(current):
		collected.append(current)
		close()

func open_reader():
	if collected.is_empty():
		return
	current = collected[0]
	surface.hide()
	flip_button.hide()
	take.hide()
	next.visible = collected.size() > 1
	next.disabled = false
	next.text = "Tab   Дараах"
	next.position = Vector2(666,745)
	exit.position = Vector2(940 if next.visible else 805,745)
	reader.present(CARDS[current])
	show()
	queue_redraw()

func cycle():
	if not collected.is_empty():
		var index := collected[(collected.find(current)+1) % collected.size()]
		if reader.visible:
			if not reader.dragging and not reader.granted:
				current = index
				reader.present(CARDS[current])
		else:
			inspect(index)

func _input(event: InputEvent):
	if not visible:
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_ESCAPE, KEY_E, KEY_I: close()
				KEY_SPACE:
					if flip_button.visible:
						flip()
				KEY_F:
					if take.visible:
						collect()
				KEY_TAB:
					if next.visible and not next.disabled:
						cycle()
	elif reader.visible:
		return # The reader takes pointer events through _gui_input.
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			dragging = false
		elif event.position.y < 710:
			stop_turn()
			dragging = true
	elif event is InputEventMouseMotion and dragging:
		rotate_by(event.relative * 0.009)

func rotate_by(delta: Vector2):
	stop_turn()
	set_angles(Vector2(angles.x + delta.x, clampf(angles.y - delta.y,-1.28,1.28)))

func _process(delta: float):
	if visible and not reader.visible and not dragging:
		var v := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
		if v != Vector2.ZERO:
			rotate_by(v*delta*2.8)
