extends Control

signal swiped
signal accepted

# The card passes behind the metal lip. A full stroke clears the lower edge.
const START := Rect2(708, 87, 444, 268)
const TRAVEL := 370.0
const GOLD := Color("f1c384")
const FINISH := preload("res://badges/03-munguntsooj.png")
var sheet: Texture2D
var dragging := false
var granted := false
var denied := false
var grab_y := 0.0
var offset := 0.0:
	set(value):
		offset = value
		queue_redraw()
var motion: Tween

func reset():
	if motion:
		motion.kill()
	dragging = false
	granted = false
	denied = false
	offset = 0

func present(card: Texture2D):
	reset()
	sheet = card
	show()

func respond(allowed: bool):
	granted = allowed
	denied = not allowed
	queue_redraw()
	if granted:
		motion = create_tween()
		motion.tween_interval(0.55)
		motion.tween_callback(accepted.emit)
	else:
		return_card(0.35)

func return_card(delay := 0.0):
	dragging = false
	motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(self,"offset",0.0,0.18).set_delay(delay)

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and dragging:
		return_card()

func _gui_input(event: InputEvent):
	if granted:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and offset == 0 and START.has_point(event.position):
			if motion:
				motion.kill()
			grab_y = event.position.y
			dragging = true
			denied = false
			queue_redraw()
		elif not event.pressed and dragging:
			return_card()
	elif event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		offset = clampf(event.position.y - grab_y, 0, TRAVEL)
		if offset >= TRAVEL:
			dragging = false
			swiped.emit()

func _get_cursor_shape(at: Vector2) -> CursorShape:
	if dragging:
		return CURSOR_DRAG
	if not granted and offset == 0 and START.has_point(at):
		return CURSOR_POINTING_HAND
	return CURSOR_ARROW

func _draw():
	var label := "Картаа хулганы зүүн товчоор бариад доош нь дуустал чир"
	var tint := GOLD
	if granted:
		label = "Нэвтрэх эрх баталгаажлаа"
		tint = Color("8ee6b2")
	elif denied:
		label = "Нэвтрэх эрхгүй. Ерөнхий инженерийн үнэмлэх хэрэгтэй."
		tint = Color("ff9284")
	draw_string(ThemeDB.fallback_font,Vector2(0,54),label,HORIZONTAL_ALIGNMENT_CENTER,size.x,28,tint)
	# A dark guide behind the badge, with the direction visible below the slot.
	draw_rect(Rect2(700,340,460,382),Color("080d16",0.65))
	for x in [700,1158]:
		draw_line(Vector2(x,354),Vector2(x,719),Color("516079"),2)
	draw_line(Vector2(700,721),Vector2(1160,721),Color("516079"),2)
	for y in [527,556,585]:
		draw_polyline(PackedVector2Array([Vector2(900,y),Vector2(930,y+18),Vector2(960,y)]),GOLD,6,true)
	var card := START
	card.position.y += offset
	draw_texture_rect_region(sheet,card,Rect2(12,24,1097,662),Color(1.2,1.2,1.2))
	# Reuse the painted steel and screw heads on the reverse of an Icarus badge.
	draw_rect(Rect2(513,342,834,129),Color("020408",0.85))
	draw_texture_rect_region(FINISH,Rect2(520,346,820,116),Rect2(159,992,338,289))
	# Keep the metal ends at their native proportions on the wider housing.
	for x in [520,1284]:
		var source_x := 105 if x == 520 else 538
		draw_texture_rect_region(FINISH,Rect2(x,346,56,58),Rect2(source_x,993,69,71))
		draw_texture_rect_region(FINISH,Rect2(x,404,56,58),Rect2(source_x,1208,69,71))
	draw_rect(Rect2(576,359,708,85),Color("080e18"))
	draw_texture_rect_region(FINISH,Rect2(628,378,260,47),Rect2(76,42,954,125))
	draw_rect(Rect2(915,390,122,21),Color("1f2838"))
	draw_rect(Rect2(915,390,122*offset/TRAVEL,21),tint)
	var lamp := Color("4bef9b") if granted else Color("ff4137")
	for radius in range(30,0,-3):
		draw_rect(Rect2(1080,390,99,21).grow(radius),Color(lamp,0.045))
	draw_rect(Rect2(1080,390,99,21),lamp)
	draw_rect(Rect2(1083,393,93,6),Color(1,1,1,0.34))
