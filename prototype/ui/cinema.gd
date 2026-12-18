extends Node2D
## In-engine cutscenes. One clock controls every cut, cel and sound cue.
## The campaign owns input and advances the clock only while the film plays.

const Actor = preload("res://actors/actor.gd")
const Hall = preload("res://hall.gd")
const TEAM_ALIVE = preload("res://art/colleagues.png")
const STAIR = preload("res://art/stair_old.png")
const FUTURE = preload("res://art/hall_old.png")
const TUNNEL = preload("res://art/tunnel.png")
const RIDGE = preload("res://art/ridge.png")
const YOUNG = preload("res://art/scientist-01-sheet-v3b.png")
const OLDER = preload("res://art/scientist-02-sheet-v2.png")
const STONE = preload("res://art/energy-stone-v1.png")
const SCREEN := Rect2(0,0,1860,846)
const GOLD := Color("ffd492")
const IVORY := Color("e6e4da")
const NIGHT := Color("030509")
const DURATION := {"intro":7.8, "jump":8.2, "video":6.8, "kill":6.5, "ending":21.0}
const CUES := {
	"intro":[[0.0,"door",0.7],[0.8,"step",0.6],[1.18,"step",0.5],[1.56,"step",0.4],
		[1.94,"step",0.3],[2.32,"step",0.2],[2.70,"step",0.1],[3.08,"step",0.0],
		[3.46,"step",-0.1],[4.12,"breath"],[6.6,"pipe",-0.8]],
	"jump":[[0.0,"jump"],[3.04,"alarm",0.4],[4.63,"impact"],[6.8,"breath"]],
	"video":[[0.0,"recording"],[1.1,"hurt",-0.4],[1.93,"buzz"],[3.24,"power"],
		[3.94,"impact"],[5.6,"buzz"]],
	"kill":[[0.16,"breath"],[1.48,"step",-0.4],[2.29,"kill"],[3.68,"breath",0.35]],
	"ending":[[0.22,"sprint",-0.6],[0.47,"sprint",-0.4],[0.72,"sprint",-0.4],
		[0.97,"sprint",-0.3],[1.22,"sprint",-0.2],[1.47,"sprint",-0.1],
		[1.91,"step"],[2.28,"step"],[2.65,"step"],[3.0,"stone"],[5.27,"end"],
		[12.45,"metal_step"],[13.18,"power"],[14.48,"stone"],[16.67,"jump"]]
}

var _id := ""
var _t := 0.0
var _audio
var _next := 0
var _scale := 1.0
var _offset := Vector2.ZERO
var _sampler := Actor.new()
var _film := ShaderMaterial.new()


func _init():
	_sampler.hide()
	add_child(_sampler)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float tape;
