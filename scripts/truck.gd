extends VehicleBody3D
## Transporto priemonė su tikra fizika: vilkikas (0), autobusas (1), automobilis (2).

signal crashed(amount: float)

const VMAX := 25.0              # 90 km/h
const ENGINE_PER_WHEEL := 2600.0
const TANK := 700.0

var tank := TANK
var vtype := 0                  # nustatyti prieš add_child
var eye := Vector3(0.55, 2.62, 2.82)
var dirt := 0.0
var snd_mul := 1.0
var _paint_base := Color(0.52, 0.05, 0.04)
var _dirt_t := 0.0

var fuel := 520.0
var damage := 0.0
var lights_on := false
var manual_lights := -1         # -1 auto, 0 išjungta, 1 įjungta
var speed := 0.0                # m/s pirmyn
var throttle := 0.0
var gear := 1
var rpm := 800.0
var controls_enabled := true

var _paint: StandardMaterial3D
var _head_light: SpotLight3D
var _steer_wheel: MeshInstance3D
var load_t := 0.0              # krovinio masė tonomis
var grip := 1.0
var rain_level := 0.0
var horn := false
var _hph := 0.0
var _ws_mat: ShaderMaterial
var _wipers: Array = []
var wiper_on := false
var _wiper_t := 0.0
var engine_per_wheel := ENGINE_PER_WHEEL
var ind := 0                    # 0 nėra, -1 kairė, 1 dešinė, 2 avarinė
var blink := false
var _blink_t := 0.0
var _ind_yaw := 0.0
var _click := 0.0
var _ind_l: StandardMaterial3D
var _ind_r: StandardMaterial3D
var fuel_mult := 1.0
var vmax_base := VMAX
var _head_mat: StandardMaterial3D
var _tail_mat: StandardMaterial3D
var _last_vel := Vector3.ZERO
var _crash_cool := 0.0
var _gen_pb: AudioStreamGeneratorPlayback
var _audio: AudioStreamPlayer
var _ph1 := 0.0
var _ph2 := 0.0
var _rumble := 0.0


func _ready() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	can_sleep = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	match vtype:
		1:
			mass = 11000.0
			center_of_mass = Vector3(0.0, 0.5, 0.0)
			box.size = Vector3(2.55, 2.75, 12.0)
			cs.position = Vector3(0.0, 1.85, 0.0)
			engine_per_wheel = 5500.0
			vmax_base = 27.8
			tank = 350.0
			eye = Vector3(0.75, 2.5, 5.05)
			snd_mul = 0.85
			_build_bus()
			_build_wheels([[1.05, 3.9, true], [-1.05, 3.9, true], [1.05, -2.6, false], [-1.05, -2.6, false]], 0.5, 0.3, 22.0, 200000.0, 0.6)
		2:
			mass = 1400.0
			center_of_mass = Vector3(0.0, 0.25, 0.0)
			box.size = Vector3(1.8, 1.2, 4.5)
			cs.position = Vector3(0.0, 0.85, 0.0)
			engine_per_wheel = 1500.0
			vmax_base = 36.0
			tank = 55.0
			eye = Vector3(0.37, 1.2, -0.12)
			snd_mul = 2.0
			_build_car()
			_build_wheels([[0.8, 1.35, true], [-0.8, 1.35, true], [0.8, -1.35, false], [-0.8, -1.35, false]], 0.32, 0.18, 32.0, 40000.0, 0.24)
		_:
			mass = 6500.0
			center_of_mass = Vector3(0.0, 0.3, 0.3)
			box.size = Vector3(2.5, 3.1, 7.8)
			cs.position = Vector3(0.0, 1.7, 0.25)
			_build_body()
			_build_wheels([[1.05, 2.9, true], [-1.05, 2.9, true], [1.05, -1.6, false], [-1.05, -1.6, false], [1.05, -2.9, false], [-1.05, -2.9, false]], 0.55, 0.35, 20.0, 120000.0, 0.42)
	fuel = minf(fuel, tank)
	cs.shape = box
	add_child(cs)
	_build_audio()


# ---------------------------------------------------------------- išvaizda
func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


func _cyl(r: float, h: float, pos: Vector3, rot: Vector3, mat: Material, seg := 14) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = seg
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


