extends Node2D

const ROOM = preload("res://hall.png")
const WALK = preload("res://walk.png")
const TEAM = preload("res://team.png")
# Sprite bounds, floor contact and width in room pixels. Front row overlaps feet.
const BACK_ROW = [
	[Rect2(32, 88, 960, 184), Vector2(202, 729), 318.0],
	[Rect2(200, 300, 732, 380), Vector2(827, 726), 248.0],
	[Rect2(72, 1155, 740, 370), Vector2(1590, 735), 254.0],
]
const FRONT_ROW = [
	[Rect2(82, 925, 824, 214), Vector2(449, 776), 273.0],
	[Rect2(27, 720, 966, 177), Vector2(1150, 779), 331.0],
]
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
enum {SCAN, CHECK, RETURN, END}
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
	add_child(audio)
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
	return METER if phase == CHECK else STONE

func nearby() -> bool:
	return absf(x-target().x) < 160

func interact():
	if phase == END:
		return
	if not nearby():
		hint = 1.5
		return
	phase += 1
	hint = 0
	pulse = 1
	tone([0,315,180,65][phase])
	queue_redraw()

func _unhandled_key_input(event: InputEvent):
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_E, KEY_SPACE: interact()
		KEY_R: reset()
		KEY_ESCAPE: get_tree().quit()

func _process(delta):
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	advance(int(right)-int(left), delta)

func advance(direction: int, delta: float):
	elapsed += delta
	pulse = maxf(0,pulse-delta*1.4)
	hint = maxf(0,hint-delta)
	var old := x
	if phase != END:
		x = clampf(x+direction*SPEED*delta,125,1735)
	frame = 0
	if x != old:
		facing = direction
		distance += absf(x-old)
		frame = [1,2,3,2][int(distance/42)%4]
	queue_redraw()

func caption(y: float, message: String, size: int, color: Color):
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
	if phase != END:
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
	if phase == END:
		draw_rect(Rect2(0,0,1860,846),Color(0.01,0.02,0.05,0.8))
		caption(365,"Хаалганы цаана хэн нэгэн байна.",43,PALE)
		caption(428,"Машин 20 жилийн дараахаас дохио хүлээн авлаа.",29,AMBER)
		caption(535,"R   Дахин эхлэх         Esc   Гарах",24,PALE)
	else:
		var tasks := ["Чулууг шалга","Хэмжигчийн заалтыг унш","Машин руу буцаж дохиог сонс"]
		var notes := ["ТУРШИЛТЫН ТАНХИМ","Чулуу лугшиж эхэллээ.","Дохио 20 жилийн дараахаас ирж байна."]
		caption(46,notes[phase],25,AMBER)
		caption(85,tasks[phase],31,PALE)
		draw_rect(Rect2(0,786,1860,60),Color(0.016,0.024,0.04,0.88))
		var action: String = "E   "+tasks[phase] if nearby() else ("Дахиад ойрт" if hint>0 else "Гэрэлтсэн цэгт ойрт")
		caption(824,"A / D   эсвэл   ← →    Алхах               "+action+"               R   Дахин эхлэх               Esc   Гарах",25,AMBER if nearby() else PALE)
	if pulse > 0:
		draw_rect(Rect2(0,0,1860,846),Color(0.66,0.8,1,pulse*0.12))
