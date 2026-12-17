extends Node2D

const ROOM = preload("res://hall.png")
const WALK = preload("res://walk.png")
const TEAM = preload("res://team.png")
# Sprite bounds, floor contact, width and badge index (row in team.png).
const BACK_ROW = [
	[Rect2(32, 88, 960, 184), Vector2(202, 729), 318.0, 0],
	[Rect2(200, 300, 732, 380), Vector2(827, 726), 248.0, 1],
	[Rect2(72, 1155, 740, 370), Vector2(1590, 735), 254.0, 4],
]
const FRONT_ROW = [
	[Rect2(82, 925, 824, 214), Vector2(449, 776), 273.0, 3],
	[Rect2(27, 720, 966, 177), Vector2(1150, 779), 331.0, 2],
]
const TEAM_MEMBERS = BACK_ROW + FRONT_ROW
const AMBER = Color("ffcd86")
const PALE = Color("e0e9f4")
# The aperture lights the room. The stone is a separate interaction target.
const MACHINE_LIGHT = Vector2(1194,480)
const LIGHT_RADIUS = 680.0
const STONE = Vector2(1278,555)
const METER = Vector2(355,505)
const CEILING = Vector2(502, 84)
const BODY_HEIGHT = 315.0
const FLOOR_Y = 742
const SPEED = 235.0
enum {SCAN, CHECK, RETURN, EXIT, END}
var phase := SCAN
var x := 610.0
var facing := 1
var frame := 0
var elapsed := 0.0
var distance := 0.0
var pulse := 0.0
var hint := 0.0
var font: Font
var lighting := ShaderMaterial.new()
var audio := AudioStreamPlayer.new()
var badge := preload("res://badge_view.gd").new()
var door := preload("res://security_door.gd").new()

func _ready():
	font = ThemeDB.fallback_font
	var background := Sprite2D.new()
	background.texture = ROOM
	background.centered = false
	background.show_behind_parent = true
	lighting.shader = preload("res://shadows.gdshader")
	lighting.set_shader_parameter("poses", WALK)
	lighting.set_shader_parameter("machine", MACHINE_LIGHT)
	lighting.set_shader_parameter("ceiling", CEILING)
	background.material = lighting
	add_child(background)
	add_child(door)
	add_child(audio)
	add_child(badge)
	badge.dismissed.connect(queue_redraw)
	badge.scanned.connect(scan_badge)
	reset()

func tone(hz: float):
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(44100)
	for i in 22050:
		var t := i / 22050.0
		var wave := sin(TAU*hz*t) + 0.35*sin(TAU*hz*1.5*t)
		samples.encode_s16(i*2, int(5300*wave*minf(t*100,1)*exp(-6*t)))
	clip.data = samples
	audio.stream = clip
	audio.play()

func reset():
	door.reset()
	badge.close()
	badge.collected.clear()
	phase = SCAN
	x = 610
	facing = 1
	distance = 0
	frame = 0
	pulse = 0
	hint = 0
	audio.stop()
	queue_redraw()

func target() -> Vector2:
	if phase == EXIT:
		return Vector2(1700,530) if door.state == door.OPEN else Vector2(door.READER_X,501)
	return METER if phase == CHECK else STONE

func nearby() -> bool:
	if phase == EXIT:
		return x >= 1610 if door.state == door.OPEN else door.in_range(x)
	return absf(x-target().x) < 160

func scan_badge(index: int):
	if door.in_range(x) and badge.collected.has(index):
		door.read_card(index)
		badge.reader.respond(door.state == door.APPROACH)
		queue_redraw()

func nearby_badge() -> int:
	for member in TEAM_MEMBERS:
		if absf(x - member[1].x) < 115 and not badge.collected.has(member[3]):
			return member[3]
	return -1