## Priekinis stiklas su lietaus lašais ir dviem valytuvais
func _windshield(sz: Vector2, pos: Vector3, tilt: float, p1: Vector2, p2: Vector2, blade: float, arm_mat: Material) -> void:
	_ws_mat = ShaderMaterial.new()
	_ws_mat.shader = load("res://shaders/windshield.gdshader")
	_ws_mat.set_shader_parameter("ws_size", sz)
	_ws_mat.set_shader_parameter("piv1", p1)
	_ws_mat.set_shader_parameter("piv2", p2)
	_ws_mat.set_shader_parameter("blade", blade)
	var ws := _box(Vector3(sz.x, sz.y, 0.04), pos, _ws_mat, Vector3(tilt, 0, 0))
	for pv in [p1, p2]:
		var pivot := Node3D.new()
		pivot.position = Vector3(pv.x - sz.x * 0.5, pv.y - sz.y * 0.5, 0.035)
		ws.add_child(pivot)
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(blade - 0.02, 0.025, 0.025)
		arm.mesh = am
		arm.material_override = arm_mat
		arm.position = Vector3(-blade * 0.5, 0, 0)
		pivot.add_child(arm)
		_wipers.append(pivot)


func _common_mats() -> Dictionary:
	_paint = _mat(_paint_base, 0.18, 0.55)
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.9
	_head_mat = _mat(Color(1, 1, 0.95), 0.2)
	_head_mat.emission_enabled = true
	_head_mat.emission = Color(1, 0.96, 0.85)
	_head_mat.emission_energy_multiplier = 0.3
	_tail_mat = _mat(Color(0.6, 0.02, 0.02), 0.3)
	_tail_mat.emission_enabled = true
	_tail_mat.emission = Color(1, 0.05, 0.02)
	_tail_mat.emission_energy_multiplier = 0.4
	_ind_l = _mat(Color(0.9, 0.5, 0.05), 0.3)
	_ind_l.emission_enabled = true
	_ind_l.emission = Color(1, 0.5, 0.0)
	_ind_l.emission_energy_multiplier = 0.0
	_ind_r = _ind_l.duplicate()
	var glass := _mat(Color(0.06, 0.1, 0.14, 0.35), 0.04, 0.4)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return {"dark": _mat(Color(0.07, 0.07, 0.08), 0.6), "chrome": _mat(Color(0.86, 0.87, 0.9), 0.1, 1.0), "glass": glass,
		"interior": _mat(Color(0.30, 0.29, 0.28), 0.75), "dash": _mat(Color(0.11, 0.11, 0.12), 0.55), "seat": _mat(Color(0.14, 0.15, 0.18), 0.95),
		"white": _mat(Color(0.92, 0.92, 0.9), 0.4)}


func _head_spot(pos: Vector3) -> void:
	_head_light = SpotLight3D.new()
	_head_light.position = pos
	_head_light.rotation = Vector3(-0.06, PI, 0)
	_head_light.spot_range = 90.0
	_head_light.spot_angle = 34.0
	_head_light.light_energy = 7.0
	_head_light.light_color = Color(1.0, 0.95, 0.85)
	_head_light.visible = false
	add_child(_head_light)


func _make_wheel_ctrl(pos: Vector3, tilt_deg: float, r: float, mat: Material) -> void:
	var sw := TorusMesh.new()
	sw.inner_radius = r * 0.82
	sw.outer_radius = r
	sw.rings = 32
	_steer_wheel = MeshInstance3D.new()
	_steer_wheel.mesh = sw
	_steer_wheel.material_override = mat
	_steer_wheel.position = pos
	_steer_wheel.set_meta("tilt", tilt_deg)
	add_child(_steer_wheel)
	_box(Vector3(r * 1.7, 0.035, 0.05), Vector3.ZERO, mat).reparent(_steer_wheel, false)


