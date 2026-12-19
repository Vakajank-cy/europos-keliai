extends CanvasLayer
## Mygtukai ekrane telefonams ir planšetėms (rodomi tik jutikliniame ekrane).
## On-screen buttons for phones and tablets. They press the same actions as the keyboard,
## so the truck, plane and menus work without changes.

const LEFT := [
	# action, label, x from left, y from bottom, size
	["steer_left", "◀", 40, 50, 170],
	["steer_right", "▶", 240, 50, 170],
]
const RIGHT := [
	# action, label, x from right, y from bottom, size
	["accel", "▲", 420, 250, 160],
	["brake", "▼", 420, 60, 160],
	["handbrake", "P", 610, 70, 120],
	["horn", "H", 620, 230, 100],
]
const SIDE := [
	# action, label, column, row (small buttons on the left, under the info panel)
	["pause", "II", 0, 0],
	["interact", "E", 0, 1],
	["camera", "C", 0, 2],
	["bigmap", "M", 0, 3],
	["lights", "L", 0, 4],
	["help", "?", 1, 0],
	["pick1", "1", 1, 1],
	["pick2", "2", 1, 2],
	["pick3", "3", 1, 3],
	["reset", "R", 1, 4],
]

var _buttons: Array = []
## true when the on-screen buttons are shown (the keyboard help is then hidden)
var active := false


func _ready() -> void:
	layer = 50
	if not (OS.has_environment("EK_TOUCH") or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		return
	active = true
	for b in LEFT:
		_add(b[0], b[1], b[4], func(sz: Vector2) -> Vector2: return Vector2(b[2], sz.y - b[3] - b[4]))
	for b in RIGHT:
		_add(b[0], b[1], b[4], func(sz: Vector2) -> Vector2: return Vector2(sz.x - b[2] - b[4], sz.y - b[3] - b[4]))
	for b in SIDE:
		_add(b[0], b[1], 80, func(_sz: Vector2) -> Vector2: return Vector2(40 + b[2] * 95, 340 + b[3] * 95))
	get_viewport().size_changed.connect(_place)
	_place()


func _add(action: String, label: String, size: int, pos_fn: Callable) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var btn := TouchScreenButton.new()
	btn.action = action
	btn.passby_press = action.begins_with("steer") or action == "accel" or action == "brake"
	btn.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS if OS.has_environment("EK_TOUCH") else TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
	btn.texture_normal = _circle(size, Color(1, 1, 1, 0.16))
	btn.texture_pressed = _circle(size, Color(1, 1, 1, 0.38))
	var shape := CircleShape2D.new()
	shape.radius = size / 2.0
	btn.shape = shape
	btn.shape_centered = true
	var text := Label.new()
	text.text = label
	text.size = Vector2(size, size)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", int(size * 0.36))
	text.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(text)
	add_child(btn)
	_buttons.append([btn, pos_fn])


func _place() -> void:
	# Positions are worked out for a 1920 × 1080 screen and scaled to the real one.
	var real := get_viewport().get_visible_rect().size
	var s := clampf(minf(real.x / 1920.0, real.y / 1080.0), 0.3, 3.0)
	var sz := real / s
	for pair in _buttons:
		pair[0].scale = Vector2(s, s)
		pair[0].position = pair[1].call(sz) * s


func _circle(size: int, color: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(size, size) / 2.0
	var r := size / 2.0 - 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= r:
				var a := clampf(r - d, 0.0, 1.0)
				var edge := 1.0 if d > r - 4.0 else 0.0
				img.set_pixel(x, y, Color(color.r, color.g, color.b, color.a * a + edge * 0.25))
	return ImageTexture.create_from_image(img)