func interact():
	if phase == END or door.busy():
		return
	if door.in_range(x):
		if badge.collected.is_empty():
			door.reject(true)
		else:
			badge.open_reader()
		queue_redraw()
		return
	if not nearby():
		hint = 1.5
		return
	phase += 1
	hint = 0
	pulse = 1
	tone([0,315,180,65,100][phase])
	queue_redraw()

func _unhandled_key_input(event: InputEvent):
	if badge.visible or not event.pressed or event.echo:
		return
	if door.busy() and event.physical_keycode not in [KEY_R, KEY_ESCAPE]:
		return
	match event.physical_keycode:
		KEY_E:
			var index := nearby_badge()
			if index >= 0 and phase != END:
				badge.inspect(index)
				queue_redraw()
			else:
				interact()
		KEY_SPACE: interact()
		KEY_I:
			if phase != END:
				badge.cycle()
				queue_redraw()
		KEY_R: reset()
		KEY_ESCAPE: get_tree().quit()

func _process(delta):
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	advance(int(right)-int(left), delta)

func advance(direction: int, delta: float):
	if badge.visible:
		return
	elapsed += delta
	pulse = maxf(0,pulse-delta*1.4)
	hint = maxf(0,hint-delta)
	var old := x
	if door.state == door.APPROACH:
		x = move_toward(x,door.STAND_X,SPEED*delta)
	elif phase != END and not door.busy():
		x = clampf(x+direction*SPEED*delta,125,1735)
	frame = 0
	if x != old:
		facing = 1 if x > old else -1
		distance += absf(x-old)
		frame = [1,2,3,2][int(distance/42)%4]
	door.advance(x,delta)
	if door.state == door.OPENING:
		facing = 1
		frame = 0
	queue_redraw()

func caption(y: float, message: String, size: int, color: Color):
	if y < 100:
		draw_string_outline(font,Vector2(0,y),message,HORIZONTAL_ALIGNMENT_CENTER,1860,size,6,Color("090d14"))
	draw_string(font,Vector2(0,y),message,HORIZONTAL_ALIGNMENT_CENTER,1860,size,color)

func light_strength(at_x: float, source: Vector2, radius: float) -> float:
	return 1.0 - smoothstep(0.0, radius, absf(at_x - source.x))

func room_tint(at_x: float) -> Color:
	var amber := light_strength(at_x, MACHINE_LIGHT, LIGHT_RADIUS)
	var blue := light_strength(at_x, CEILING, 630.0) * (1.0 - amber * 0.8)
	return Color(0.77,0.79,0.86) + Color(0.26,0.32,0.43,0)*blue + Color(0.78,0.52,0.21,0)*amber