## Miesto / tarpmiestinis autobusas
func _build_bus() -> void:
	_paint_base = Color(0.08, 0.32, 0.62)
	var m := _common_mats()
	var dark: StandardMaterial3D = m["dark"]
	_box(Vector3(2.55, 1.1, 12.0), Vector3(0, 1.0, 0), _paint)
	_box(Vector3(2.57, 1.15, 10.6), Vector3(0, 2.15, -0.6), m["glass"])
	for z in range(0, 11):
		_box(Vector3(2.58, 1.15, 0.12), Vector3(0, 2.15, 4.6 - z * 1.06), dark)
	_box(Vector3(2.55, 0.5, 12.0), Vector3(0, 2.98, 0), m["white"])
	_box(Vector3(2.4, 0.35, 3.5), Vector3(0, 3.38, -1.0), m["white"])
	_box(Vector3(2.55, 1.0, 0.8), Vector3(0, 2.2, -5.6), _paint)
	_box(Vector3(2.55, 0.5, 0.8), Vector3(0, 1.0, 5.6), _paint)
	_windshield(Vector2(2.35, 1.55), Vector3(0, 2.2, 6.02), -0.04, Vector2(0.9, 0.04), Vector2(2.0, 0.04), 1.05, dark)
	_box(Vector3(2.2, 0.32, 0.06), Vector3(0, 3.18, 6.02), dark)
	var dest := Label3D.new()
	dest.text = "ROADS OF EUROPE"
	dest.font_size = 64
	dest.pixel_size = 0.006
	dest.modulate = Color(1.0, 0.65, 0.1)
	dest.double_sided = false
	dest.position = Vector3(0, 3.18, 6.06)
	add_child(dest)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.45, 0.2, 0.06), Vector3(0.85 * sx, 0.75, 6.03), _head_mat)
		_box(Vector3(0.3, 0.35, 0.06), Vector3(1.0 * sx, 1.0, -6.03), _tail_mat)
		var im: StandardMaterial3D = _ind_l if sx > 0.0 else _ind_r
		_box(Vector3(0.2, 0.14, 0.06), Vector3(1.12 * sx, 1.0, 6.03), im)
		_box(Vector3(0.2, 0.2, 0.06), Vector3(0.7 * sx, 1.0, -6.03), im)
		_box(Vector3(0.08, 0.4, 0.3), Vector3(1.38 * sx, 2.6, 5.85), dark)
	# durys dešinėje pusėje (-X)
	for dz in [4.9, -0.2]:
		_box(Vector3(0.05, 2.3, 1.2), Vector3(-1.285, 1.65, dz), m["glass"])
		_box(Vector3(0.06, 2.3, 0.06), Vector3(-1.29, 1.65, dz), dark)
	# salonas
	_box(Vector3(2.3, 0.5, 0.55), Vector3(0, 1.55, 5.6), m["dash"])
	_box(Vector3(0.5, 0.12, 0.5), Vector3(0.75, 1.15, 4.75), m["seat"])
	_box(Vector3(0.5, 0.8, 0.1), Vector3(0.75, 1.55, 4.5), m["seat"])
	for z in range(0, 10):
		for sx in [0.75, -0.75]:
			_box(Vector3(0.9, 0.12, 0.45), Vector3(sx, 1.0, 3.2 - z * 0.92), m["seat"])
			_box(Vector3(0.9, 0.6, 0.08), Vector3(sx, 1.3, 2.98 - z * 0.92), m["seat"])
	_box(Vector3(2.4, 0.05, 11.6), Vector3(0, 0.52, 0), m["interior"])
	_box(Vector3(2.4, 0.05, 11.6), Vector3(0, 2.72, 0), m["white"])
	_make_wheel_ctrl(Vector3(0.75, 1.75, 5.3), 25.0, 0.26, dark)
	_head_spot(Vector3(0, 0.9, 6.3))


## Lengvasis automobilis (kurjeris)
func _build_car() -> void:
	_paint_base = Color(0.85, 0.85, 0.86)
	var m := _common_mats()
	var dark: StandardMaterial3D = m["dark"]
	_box(Vector3(1.8, 0.62, 4.5), Vector3(0, 0.6, 0), _paint)
	_box(Vector3(1.62, 0.55, 2.2), Vector3(0, 1.18, -0.35), m["glass"])
	_box(Vector3(1.64, 0.07, 1.8), Vector3(0, 1.48, -0.4), _paint)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.07, 0.6, 0.08), Vector3(0.79 * sx, 1.18, 0.72), _paint)
		_box(Vector3(0.07, 0.55, 0.1), Vector3(0.79 * sx, 1.18, -1.42), _paint)
		_box(Vector3(0.4, 0.12, 0.05), Vector3(0.6 * sx, 0.72, 2.26), _head_mat)
		_box(Vector3(0.38, 0.12, 0.05), Vector3(0.62 * sx, 0.8, -2.26), _tail_mat)
		var im: StandardMaterial3D = _ind_l if sx > 0.0 else _ind_r
		_box(Vector3(0.1, 0.08, 0.05), Vector3(0.85 * sx, 0.72, 2.26), im)
		_box(Vector3(0.1, 0.08, 0.05), Vector3(0.85 * sx, 0.8, -2.26), im)
		_box(Vector3(0.12, 0.1, 0.18), Vector3(0.95 * sx, 1.05, 0.55), dark)
	_box(Vector3(1.7, 0.18, 0.06), Vector3(0, 0.45, 2.27), dark)
	_windshield(Vector2(1.5, 0.75), Vector3(0, 1.18, 0.88), -0.95, Vector2(0.35, 0.03), Vector2(0.95, 0.03), 0.5, dark)
	# salonas
	_box(Vector3(1.6, 0.25, 0.45), Vector3(0, 0.93, 0.5), m["dash"])
	for sx in [0.37, -0.37]:
		_box(Vector3(0.48, 0.1, 0.48), Vector3(sx, 0.62, -0.15), m["seat"])
		_box(Vector3(0.48, 0.65, 0.1), Vector3(sx, 0.95, -0.42), m["seat"])
	_box(Vector3(1.5, 0.1, 0.5), Vector3(0, 0.62, -1.0), m["seat"])
	_box(Vector3(1.5, 0.05, 2.2), Vector3(0, 1.43, -0.35), m["interior"])
	_make_wheel_ctrl(Vector3(0.37, 1.02, 0.32), 62.0, 0.18, dark)
	_head_spot(Vector3(0, 0.75, 2.4))


