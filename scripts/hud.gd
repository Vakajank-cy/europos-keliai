extends CanvasLayer
## Ekrano sąsaja: pinigai, kuras, spidometras, žemėlapis, meniu, pranešimai.

const MINIMAP = preload("res://scripts/minimap.gd")
const SPEEDO = preload("res://scripts/speedo.gd")
const BIGMAP = preload("res://scripts/bigmap.gd")

var main
var minimap
var speedo
var bigmap
var _money: Label
var _clock: Label
var _fuel_bar: ProgressBar
var _fuel_lbl: Label
var _dmg_bar: ProgressBar
var _dmg_lbl: Label
var _stats: Label
var _hint: Label
var _hint_box: PanelContainer
var _job: Label
var _job_box: PanelContainer
var _toast: Label
var _toast_t := 0.0
var _menu: PanelContainer
var _menu_box: VBoxContainer
var _menu_scroll: ScrollContainer
var _help: PanelContainer
var _loading: ColorRect
var _fat_bar: ProgressBar
var _flash: ColorRect
var _flash_a := 0.0
var _tired: ColorRect
var mirror_vp: SubViewport
var mirror_cam: Camera3D
var _mirror_box: PanelContainer
var _loading_lbl: Label


func _panel_style(alpha := 0.78) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.10, alpha)
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _label(text: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 3)
	return l


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(170, 12)
	b.show_percentage = false
	b.max_value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.15)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(6)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _anchor(c: Control, preset: int, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


func setup(m) -> void:
	main = m
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# --- kairė viršus: būsena
	var st := PanelContainer.new()
	st.add_theme_stylebox_override("panel", _panel_style())
	st.position = Vector2(16, 16)
	root.add_child(st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	st.add_child(v)
	_money = _label("4 000 €", 30, Color(1.0, 0.80, 0.30))
	v.add_child(_money)
	_clock = _label("08:00", 16)
	v.add_child(_clock)
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 8)
	fr.add_child(_label("Kuras", 15, Color(0.85, 0.88, 0.92)))
	_fuel_bar = _bar(Color(0.95, 0.76, 0.30))
	fr.add_child(_fuel_bar)
	_fuel_lbl = _label("0 L", 15)
	fr.add_child(_fuel_lbl)
	v.add_child(fr)
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 8)
	dr.add_child(_label("Žala ", 15, Color(0.85, 0.88, 0.92)))
	_dmg_bar = _bar(Color(0.91, 0.28, 0.23))
	dr.add_child(_dmg_bar)
	_dmg_lbl = _label("0 %", 15)
	dr.add_child(_dmg_lbl)
	v.add_child(dr)
	var fr2 := HBoxContainer.new()
	fr2.add_theme_constant_override("separation", 8)
	fr2.add_child(_label("Nuovargis", 15, Color(0.85, 0.88, 0.92)))
	_fat_bar = _bar(Color(0.55, 0.6, 1.0))
	_fat_bar.custom_minimum_size = Vector2(130, 12)
	fr2.add_child(_fat_bar)
	v.add_child(fr2)
	_stats = _label("", 14, Color(0.8, 0.84, 0.9))
	v.add_child(_stats)
	# --- dešinė viršus: žemėlapis
	minimap = MINIMAP.new()
	minimap.main = main
	minimap.custom_minimum_size = Vector2(250, 250)
	_anchor(minimap, Control.PRESET_TOP_RIGHT, -266, 16, -16, 266)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	# --- dešinė apačia: spidometras
	speedo = SPEEDO.new()
	speedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(speedo, Control.PRESET_BOTTOM_RIGHT, -266, -266, -16, -16)
	root.add_child(speedo)
	# --- viršus centras: užuomina ir užsakymas
	var top := VBoxContainer.new()
	_anchor(top, Control.PRESET_CENTER_TOP, -260, 16, 260, 16)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	_job_box = PanelContainer.new()
	_job_box.add_theme_stylebox_override("panel", _panel_style())
	_job = _label("", 16)
	_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job_box.add_child(_job)
	_job_box.visible = false
	top.add_child(_job_box)
	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel", _panel_style(0.65))
	_hint = _label("", 17)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_box.add_child(_hint)
	top.add_child(_hint_box)
	# --- pranešimai
	_toast = _label("", 22, Color(1, 0.95, 0.8))
	_anchor(_toast, Control.PRESET_CENTER, -300, -170, 300, -130)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	# --- meniu
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", _panel_style(0.92))
	_anchor(_menu, Control.PRESET_CENTER, -280, -200, 280, -100)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false
	root.add_child(_menu)
	# a long menu scrolls instead of growing past the screen edge
	_menu_scroll = ScrollContainer.new()
	_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_menu.add_child(_menu_scroll)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 8)
	_menu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_scroll.add_child(_menu_box)
	# --- pagalba
	_help = PanelContainer.new()
	_help.add_theme_stylebox_override("panel", _panel_style(0.85))
	_anchor(_help, Control.PRESET_BOTTOM_LEFT, 16, -16, 16, -16)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_help)
	if TouchControls.active:
		_help.visible = false
	_help.add_child(_label("VALDYMAS\nW / S – greitis / stabdys, atbulinė\nA / D – vairas    Tarpas – rankinis\nE – miesto / degalinės meniu\nC – kamera    L – žibintai    H – signalas    V – veidrodis\nZ / X – posūkių rodikliai    B – avarinė    U – radijas\nJ – įmonė, bankas, įgūdžiai    Esc – pauzė\nM – Europos žemėlapis    N – mini žemėlapio mastelis\nR – apversti sunkvežimį    T – pagalba kelyje\nK – kruizo kontrolė    PgUp / PgDn – kruizas ±5 km/h\nG – kelionių žurnalas    F12 – nuotrauka\nPelės dešinys mygtukas – sukti kamerą\nRatukas – priartinti    F1 – slėpti šį langą", 15))
	# --- galinio vaizdo veidrodis
	_mirror_box = PanelContainer.new()
	var msb := _panel_style(0.9)
	msb.content_margin_left = 4
	msb.content_margin_right = 4
	msb.content_margin_top = 4
	msb.content_margin_bottom = 4
	msb.set_corner_radius_all(18)
	_mirror_box.add_theme_stylebox_override("panel", msb)
	_anchor(_mirror_box, Control.PRESET_CENTER_TOP, -215, 86, 215, 86)
	_mirror_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mirror_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mirror_box)
	mirror_vp = SubViewport.new()
	mirror_vp.size = Vector2i(420, 140)
	mirror_vp.msaa_3d = Viewport.MSAA_DISABLED
	mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(mirror_vp)
	mirror_cam = Camera3D.new()
	mirror_cam.fov = 38.0
	mirror_cam.near = 0.3
	mirror_cam.far = 1500.0
	mirror_vp.add_child(mirror_cam)
	mirror_cam.current = true
	var mtex := TextureRect.new()
	mtex.texture = mirror_vp.get_texture()
	mtex.flip_h = true
	mtex.custom_minimum_size = Vector2(420, 140)
	mtex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mirror_box.add_child(mtex)
	# --- blyksnis (greičio kamera) ir nuovargis
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(_flash, Control.PRESET_FULL_RECT, 0, 0, 0, 0)
	root.add_child(_flash)
	_tired = ColorRect.new()
	_tired.color = Color(0, 0, 0, 0)
	_tired.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(_tired, Control.PRESET_FULL_RECT, 0, 0, 0, 0)
	root.add_child(_tired)
	# --- didelis žemėlapis
	bigmap = BIGMAP.new()
	bigmap.main = main
	_anchor(bigmap, Control.PRESET_FULL_RECT, 0, 0, 0, 0)
	bigmap.visible = false
	root.add_child(bigmap)
	# --- krovimas
	_loading = ColorRect.new()
	_loading.color = Color(0.04, 0.05, 0.07)
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_loading)
	_loading_lbl = _label(tr("ROADS OF EUROPE\n\nKraunamas Europos žemėlapis..."), 30, Color(1.0, 0.80, 0.30))
	_loading_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading.add_child(_loading_lbl)