func draw_team(row: Array):
	for member in row:
		var region: Rect2 = member[0]
		var anchor: Vector2 = member[1]
		var width: float = member[2]
		var height := width * region.size.y / region.size.x
		var rect := Rect2(anchor - Vector2(width * 0.5, height), Vector2(width, height))
		draw_set_transform(anchor - Vector2(0, 5), 0, Vector2(width * 0.51, 9))
		draw_circle(Vector2.ZERO, 1.0, Color(0.01, 0.01, 0.02, 0.78), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect_region(TEAM, rect, region, room_tint(anchor.x))

func _draw():
	var feet := Vector2(round(x), FLOOR_Y)
	var h := [687,663,670,655][frame] as int
	var size := Vector2(543.0 * BODY_HEIGHT / h, BODY_HEIGHT)
	var crop := Rect2(frame * 543, 704 - h, 543, h)
	var uv := crop.position / WALK.get_size()
	var span := crop.size / WALK.get_size()
	var warm := light_strength(feet.x, MACHINE_LIGHT, LIGHT_RADIUS)
	var cool := light_strength(feet.x, CEILING, 630.0) * (1.0 - warm * 0.8)
	lighting.set_shader_parameter("feet", feet)
	lighting.set_shader_parameter("body_size", size)
	lighting.set_shader_parameter("atlas_rect", Vector4(uv.x, uv.y, span.x, span.y))
	lighting.set_shader_parameter("facing", float(facing))
	lighting.set_shader_parameter("warm_strength", warm)
	lighting.set_shader_parameter("cool_strength", cool)
	lighting.set_shader_parameter("flash", pulse)
	var point := target()
	var beat := 0.5+0.5*sin(elapsed*3.6)
	if phase < EXIT:
		for i in range(10,0,-1):
			draw_circle(point, i*7.0,Color(AMBER,0.022+0.016*beat))
		draw_arc(point,32+beat*5,0,TAU,48,Color(AMBER,0.58),2,true)
		if phase == CHECK:
			draw_circle(METER,6,AMBER)
	draw_team(BACK_ROW)
	draw_set_transform(feet,0,Vector2(facing,1))
	draw_texture_rect_region(WALK,Rect2(Vector2(-size.x/2,-size.y),size),crop,room_tint(feet.x))
	draw_set_transform(Vector2.ZERO)
	draw_team(FRONT_ROW)
	if badge.visible:
		return
	if phase == END:
		draw_rect(Rect2(0,0,1860,846),Color(0.01,0.02,0.05,0.8))
		caption(365,"Хаалганы цаана хэн нэгэн байна.",43,PALE)
		caption(428,"Машин 20 жилийн дараахаас дохио хүлээн авлаа.",29,AMBER)
		caption(535,"R   Дахин эхлэх         Esc   Гарах",24,PALE)
	else:
		var exit_task := "Хаалгаар гар" if door.state == door.OPEN else "Баруун талын хаалганы уншигчид картаа уншуул"
		var tasks := ["Чулууг шалга","Хэмжигчийн заалтыг унш","Машин руу буцаж дохиог сонс",exit_task]
		var notes := ["ТУРШИЛТЫН ТАНХИМ","Чулуу лугшиж эхэллээ.","Дохио 20 жилийн дараахаас ирж байна.","Дохио хүлээн авлаа."]
		caption(46,notes[phase],25,AMBER)
		caption(85,tasks[phase] if door.message.is_empty() else door.message,31,PALE)
		draw_rect(Rect2(0,786,1860,60),Color(0.016,0.024,0.04,0.88))
		if door.busy():
			caption(824,"ICARUS    /    Хамгаалалтын хаалга",24,AMBER)
			return
		var index := nearby_badge()
		for member in TEAM_MEMBERS:
			if badge.collected.has(member[3]):
				continue
			var pos: Vector2 = member[1] - Vector2(0, member[2]*member[0].size.y/member[0].size.x + 22)
			if index == member[3]:
				draw_circle(pos,20,Color("101522"))
				draw_arc(pos,20,0,TAU,32,AMBER,2,true)
				draw_string(font,pos+Vector2(-7,8),"E",HORIZONTAL_ALIGNMENT_LEFT,-1,23,AMBER)
			else:
				draw_circle(pos,10,Color(AMBER,0.1+0.12*beat))
				draw_circle(pos,3.5,Color(AMBER,0.6+0.4*beat))
		var action := "E   Үнэмлэх үзэх" if index >= 0 else ""
		if door.in_range(x):
			action += "       Space   Карт уншигч"
		elif nearby():
			action += ("       Space   " if index >= 0 else "E   ") + tasks[phase]
		elif index < 0:
			action = "Баруун талын хаалганд ойрт" if phase == EXIT else ("Дахиад ойрт" if hint > 0 else "Гэрэлтсэн цэгт ойрт")
		var count := "I   Үнэмлэх %d/%d" % [badge.collected.size(),TEAM_MEMBERS.size()]
		caption(824,"A / D   Алхах          "+action+"          "+count+"          R   Дахин эхлэх          Esc   Гарах",24,AMBER if nearby() or door.in_range(x) or index >= 0 else PALE)
	if pulse > 0:
		draw_rect(Rect2(0,0,1860,846),Color(0.66,0.8,1,pulse*0.12))