func _build_body() -> void:
	_paint = _mat(Color(0.52, 0.05, 0.04), 0.18, 0.55)
	_paint.clearcoat_enabled = true
	_paint.clearcoat = 0.9
	var dark := _mat(Color(0.07, 0.07, 0.08), 0.6)
	var chrome := _mat(Color(0.86, 0.87, 0.9), 0.1, 1.0)
	var glass := _mat(Color(0.06, 0.1, 0.14, 0.3), 0.04, 0.4)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var interior := _mat(Color(0.30, 0.29, 0.28), 0.75)
	var dash_m := _mat(Color(0.11, 0.11, 0.12), 0.55)
	var liner := _mat(Color(0.62, 0.61, 0.58), 0.9)
	var seat_m := _mat(Color(0.14, 0.15, 0.18), 0.95)
	var mirror_m := _mat(Color(0.9, 0.92, 0.95), 0.02, 1.0)
	var gauge_m := _mat(Color(0.02, 0.02, 0.03), 0.3)
	gauge_m.emission_enabled = true
	gauge_m.emission = Color(0.85, 0.9, 1.0)
	gauge_m.emission_energy_multiplier = 0.12
	var screen_m := _mat(Color(0.02, 0.03, 0.05), 0.2)
	screen_m.emission_enabled = true
	screen_m.emission = Color(0.25, 0.55, 0.9)
	screen_m.emission_energy_multiplier = 0.25
	var amber := _mat(Color(1, 0.6, 0.1), 0.3)
	amber.emission_enabled = true
	amber.emission = Color(1, 0.55, 0.05)
	amber.emission_energy_multiplier = 1.5
	_head_mat = _mat(Color(1, 1, 0.95), 0.2)
	_head_mat.emission_enabled = true
	_head_mat.emission = Color(1, 0.96, 0.85)
	_head_mat.emission_energy_multiplier = 0.3
	_ind_l = _mat(Color(0.9, 0.5, 0.05), 0.3)
	_ind_l.emission_enabled = true
	_ind_l.emission = Color(1, 0.5, 0.0)
	_ind_l.emission_energy_multiplier = 0.0
	_ind_r = _ind_l.duplicate()
	_tail_mat = _mat(Color(0.6, 0.02, 0.02), 0.3)
	_tail_mat.emission_enabled = true
	_tail_mat.emission = Color(1, 0.05, 0.02)
	_tail_mat.emission_energy_multiplier = 0.4
	# rėmas, balnas, sparnai
	_box(Vector3(1.1, 0.35, 7.6), Vector3(0, 0.6, -0.1), dark)
	_box(Vector3(1.7, 0.16, 1.3), Vector3(0, 1.12, -2.0), dark)
	_box(Vector3(0.5, 0.2, 0.5), Vector3(0, 1.25, -2.0), chrome)
	_box(Vector3(2.4, 0.3, 0.2), Vector3(0, 0.75, -3.8), dark)
	# kabina (miegamoji, aukštu stogu)
	_box(Vector3(2.5, 2.25, 3.1), Vector3(0, 2.0, 2.5), _paint)
	_box(Vector3(2.45, 0.75, 2.7), Vector3(0, 3.48, 2.3), _paint)
	_box(Vector3(2.5, 0.14, 0.45), Vector3(0, 3.18, 4.12), dark, Vector3(0.25, 0, 0))
	_windshield(Vector2(2.3, 1.1), Vector3(0, 2.52, 4.06), -0.1, Vector2(0.95, 0.04), Vector2(2.0, 0.04), 0.92, dark)
	for i in 4:
		_box(Vector3(0.22, 0.12, 0.1), Vector3(-0.6 + i * 0.4, 3.9, 3.55), amber)
	# grotelės, buferis, žibintai
	_box(Vector3(1.75, 1.0, 0.05), Vector3(0, 1.48, 4.07), dark)
	for i in 6:
		_box(Vector3(1.7, 0.05, 0.04), Vector3(0, 1.1 + i * 0.16, 4.1), chrome)
	_box(Vector3(1.85, 0.08, 0.06), Vector3(0, 2.0, 4.1), chrome)
	_box(Vector3(2.55, 0.42, 0.36), Vector3(0, 0.82, 4.1), dark)
	_box(Vector3(2.0, 0.04, 0.05), Vector3(0, 0.95, 4.29), chrome)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.5, 0.22, 0.06), Vector3(0.88 * sx, 1.05, 4.29), _head_mat)
		_box(Vector3(0.5, 0.04, 0.06), Vector3(0.88 * sx, 1.2, 4.29), _head_mat)
		_box(Vector3(0.25, 0.18, 0.06), Vector3(1.0 * sx, 0.85, -3.9), _tail_mat)
		var im: StandardMaterial3D = _ind_l if sx > 0.0 else _ind_r
		_box(Vector3(0.22, 0.14, 0.06), Vector3(1.12 * sx, 1.25, 4.29), im)
		_box(Vector3(0.18, 0.14, 0.06), Vector3(0.72 * sx, 0.85, -3.9), im)
		_box(Vector3(0.05, 0.1, 0.3), Vector3(1.265 * sx, 1.3, 3.6), im)
		# šonai: langai, durų linijos, laipteliai, sijonai
		_box(Vector3(0.05, 0.8, 1.15), Vector3(1.255 * sx, 2.5, 3.3), glass)
		_box(Vector3(0.03, 1.9, 0.03), Vector3(1.26 * sx, 2.0, 2.1), dark)
		_box(Vector3(0.45, 0.06, 0.6), Vector3(1.1 * sx, 0.95, 3.2), chrome)
		_box(Vector3(0.45, 0.06, 0.6), Vector3(1.1 * sx, 0.55, 3.2), chrome)
		_box(Vector3(0.06, 0.65, 2.2), Vector3(1.24 * sx, 0.95, 0.35), _paint)
		_box(Vector3(0.6, 0.12, 1.25), Vector3(1.05 * sx, 1.18, 2.9), dark)
		_box(Vector3(0.72, 0.1, 2.3), Vector3(1.05 * sx, 1.15, -2.25), dark)
		_box(Vector3(0.6, 0.55, 0.04), Vector3(1.05 * sx, 0.55, -3.45), dark)
		# veidrodžiai
		_box(Vector3(0.08, 0.62, 0.3), Vector3(1.52 * sx, 2.42, 3.9), dark)
		_box(Vector3(0.02, 0.56, 0.25), Vector3(1.475 * sx, 2.42, 3.9), mirror_m)
		_box(Vector3(0.3, 0.04, 0.04), Vector3(1.37 * sx, 2.7, 3.9), dark)
		_box(Vector3(0.3, 0.04, 0.04), Vector3(1.37 * sx, 2.15, 3.9), dark)
		# išmetimo vamzdžiai
		_cyl(0.11, 2.4, Vector3(1.15 * sx, 2.8, 0.78), Vector3.ZERO, chrome)
		# interjeras (matosi iš kabinos)
		_box(Vector3(0.1, 1.15, 0.1), Vector3(1.17 * sx, 2.5, 3.98), dash_m, Vector3(-0.12, 0, 0))
		_box(Vector3(0.05, 1.05, 2.8), Vector3(1.2 * sx, 1.45, 2.5), interior)
		_box(Vector3(0.12, 0.08, 2.6), Vector3(1.16 * sx, 1.98, 2.55), dash_m)
	_cyl(0.33, 1.4, Vector3(-1.0, 0.8, 0.9), Vector3(PI * 0.5, 0, 0), chrome, 20)
	_box(Vector3(0.6, 0.6, 1.0), Vector3(1.0, 0.8, 0.9), dark)
	# kabinos vidus
	_box(Vector3(2.4, 0.06, 2.9), Vector3(0, 3.07, 2.5), liner)
	_box(Vector3(2.4, 2.2, 0.08), Vector3(0, 2.0, 1.0), interior)
	_box(Vector3(2.3, 0.04, 2.9), Vector3(0, 0.98, 2.5), dash_m)
	_box(Vector3(2.3, 0.5, 0.5), Vector3(0, 1.86, 3.72), dash_m)
	_box(Vector3(2.3, 0.06, 0.62), Vector3(0, 2.1, 3.72), interior, Vector3(-0.12, 0, 0))
	_box(Vector3(0.78, 0.16, 0.36), Vector3(0.55, 2.2, 3.5), dash_m)
	for gx in [0.36, 0.74]:
		_cyl(0.105, 0.02, Vector3(gx, 2.13, 3.33), Vector3(deg_to_rad(70.0), 0, 0), gauge_m, 20)
	_box(Vector3(0.42, 0.26, 0.03), Vector3(-0.05, 2.17, 3.45), screen_m, Vector3(-0.35, 0, 0))
	_box(Vector3(0.5, 0.55, 0.5), Vector3(-0.05, 1.45, 3.2), dash_m)
	_box(Vector3(0.65, 0.04, 0.32), Vector3(0.55, 3.0, 3.75), liner, Vector3(0.25, 0, 0))
	_box(Vector3(0.65, 0.04, 0.32), Vector3(-0.55, 3.0, 3.75), liner, Vector3(0.25, 0, 0))
	for sx2 in [0.55, -0.55]:
		_box(Vector3(0.56, 0.14, 0.58), Vector3(sx2, 1.5, 2.45), seat_m)
		_box(Vector3(0.56, 0.85, 0.14), Vector3(sx2, 1.98, 2.12), seat_m, Vector3(0.15, 0, 0))
		_box(Vector3(0.32, 0.22, 0.12), Vector3(sx2, 2.55, 2.06), seat_m)
	_cyl(0.04, 0.6, Vector3(0.55, 2.05, 3.42), Vector3(deg_to_rad(-60.0), 0, 0), dark, 8)
	var sw := TorusMesh.new()
	sw.inner_radius = 0.2
	sw.outer_radius = 0.245
	sw.rings = 32
	_steer_wheel = MeshInstance3D.new()
	_steer_wheel.mesh = sw
	_steer_wheel.material_override = dark
	_steer_wheel.position = Vector3(0.55, 2.18, 3.18)
	add_child(_steer_wheel)
	_box(Vector3(0.42, 0.035, 0.05), Vector3(0, 0, 0), dark).reparent(_steer_wheel, false)
	_box(Vector3(0.05, 0.035, 0.22), Vector3(0, 0, 0.1), dark).reparent(_steer_wheel, false)
	# žibintas
	_head_light = SpotLight3D.new()
	_head_light.position = Vector3(0, 1.2, 4.4)
	_head_light.rotation = Vector3(-0.06, PI, 0)
	_head_light.spot_range = 90.0
	_head_light.spot_angle = 34.0
	_head_light.light_energy = 7.0
	_head_light.light_color = Color(1.0, 0.95, 0.85)
	_head_light.visible = false
	add_child(_head_light)