func show_loading(text: String) -> void:
	_loading.visible = true
	_loading_lbl.text = "ROADS OF EUROPE\n\n" + text


func hide_loading() -> void:
	_loading.visible = false


func set_mirror(on: bool) -> void:
	_mirror_box.visible = on
	mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED


func mirror_on() -> bool:
	return _mirror_box.visible


func flash() -> void:
	_flash_a = 0.85


func set_tired(v: float) -> void:
	_tired.color = Color(0, 0, 0, v)


func update_fatigue(f: float) -> void:
	_fat_bar.value = f


func update_stats(money: int, clock: String, fuel: float, tank: float, dmg: float, info: String) -> void:
	_money.text = _fmt(money) + " €"
	_money.add_theme_color_override("font_color", Color(1.0, 0.80, 0.30) if money >= 0 else Color(1.0, 0.4, 0.35))
	_clock.text = clock
	_fuel_bar.value = fuel / tank * 100.0
	_fuel_lbl.text = "%d L" % int(fuel)
	var low := fuel / tank < 0.15
	_fuel_lbl.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if low else Color.WHITE)
	_dmg_bar.value = dmg
	_dmg_lbl.text = "%d %%" % int(dmg)
	_stats.text = info


func update_speed(kmh: float, gear: int, rpm: float, fuel_frac: float, limit: int) -> void:
	speedo.kmh = kmh
	speedo.gear = gear
	speedo.rpm = rpm
	speedo.fuel = fuel_frac
	speedo.limit = limit
	speedo.queue_redraw()


