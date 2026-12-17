extends ColorRect

const MUNGUNTSOOJ := 2  # 03-munguntsooj.png, third row in team.png
const READER_X := 1577.0
const STAND_X := 1490.0
const RELEASE_DELAY := 0.38
const SWING_TIME := 1.18
enum {LOCKED, APPROACH, OPENING, OPEN}

var state := LOCKED
var progress := 0.0
var clock := 0.0
var message := ""
var feedback := 0.0
var panel := ShaderMaterial.new()

func _ready():
	position = Vector2(1530,124)
	size = Vector2(330,615)
	show_behind_parent = true
	mouse_filter = MOUSE_FILTER_IGNORE
	panel.shader = preload("res://security_door.gdshader")
	panel.set_shader_parameter("hall", preload("res://door.png"))
	panel.set_shader_parameter("stairs", preload("res://stairwell.png"))
	material = panel

func reset():
	state = LOCKED
	progress = 0
	clock = 0
	message = ""
	feedback = 0
	panel.set_shader_parameter("unlocked", false)
	panel.set_shader_parameter("opening", 0.0)
	panel.set_shader_parameter("denied", 0.0)

func in_range(x: float) -> bool:
	# The reader and the entire doorway are usable, clear of the machine at x < 1438.
	return state == LOCKED and x >= READER_X - 135 and x <= 1788

func busy() -> bool:
	return state == APPROACH or state == OPENING

func reject(empty: bool):
	feedback = 2.5
	message = "Эхлээд ажилтны үнэмлэх олно уу." if empty else "Нэвтрэх эрхгүй. Ерөнхий инженерийн үнэмлэх шаардлагатай."
	panel.set_shader_parameter("denied", 1.0)

func read_card(index: int):
	if state != LOCKED:
		return
	if index != MUNGUNTSOOJ:
		reject(false)
		return
	feedback = 0
	panel.set_shader_parameter("denied", 0.0)
	state = APPROACH
	message = "Үнэмлэх шалгаж байна…"

func advance(x: float, delta: float):
	if feedback > 0:
		feedback = maxf(0, feedback - delta)
		panel.set_shader_parameter("denied", maxf(0, feedback - 2.0) * 2.0)
		if feedback == 0:
			message = ""
	if state == APPROACH and is_equal_approx(x, STAND_X):
		state = OPENING
		panel.set_shader_parameter("unlocked", true)
		message = "С. Мөнгөнцоож · Нэвтрэх эрх баталгаажлаа."
	elif state == OPENING:
		clock += delta
		progress = smoothstep(RELEASE_DELAY, RELEASE_DELAY + SWING_TIME, clock)
		panel.set_shader_parameter("opening", progress)
		if progress >= 1.0:
			state = OPEN
			message = "Хаалга нээгдлээ."
			feedback = 1.8