func _build_wheels(spots: Array, r: float, rest: float, stiff: float, maxf_: float, width: float) -> void:
	var tire := _mat(Color(0.06, 0.06, 0.06), 0.9)
	var rim := _mat(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	for s in spots:
		var w := VehicleWheel3D.new()
		w.position = Vector3(s[0], r * 0.75, s[1])
		w.use_as_steering = s[2]
		w.use_as_traction = not s[2]
		w.wheel_radius = r
		w.wheel_rest_length = rest
		w.suspension_travel = rest * 0.85
		w.suspension_stiffness = stiff
		w.suspension_max_force = maxf_
		w.damping_compression = 2.0
		w.damping_relaxation = 2.6
		w.wheel_friction_slip = 5.0
		w.wheel_roll_influence = 0.05
		add_child(w)
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = width
		cyl.radial_segments = 18
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = tire
		mi.rotation = Vector3(0, 0, PI * 0.5)
		w.add_child(mi)
		var rc := CylinderMesh.new()
		rc.top_radius = r * 0.58
		rc.bottom_radius = r * 0.58
		rc.height = width + 0.02
		rc.radial_segments = 12
		var rm := MeshInstance3D.new()
		rm.mesh = rc
		rm.material_override = rim
		rm.rotation = Vector3(0, 0, PI * 0.5)
		w.add_child(rm)


func _build_audio() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.12
	_audio = AudioStreamPlayer.new()
	_audio.stream = gen
	_audio.volume_db = -8.0
	add_child(_audio)
	_audio.play()
	_gen_pb = _audio.get_stream_playback() as AudioStreamGeneratorPlayback


# ---------------------------------------------------------------- valdymas
var cruise := 0.0          # m/s, 0 = off
var cruise_cancelled := false
var _cruise_i := 0.0        # slowly learns how much throttle the road needs (hills, grass, load)


func _physics_process(dt: float) -> void:
	var fwd := global_transform.basis.z
	speed = linear_velocity.dot(fwd)
	var acc_in := 0.0
	var brk_in := 0.0
	var steer_in := 0.0
	var hand := false
	if controls_enabled:
		acc_in = Input.get_action_strength("accel")
		brk_in = Input.get_action_strength("brake")
		steer_in = Input.get_axis("steer_right", "steer_left")
		hand = Input.is_action_pressed("handbrake")
	if cruise > 0.0:
		if brk_in > 0.05 or hand or fuel <= 0.0 or not controls_enabled:
			cruise = 0.0
			_cruise_i = 0.0
			cruise_cancelled = true
		elif acc_in < 0.05:
			var err := cruise - speed
			_cruise_i = clampf(_cruise_i + err * dt * 0.25, -0.3, 0.6)
			acc_in = clampf(0.35 + err * 0.7 + _cruise_i, 0.0, 1.0) if err > -0.4 else 0.0
			if err < -1.2:
				brk_in = clampf(-err * 0.06, 0.0, 0.35)
	if fuel <= 0.0:
		acc_in = 0.0
	var vmax := vmax_base * (1.0 - damage / 250.0)
	var lf := 1.0 / (1.0 + load_t / 16.0)
	var ef := 0.0
	var br := 0.0
	if acc_in > 0.0:
		if speed < -0.5:
			br = 110.0 * acc_in
		else:
			ef = engine_per_wheel * acc_in * lf * clampf(1.0 - speed / vmax, 0.0, 1.0) ** 0.6
	if brk_in > 0.0:
		if speed > 0.8:
			br = maxf(br, 110.0 * brk_in)
		else:
			ef = -engine_per_wheel * 0.5 * brk_in * clampf(1.0 + speed / 6.0, 0.0, 1.0)
	if hand:
		br = maxf(br, 160.0)
	if acc_in == 0.0 and brk_in == 0.0 and absf(speed) < 0.6:
		br = maxf(br, 25.0)
	engine_force = ef
	brake = br * (0.75 + 0.25 * lf)
	horn = controls_enabled and Input.is_action_pressed("horn")
	# valytuvai ir lietus ant stiklo
	if wiper_on:
		_wiper_t += dt
	else:
		var ph := fmod(_wiper_t, 1.6)
		if ph > 0.02:
			_wiper_t += minf(dt, 1.6 - ph)
	var ang := 1.75 * (0.5 - 0.5 * cos(TAU * _wiper_t / 1.6))
	for wp in _wipers:
		wp.rotation = Vector3(0, 0, -ang)
	_ws_mat.set_shader_parameter("rain", rain_level)
	_ws_mat.set_shader_parameter("wiper_t", _wiper_t)
	_ws_mat.set_shader_parameter("wiper_on", 1.0 if wiper_on else 0.0)
	if _steer_wheel:
		_steer_wheel.basis = Basis(Vector3.RIGHT, deg_to_rad(float(_steer_wheel.get_meta("tilt", 58.0)))) * Basis(Vector3.UP, -steering * 7.0)
	apply_central_force(-linear_velocity * mass * 0.008)
	var max_steer := 0.55 / (1.0 + absf(speed) / 8.0)
	steering = move_toward(steering, steer_in * max_steer, dt * (2.4 if steer_in != 0.0 else 3.2))
	throttle = move_toward(throttle, acc_in, dt * 3.0)
	# kuras: ~0.33 L / tikrą km
	fuel = maxf(0.0, fuel - (0.33 * absf(speed) * 0.035 * (0.35 + 0.65 * acc_in) + 0.0006) * dt * fuel_mult * (1.0 + load_t / 60.0))
	# purvas kaupiasi važiuojant (lyjant – greičiau)
	dirt = minf(1.0, dirt + absf(speed) * dt * 0.000012 * (1.0 + rain_level * 4.0))
	_dirt_t -= dt
	if _dirt_t <= 0.0:
		_dirt_t = 2.0
		_apply_dirt()
	# posūkių rodikliai
	if ind != 0:
		_blink_t += dt
		var nb := fmod(_blink_t, 0.7) < 0.35
		if nb != blink:
			blink = nb
			_click = 1.0
		if ind != 2 and absf(angle_difference(_ind_yaw, heading())) > 1.1:
			set_ind(0)
	else:
		blink = false
	var lon := blink and (ind == -1 or ind == 2)
	var ron := blink and (ind == 1 or ind == 2)
	_ind_l.emission_energy_multiplier = 3.0 if lon else 0.0
	_ind_r.emission_energy_multiplier = 3.0 if ron else 0.0
	# pavara ir apsukos (garsui ir prietaisams)
	var gs := 2.4
	gear = clampi(int(absf(speed) / gs) + 1, 1, 12)
	var gfrac := (absf(speed) - (gear - 1) * gs) / gs
	rpm = lerpf(rpm, 750.0 + gfrac * 1150.0 + throttle * 250.0 if absf(speed) > 0.3 else 700.0 + throttle * 900.0, minf(1.0, dt * 6.0))
	# avarijos
	_crash_cool -= dt
	var dv := (linear_velocity - _last_vel).length()
	if dv > 4.0 and _crash_cool <= 0.0:
		_crash_cool = 1.0
		var dmg := minf(35.0, (dv - 3.0) * 2.2)
		damage = minf(100.0, damage + dmg)
		_rumble = 1.0
		crashed.emit(dmg)
	_last_vel = linear_velocity
	# žibintai
	_tail_mat.emission_energy_multiplier = 3.0 if brk_in > 0.0 and speed > 0.5 else (1.2 if lights_on else 0.4)
	_head_light.visible = lights_on
	_head_mat.emission_energy_multiplier = 4.0 if lights_on else 0.3


func _process(dt: float) -> void:
	if _gen_pb == null:
		return
	var n := _gen_pb.get_frames_available()
	var f1 := rpm / 60.0 * 3.0 * snd_mul
	var inc1 := TAU * f1 / 22050.0
	var inc2 := TAU * f1 * 0.5 / 22050.0
	var amp := 0.10 + 0.14 * throttle
	var hinc1 := TAU * 233.0 / 22050.0
	var hinc2 := TAU * 294.0 / 22050.0
	_rumble = maxf(0.0, _rumble - dt * 2.0)
	for i in n:
		_ph1 = fmod(_ph1 + inc1, TAU)
		_ph2 = fmod(_ph2 + inc2, TAU)
		var s := sin(_ph1) * 0.55 + sin(_ph1 * 2.0) * 0.22 + sin(_ph2) * 0.35
		s += (randf() - 0.5) * (0.06 + 0.1 * throttle + _rumble * 0.8)
		s = s * amp + (randf() - 0.5) * rain_level * 0.12
		if horn:
			_hph = fmod(_hph + hinc1, TAU)
			_ph2 += 0.0
			s += (signf(sin(_hph)) + signf(sin(_hph * hinc2 / hinc1))) * 0.07
		if _click > 0.0:
			_click = maxf(0.0, _click - 1.0 / 400.0)
			s += (randf() - 0.5) * _click * 0.5
		s = clampf(s, -1.0, 1.0)
		_gen_pb.push_frame(Vector2(s, s))


func set_paint(c: Color) -> void:
	_paint_base = c
	_apply_dirt()


func _apply_dirt() -> void:
	if _paint == null:
		return
	_paint.albedo_color = _paint_base.lerp(Color(0.33, 0.29, 0.23), dirt * 0.5)
	_paint.roughness = lerpf(0.18, 0.75, dirt)
	_paint.clearcoat = lerpf(0.9, 0.1, dirt)


func wash() -> void:
	dirt = 0.0
	_apply_dirt()


## -1 kairė, 1 dešinė, 2 avarinė (paspaudus tą patį – išjungia)
func set_ind(v: int) -> void:
	ind = 0 if ind == v else v
	_blink_t = 0.0
	_ind_yaw = heading()


func set_grip(g: float) -> void:
	if absf(g - grip) < 0.01:
		return
	grip = g
	for w in get_children():
		if w is VehicleWheel3D:
			w.wheel_friction_slip = 5.0 * g


func reset_upright() -> void:
	var fwd := global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var yaw := atan2(fwd.x, fwd.z)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 2.0, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_vel = Vector3.ZERO


func place(pos: Vector3, yaw: float) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_vel = Vector3.ZERO


func shift_origin(d: Vector3) -> void:
	_last_vel = linear_velocity
	global_position -= d


## Krypties kampas duomenų koordinatėse: (cos a, sin a) = pirmyn
func heading() -> float:
	var f := global_transform.basis.z
	return atan2(f.z, f.x)