func toggle_bigmap() -> void:
	if bigmap.visible:
		bigmap.visible = false
	else:
		bigmap.open()


func set_hint(t: String) -> void:
	_hint.text = t
	_hint_box.visible = t != ""


func set_job(t: String) -> void:
	_job.text = t
	_job_box.visible = t != ""


func toast(t: String) -> void:
	_toast.text = t
	_toast.modulate.a = 1.0
	_toast_t = 3.5


func toggle_help() -> void:
	_help.visible = not _help.visible


func is_menu_open() -> bool:
	return _menu.visible


## items: [[tekstas, Callable arba false], ...]
func open_menu(title: String, items: Array) -> void:
	for c in _menu_box.get_children():
		_menu_box.remove_child(c)
		c.queue_free()
	var t := _label(title, 26, Color(1.0, 0.80, 0.30))
	_menu_box.add_child(t)
	for it in items:
		if typeof(it[1]) != TYPE_CALLABLE:
			var l := _label(it[0], 16, Color(0.8, 0.84, 0.9))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_menu_box.add_child(l)
			continue
		var b := Button.new()
		b.text = it[0]
		b.add_theme_font_size_override("font_size", 18)
		b.custom_minimum_size = Vector2(0, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(it[1])
		_menu_box.add_child(b)
	var close := Button.new()
	close.text = "Uždaryti  (E)"
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(close_menu)
	_menu_box.add_child(close)
	_menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fit_menu.call_deferred()


## The menu is as tall as its content, but never taller than the screen.
func _fit_menu() -> void:
	var want := _menu_box.get_combined_minimum_size().y
	var room := _menu.get_viewport_rect().size.y - 70.0
	_menu_scroll.custom_minimum_size = Vector2(530, minf(want, room))
	_menu_scroll.scroll_vertical = 0
	_menu.reset_size()
	_menu.position = (_menu.get_viewport_rect().size - _menu.size) * 0.5


func close_menu() -> void:
	_menu.visible = false


func _process(dt: float) -> void:
	if _flash_a > 0.0:
		_flash_a = maxf(0.0, _flash_a - dt * 2.5)
		_flash.color = Color(1, 1, 1, _flash_a)
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)


static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = Lang.sep() + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