float hash21(vec2 uv) {
	vec3 v = fract(vec3(uv.xyx) * vec3(.1031,.1030,.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float grain = hash21(floor(FRAGCOORD.xy) + floor(clock*19.)*7.) - 0.5;
	vec3 c = COLOR.rgb;
	if (tape > .0) {
		float mono = dot(c,vec3(.26,.63,.11));
		vec3 crt = vec3(.77,1.01,.99)*(mono*1.25+.04);
		// The relay lever survives a nearly monochrome tape transfer.
		float red = smoothstep(.15,.46,c.r-c.g);
		c = mix(crt,c,.11+red*.72);
		float roll = abs(fract(SCREEN_UV.y - clock*.36)-.25);
		c += .07*(1.-smoothstep(.0,.06,roll));
		c *= .92 + .08*sin(FRAGCOORD.y*2.3);
	}
	c *= 1.0 - .69*smoothstep(.085,.49,dot(p,p));
	COLOR.rgb = c + grain * (.021 + tape*.095);
}
"""
	_film.shader = shader
	material = _film


func begin(id: String, sound) -> void:
	_id = id
	_next = 0
	_t = 0
	_audio = sound
	visible = true
	_film.set_shader_parameter("tape",1.0 if id == "video" else 0.0)
	tick(0.0)


func tick(dt: float) -> bool:
	if not DURATION.has(_id):
		return true
	_t += dt
	var cues: Array = CUES[_id]
	while _next < cues.size() and _t >= cues[_next][0]:
		var cue: Array = cues[_next]
		if _audio != null:
			_audio.cue(cue[1],cue[2] if cue.size() > 2 else 0.0)
		_next += 1
	_film.set_shader_parameter("clock",_t)
	queue_redraw()
	return _t >= DURATION[_id]


func _draw():
	if not DURATION.has(_id):
		return
	draw_rect(SCREEN,NIGHT)
	match _id:
		"intro": _intro()
		"jump": _jump()
		"video": _video()
		"kill": _kill()
		"ending": _ending()
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,0,1860,58), Color.BLACK)
	draw_rect(Rect2(0,788,1860,58), Color.BLACK)
	var duration: float = DURATION[_id]
	var opacity := smoothstep(0.0,0.44,_t)*(1.0-smoothstep(duration-0.54,duration,_t))
	if opacity < 1.0:
		draw_rect(SCREEN,Color(Color.BLACK,1.0-opacity))


func _room(image: Texture2D, focus: Vector2, magnification: float, tint := Color.WHITE, shake := 0.0):
	_scale = magnification
	_offset = SCREEN.get_center() - focus * _scale
	_offset.x = clampf(_offset.x,1860*(1-_scale),0)
	_offset.y = clampf(_offset.y,846*(1-_scale),0)
	_offset += Vector2(sin(196*_t),cos(129*_t)) * shake
	_world()
	draw_texture_rect(image,SCREEN,false,tint)


func _world():
	draw_set_transform(_offset,0,Vector2.ONE*_scale)


func _player(chapter: int, x: float, state: String, facing: int, time: float, y := 742.0,
		tint := Color.WHITE, size := 1.0):
	# Sample the same atlas, pivot and timing as the playable controller. Draw
	# the sampled cel here so glass, flash and the other actors can interleave.
	_sampler.pose(chapter,state,facing,time)
	var frame := _sampler._cel
	var feet := _offset + Vector2(x,y)*_scale
	draw_set_transform(feet,0,Vector2(70,8)*_scale*size)
	draw_circle(Vector2.ZERO,1.0,Color(0.01,0.01,0.025,0.64*tint.a))
	draw_set_transform(feet,0,Vector2(facing,1)*_scale*size)
	draw_texture_rect_region(frame.atlas,frame.footprint,frame.region,tint)
	_world()
	if state == "stone":
		_glow(Vector2(x,y)+_sampler.emitter*size,65,GOLD,0.54)


func _glow(point: Vector2, radius: float, color: Color, strength: float):
	for i in range(32,0,-1):
		var ratio := float(i)/32
		draw_circle(point,radius*ratio,Color(color,0.095*strength*(1-ratio)))


func _flash(color: Color, strength: float):
	draw_set_transform(Vector2.ZERO)
	draw_rect(SCREEN,Color(color,clampf(strength,0,1)))
	_world()


func _text(line: String, y: int, size: int, color: Color, alpha: float):
	if alpha <= 0:
		return
	draw_set_transform(Vector2.ZERO)
	for dy in [3,0]:
		var ink := Color(color,alpha) if dy == 0 else Color(NIGHT,0.95*alpha)
		draw_string(ThemeDB.fallback_font,Vector2(0,y+dy),line,HORIZONTAL_ALIGNMENT_CENTER,1860,size,ink)
	_world()


func _window(start: float, end: float) -> float:
	return smoothstep(start,start+0.25,_t)*(1.0-smoothstep(end-0.25,end,_t))


func _subtitle(line: String, start: float, end: float):
	_text(line,743,39,IVORY,_window(start,end))


func _chapter(number: String, line: String, alpha: float):
	draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	var ink := Color(GOLD,alpha)
	draw_line(Vector2(137,246),Vector2(208,246),ink,2)
	draw_string(font,Vector2(232,256),number,HORIZONTAL_ALIGNMENT_LEFT,-1,29,ink)
	draw_string(font,Vector2(132,333),line,HORIZONTAL_ALIGNMENT_LEFT,-1,61,Color(IVORY,alpha))
	_world()


func _intro():
	var p := smoothstep(0,4.5,_t)
	var light := lerpf(0.52,1.04,p)
	_room(STAIR,Vector2(1440,515).lerp(Vector2(930,449),p),1.46-0.43*p,
		Color(light*0.85,light*0.94,light))
	var x := lerpf(1612,824,clampf((_t-0.4)/3.4,0,1))
	var act := "walk" if _t < 3.8 else ("gesture" if _t > 4.08 and _t < 5.6 else "idle")
	_player(1,x,act,-1,_t-(4.08 if act=="gesture" else 0.4))
	_glow(Vector2(1722,368),193,GOLD,0.29+0.12*sin(_t*12))
	_chapter("I   БҮЛЭГ","Буцах зам",_window(0.67,4.8))
	_subtitle("Би энд юу хийх гэж ирсэн билээ?",4.42,7.43)


func _charge(t: float):
	var center := Vector2(1194,480)
	var intensity := smoothstep(0.1,2.08,t)
	_glow(center,350,GOLD,0.08+intensity*0.55)
	_glow(Vector2(1278,555),85+170*intensity,IVORY,0.2+intensity)
	for i in 19:
		var phi := TAU * i / 19.0 + t * (0.3 + intensity) + sin(i)*0.33
		var radius := 110 + 8*sin(i*74)
		draw_arc(center,radius,phi,phi+0.15+intensity*0.17,11,Color(GOLD,0.54*intensity),2+i%4,true)
	for i in 64:
		var dir := Vector2.from_angle(i * 2.41)
		var point := center + dir * (60 + fposmod(i*73.0-t*219,470))
		draw_line(point,point-dir*intensity*(11+i%25),Color(GOLD,0.55*intensity),1.3,true)


func _jump():
	if _t < 2.12:
		_room(FUTURE,Vector2(1160,506),1.42+_t*0.29,Color.WHITE,3*pow(_t/2.12,3))
		_player(1,1155,"interact",1,0)
		_charge(_t)
		_text("− 20    ЖИЛ",132,37,IVORY,_window(0.12,1.89))
		_flash(IVORY,smoothstep(1.96,2.08,_t))
	elif _t < 4.67:
		_room(Hall.ROOM,Vector2(875,518),1.83+(_t-2)*0.08,Color.WHITE,10*exp(-(_t-2.12)*9))
		_player(2,746,"hurt" if _t<2.61 else "idle",1,0)
		_player(1,948,"interact",-1,0)
		_charge(_t-2.3)
		_flash(IVORY,1.0-smoothstep(2.12,2.57,_t))
		_subtitle("Наашаа хар. Би чамд хэлэх ёстой…",2.45,4.64)
		_flash(Color("ecf2ff"),smoothstep(4.44,4.64,_t))
	else:
		_room(Hall.ROOM,Vector2(675,560),1.47-0.44*smoothstep(6.42,8.17,_t),Color("76819a"))
		_fallen(Hall.BACK_ROW)
		var wake := 7.64-_t
		_player(2,610,"death" if wake>0.2 else "idle",1,wake)
		_fallen(Hall.FRONT_ROW)
		_flash(NIGHT,1-smoothstep(5.66,7.08,_t)*0.86)
		_flash(IVORY,1-smoothstep(4.67,5.13,_t))
		_chapter("II   БҮЛЭГ","Цуурай",_window(5.22,8.11))


func _glass():
	draw_rect(Rect2(467,290,238,439),Color(0.15,0.3,0.43,0.16))
	for x in [467,705]:
		draw_line(Vector2(x,288),Vector2(x,731),NIGHT,11)
		draw_line(Vector2(x+5,288),Vector2(x+5,731),Color("455262"),3)
	for y in [288,713]:
		draw_line(Vector2(462,y),Vector2(711,y),NIGHT,12)
	draw_line(Vector2(516,473),Vector2(647,320),Color(IVORY,0.16),13,true)
	draw_line(Vector2(554,453),Vector2(629,369),Color(IVORY,0.09),4,true)


func _lever_plate():
	draw_rect(Rect2(961,455,68,145),Color("15181e"))
	draw_rect(Rect2(965,459,60,137),Color("484957"),false,3)
	draw_line(Vector2(1000,481),Vector2(1000,568),NIGHT,14)
	for point in [Vector2(973,470),Vector2(1014,470),Vector2(973,584),Vector2(1014,584)]:
		draw_circle(point,3,Color("22232c"))


func _lever():
	var y := lerpf(497,534,smoothstep(2.92,3.28,_t))
	draw_line(Vector2(1001,517),Vector2(978,y),Color("85837d"),8,true)
	draw_line(Vector2(964,y),Vector2(991,y),Color("bc3323"),12,true)
	draw_line(Vector2(966,y-4),Vector2(988,y-4),Color("ef9881"),1.6,true)
	_glow(Vector2(975,y),38,Color("ff491f"),0.23)


func _fallen(row:Array):
	for member in row:
		var cell:Rect2 = member[0]
		var width:float = member[2]
		var height := cell.size.y*width/cell.size.x
		draw_texture_rect_region(Hall.TEAM,Rect2(member[1]-Vector2(width*.5,height),Vector2(width,height)),cell)

func _video():
	# Missing frames separate the shove, the lever, and the discharge.
	var t := floorf(_t*12)/12
	var inset := _t>2.12 and _t<3.57
	var jolt := 7.0 if inset and _t>3.22 and _t<3.38 else 0.5
	_room(Hall.ROOM,Vector2(914,520) if inset else Vector2(930,423),2.85 if inset else 1.0,
		Color("c3cad1"),jolt)
	var crowd := [202,753,1560,394,1197]
	var members: Array = Hall.BACK_ROW + Hall.FRONT_ROW
	for i in 5:
		var collapse := t-3.93-i*0.062
		if collapse < .25:
			var c:int = [0,1,4,3,2][i]
			var recoil := collapse > -.37
			var ratio := [0.63,0.65,0.68,0.61,0.63][i] as float
			var facing := -1 if i in [2,4] else 1
			var region := Rect2(c*307,525 if recoil else 0,307,476 if recoil else 500)
			var anchor := Vector2(crowd[i],members[i][1].y)
			draw_set_transform(_offset+anchor*_scale,0,Vector2(facing,1)*_scale*ratio)
			draw_texture_rect_region(TEAM_ALIVE,Rect2(Vector2(-153,-region.size.y),region.size),region)
			_world()
		else:
			var cell: Rect2 = members[i][0]
			var w: float = members[i][2]
			var h := cell.size.y*w/cell.size.x
			draw_texture_rect_region(Hall.TEAM,Rect2(members[i][1]-Vector2(w*0.5,h),Vector2(w,h)),cell)
	var pushed := smoothstep(0.89,1.51,t)
	_player(2,683-107*pushed,"hurt" if t>0.89 and t<1.62 else "idle",1,0)
	_glass()
	_lever_plate()
	var leaving := t>1.58 and t<2.37
	var move := smoothstep(1.58,2.37,t)
	var act := "walk" if leaving else "interact"
	if t>=3.94:
		act="hurt" if t<4.86 else "idle"
	_player(1,827+48*move,act,1 if t>1.58 else -1,t-1.58)
	_lever()
	if _t>3.5:
		_glow(Vector2(1194,493),635,IVORY,_window(3.51,4.62)*0.88)
		_flash(IVORY,_window(3.72,4.43)*0.92)
	draw_set_transform(Vector2.ZERO)
	for splice in [0.05,1.91,3.49,4.35,5.81,6.54]:
		if absf(_t-splice)<0.1:
			for i in 28:
				var y := fposmod(sin(i*53+t*180)*1784,828)
				draw_rect(Rect2(i%3*42,y,1860,i%7+1),Color(IVORY,0.12+i%3*0.13))
			draw_rect(Rect2(0,242+sin(80*t)*170,1860,106),Color(NIGHT,0.74))
	if fmod(_t,1)<0.72:
		draw_circle(Vector2(119,128),9,Color("f34428"))
	draw_string(ThemeDB.fallback_font,Vector2(148,138),"КАМЕР   03",HORIZONTAL_ALIGNMENT_LEFT,-1,28,IVORY)
	var f := int(t*24.0)
	draw_string(ThemeDB.fallback_font,Vector2(1518,138),"02:17:%02d:%02d"%[17+floori(t),f%24],
		HORIZONTAL_ALIGNMENT_LEFT,-1,28,IVORY)


func _kill():
	var strike := _t-2.23
	var hit := strike-0.23
	var pull := 0.82*smoothstep(2.55,3.54,_t)+0.18*smoothstep(3.54,5.8,_t)
	var zoom := 2.53+0.27*smoothstep(0,2.35,_t)-1.07*pull
	_room(TUNNEL,Vector2(1142,499+pull*132),zoom,Color("c6cbd6"),
		19*exp(-hit*11) if hit>0 else 0.0)
	_player(1,1220,"death" if hit>=0 else "interact",-1,hit,742,Color(1.2,1.13,1.03))
	var x := lerpf(1018,1055,smoothstep(1.36,1.67,_t)) - 102*smoothstep(2.85,3.37,_t)
	var action := "idle" if strike<0 else "strike"
	if _t>1.35 and _t<1.68:
		action="walk"
	_player(2,x,action,1,maxf(0,strike),742,Color(1.25,1.12,1.08))
	if hit>0:
		_flash(Color("742023"),0.39*exp(-hit*6))
	_subtitle("Тэднийг яагаад алсан юм бэ?",0.2,2.22)
	_subtitle("«Чулууг… битгий авч гараарай.»",2.94,6.0)


# Separate details from the supplied paintings, feathered into the location.
# Pin the iris, or the glowing fissure, to a fixed point across the two cuts.
func _detail(tex: Texture2D, crop: Rect2, pin: Vector2, target: Vector2, ratio: float, opacity := 1.0):
	draw_set_transform(Vector2.ZERO)
	var rect := Rect2(target-(pin-crop.position)*ratio,crop.size*ratio)
	var uv := Rect2(crop.position/tex.get_size(),crop.size/tex.get_size())
	var stops := [0.0,0.17,0.82,1.0]
	var strength := [0.0,opacity,opacity,0.0]
	for i in 3:
		var vertices := PackedVector2Array()
		var colors := PackedColorArray()
		var coords := PackedVector2Array()
		for pair in [[i,0],[i+1,0],[i+1,1],[i,1]]:
			var unit := Vector2(stops[pair[0]],pair[1])
			vertices.push_back(rect.position+unit*rect.size)
			coords.push_back(uv.position+unit*uv.size)
			colors.push_back(Color(1.18,1.13,1.1,strength[pair[0]]))
		draw_polygon(vertices,colors,coords,tex)
	_world()


func _ending():
	if _t < 4.12:
		# Make the scale of the valley visible before closing in on his hand.
		var p := smoothstep(1.86,4.24,_t)
		_room(RIDGE,Vector2(928,423).lerp(Vector2(936,511),p),1.0+p*0.82)
		var x := 64 + minf(1.68,_t)*365 + clampf(_t-1.68,0,1.26)*195
		var act := "sprint" if _t<1.68 else ("walk" if _t<2.94 else "stone")
		_player(2,x,act,1,_t,738,Color(1.3,1.16,1.07))
		_glow(Vector2(1411,390),236,GOLD,0.16)
	elif _t < 5.69:
		_room(RIDGE,Vector2(1254,440),1.7,Color("425269"))
		var hand := Vector2(1043,409)
		_detail(STONE,Rect2(1296,8,582,798),Vector2(1545,393),hand,1.58+(_t-4.12)*0.11)
		draw_set_transform(Vector2.ZERO)
		_glow(hand,191,GOLD,0.39+0.11*sin(_t*7))
	elif _t < 8.28:
		# He still reaches for glasses twenty years after he stopped wearing them.
		var later := _t>=6.42
		_room(RIDGE,Vector2(955,483),3.18+(_t-5.69)*0.17,Color("8391ac") if later else Color.WHITE)
		var gest := _t-5.69 if not later else _t-6.08
		_player(1 if later else 2,924,"gesture",1,gest,738,Color(1.33,1.27,1.19))
		if later:
			_chapter("PARALLAX","20 жилийн дараа",_window(6.44,8.3))
	elif _t < 12.43:
		# An eye-line match cut completes the reveal. No explanatory dialogue.
		var later := _t>=10.12
		_room(STAIR if later else RIDGE,Vector2(1081,410),1.19,Color("4c5360"))
		var ratio := 2.05+(_t-8.28)*0.064
		var eye := Vector2(1578,306) if later else Vector2(1540,322)
		_detail(OLDER if later else YOUNG,Rect2(1416,0,441,760),eye,Vector2(1112,378),ratio)
	elif _t < 15.33:
		# The very same chip moves from his hand into the rebuilt mounting.
		var set_stone := _t>=13.96
		_room(FUTURE,Vector2(1192,502),1.54,Color("444955"))
		var point := Vector2(930,415)
		if set_stone:
			_detail(STONE,Rect2(673,0,632,800),Vector2(977,417),point,1.58+(_t-13.96)*0.09)
		else:
			_detail(STONE,Rect2(1296,8,582,798),Vector2(1545,393),point,1.65)
		draw_set_transform(Vector2.ZERO)
		_glow(point,197,GOLD,0.33+0.21*smoothstep(13.96,14.87,_t))
	elif _t < 18.79:
		var spin := _t-16.67
		_room(FUTURE,Vector2(1160,506),1.13+smoothstep(15.33,16.67,_t)*0.29+maxf(0,spin)*0.29,
			Color.WHITE,3*pow(maxf(0,spin)/2.12,3))
		var x := lerpf(921,1155,smoothstep(15.33,16.57,_t))
		_player(1,x,"walk" if spin<0 else "interact",1,_t-15.33)
		_charge(maxf(0,spin))
		_subtitle("Энэ удаа би та нарыг аварна.",15.4,18.37)
		_flash(IVORY,smoothstep(1.96,2.08,spin))
	else:
		# Return to the frame where the first jump cut away.
		var elapsed := _t-18.79
		_room(Hall.ROOM,Vector2(875,518),1.84+elapsed*0.08,Color.WHITE,10*exp(-elapsed*9))
		_player(2,746,"hurt" if elapsed<0.49 else "idle",1,0)
		_player(1,948,"interact",-1,0)
		_charge(maxf(0,elapsed-0.18))
		_flash(IVORY,1-smoothstep(0,0.45,elapsed))
		_subtitle("Наашаа хар. Би чамд…",19.16,20.84)
