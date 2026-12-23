extends Node3D
## Roads of Europe – pagrindinis žaidimo valdiklis.

const WD = preload("res://scripts/world_data.gd")
const CB = preload("res://scripts/chunk_builder.gd")
const TRUCK = preload("res://scripts/truck.gd")
const HUD = preload("res://scripts/hud.gd")
const TRAILER = preload("res://scripts/trailer.gd")
const TRAFFIC = preload("res://scripts/traffic.gd")
const CAREER = preload("res://scripts/career.gd")
const RADIO = preload("res://scripts/radio.gd")
const PLANE = preload("res://scripts/plane.gd")
const GRASS = preload("res://scripts/grass.gd")
const UPDATER = preload("res://scripts/updater.gd")
const VEHICLES := [["Vilkikas (su puspriekabe)", 0], ["Autobusas Urban 12", 45000], ["Kurjerio automobilis", 15000]]
const TRUCKS := [
	{"name": "Classic 440", "price": 0, "power": 2600.0, "vmax": 25.0},
	{"name": "Titan 580", "price": 65000, "power": 3300.0, "vmax": 26.0},
	{"name": "Titan 750 V8", "price": 140000, "power": 4300.0, "vmax": 27.5},
]
const PAINTS := [
	["Vyšninė", Color(0.52, 0.05, 0.04)], ["Mėlyna", Color(0.06, 0.18, 0.48)], ["Balta", Color(0.88, 0.88, 0.86)],
	["Juoda", Color(0.03, 0.03, 0.04)], ["Žalia", Color(0.06, 0.32, 0.15)], ["Oranžinė", Color(0.85, 0.38, 0.05)],
	["Sidabrinė", Color(0.55, 0.57, 0.6)],
]
const COMPANIES := ["BALTIC CARGO", "EUROTRANS", "NORDLOG", "VIA EXPRESS", "AMBER LINE", "TRANSALPINA", "RAPID FREIGHT"]

var view_r := 3
const SHIFT_AT := 700.0
const SAVE_PATH := "user://europos_keliai.cfg"
const CARGO := [
	["Elektronika", 2.6], ["Maistas", 2.0], ["Baldai", 2.2], ["Mediena", 1.8], ["Automobilių dalys", 2.4],
	["Vaistai", 3.0], ["Statybinės medžiagos", 1.7], ["Gėrimai", 2.0], ["Tekstilė", 2.1], ["Chemikalai", 2.9],
]

var W
var builder
var hud
var truck
var started := false
var world_root: Node3D
var origin := Vector2.ZERO
var chunks := {}
var queue: Array = []
var cam: Camera3D
var cam_mode := 0
var cam_yaw := 0.0
var cam_dist := 15.0
var orbiting := false
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var sky: Sky
var trailer
var traffic
var rain: GPUParticles3D
var snow: GPUParticles3D
var weather := 0              # 0 giedra, 1 debesuota, 2 lietus, 3 rūkas, 4 sniegas
var wx_until := 0.0
var wx := {"over": 0.0, "rain": 0.0, "fog": 0.0, "snow": 0.0}
var limit := 90
var _wind := Vector2.ZERO
var quality := 1               # 2 aukšta, 1 vidutinė, 0 žema
var _fps_t := -8.0
var _fps_n := 0
var _auto_q := true
var _raised := 0
var _places_t := 0.0
var _sky_t := 0.0
var _focus_hint := 12.0
var owned: Array = [0]
var model := 0
var paint := 0
var fatigue := 0.0
var _cam_cool := {}
var _fat_warn := 0.0
var career
var radio
var tl_t := 0.0
var paused := false
var volume := 1.0
var _tl_prev := {}
var _tl_cool := {}
var _dock_hint := false
var mode := "road"            # road / air / ferry
var plane
var grass
var at_airport := {}
var at_port := {}
var license := false
var owned_veh: Array = [0]
var vtype := 0
var flight := {}
var f_offers: Array = []
var _ferry_node: Node3D
var _ferry_t := 0.0
var _ferry_to := {}
var _ferry_from := {}
var _ferry_dir := Vector2.ZERO
var _ferry_pos := Vector2.ZERO
var sea: MeshInstance3D
var water_mat: ShaderMaterial
var far_mesh: MeshInstance3D
var far_center := Vector2(1e9, 1e9)

var money := 4000
var game_min := 8.0 * 60.0
var day := 1
var job := {}
var route := PackedVector2Array()
var offers: Array = []
var deliveries := 0
var km_total := 0.0
var _last_data := Vector2.ZERO
var _stream_t := 0.0
var _hud_t := 0.0
var _map_t := 0.0
var _save_t := 0.0
var _route_t := 0.0
var at_city := {}
var at_station := {}
var updater
var logbook: Array = []        # last deliveries: {day, time, from, to, cargo, km, pay, star}


# =====================================================================
func _ready() -> void:
	_setup_input()
	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	hud.show_loading(tr("Kraunamas Europos žemėlapis..."))
	await get_tree().process_frame
	await get_tree().process_frame
	W = WD.new()
	if not W.load_data("res://data/world.json"):
		hud.show_loading(tr("Klaida: nerastas failas data/world.json"))
		return
	Lang.apply_city_names(W)
	builder = CB.new()
	builder.setup(W)
	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)
	_setup_env()
	_setup_water()
	hud.show_loading(tr("Ruošiami ežerai ir keliai..."))
	await get_tree().process_frame
	_build_lakes()
	var pre := ConfigFile.new()
	if pre.load(SAVE_PATH) == OK:
		vtype = int(pre.get_value("game", "vtype", 0))
	truck = TRUCK.new()
	truck.vtype = vtype
	truck.name = "Truck"
	truck.freeze = true
	add_child(truck)
	truck.crashed.connect(_on_crash)
	trailer = TRAILER.new()
	trailer.main = self
	trailer.visible = false
	add_child(trailer)
	traffic = TRAFFIC.new()
	add_child(traffic)
	traffic.setup(self)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.15
	cam.far = 9000.0
	add_child(cam)
	cam.current = true
	career = CAREER.new()
	career.main = self
	radio = RADIO.new()
	add_child(radio)
	grass = GRASS.new()
	add_child(grass)
	grass.setup(self)
	# starto vieta
	var start := _load_game()
	wx_until = day * 1440.0 + game_min + 150.0
	_set_origin(Vector2(start["x"], start["z"]))
	hud.show_loading(tr("Statomas pasaulis aplink tave..."))
	await get_tree().process_frame
	_update_chunks()
	await _build_near_now()
	_update_far(true)
	var sx: float = start["x"]
	var sz: float = start["z"]
	truck.place(Vector3(sx - origin.x, _ground_y(sx, sz) + 1.2, sz - origin.y), start["yaw"])
	_apply_truck()
	_last_data = Vector2(sx, sz)
	started = true
	set_quality(quality)
	get_window().grab_focus()
	hud.hide_loading()
	get_tree().create_timer(30.0).timeout.connect(_hide_help)
	hud.toast(tr("Sveikas, vairuotojau! Spausk E mieste ir paimk užsakymą."))
	_start_updater()
	await get_tree().physics_frame
	await get_tree().physics_frame
	truck.freeze = false


func _setup_input() -> void:
	var map := {
		"accel": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN], "steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT], "handbrake": [KEY_SPACE], "interact": [KEY_E, KEY_ENTER],
		"camera": [KEY_C], "lights": [KEY_L], "reset": [KEY_R], "tow": [KEY_T], "help": [KEY_F1],
		"pick1": [KEY_1], "pick2": [KEY_2], "pick3": [KEY_3], "zoom_map": [KEY_N], "bigmap": [KEY_M],
		"horn": [KEY_H], "quality": [KEY_F3], "fullscreen": [KEY_F11], "mirror": [KEY_V],
		"ind_left": [KEY_Z], "ind_right": [KEY_X], "hazard": [KEY_B], "pause": [KEY_ESCAPE, KEY_P],
		"company": [KEY_J], "radio": [KEY_U], "cruise": [KEY_K], "cruise_up": [KEY_PAGEUP], "cruise_down": [KEY_PAGEDOWN],
		"logbook": [KEY_G], "photo": [KEY_F12], "throttle_up": [KEY_SHIFT], "throttle_down": [KEY_CTRL],
	}
	for act in map:
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		for k in map[act]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(act, ev)
			var ev2 := InputEventKey.new()
			ev2.keycode = k
			InputMap.action_add_event(act, ev2)
	# pultas / žaidimų vairas
	var axes := {"accel": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
		"steer_left": [JOY_AXIS_LEFT_X, -1.0], "steer_right": [JOY_AXIS_LEFT_X, 1.0]}
	for act in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[act][0]
		jm.axis_value = axes[act][1]
		InputMap.action_add_event(act, jm)
		InputMap.action_set_deadzone(act, 0.12)
	var buttons := {"interact": JOY_BUTTON_A, "handbrake": JOY_BUTTON_B, "camera": JOY_BUTTON_Y, "lights": JOY_BUTTON_X,
		"bigmap": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START, "ind_left": JOY_BUTTON_LEFT_SHOULDER,
		"ind_right": JOY_BUTTON_RIGHT_SHOULDER, "horn": JOY_BUTTON_LEFT_STICK, "reset": JOY_BUTTON_RIGHT_STICK}
	for act in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = buttons[act]
		InputMap.action_add_event(act, jb)


func _setup_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky = Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssr_enabled = false
	env.ssr_max_steps = 48
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.80, 0.90)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.12
	env.fog_aerial_perspective = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.1
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.5
	sun.light_energy = 1.2
	add_child(sun)
	rain = _make_precip(false)
	snow = _make_precip(true)


func _make_precip(is_snow: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(40, 1, 40) if is_snow else Vector3(30, 1, 30)
	pm.direction = Vector3(0.08, -1, 0.03)
	pm.spread = 12.0 if is_snow else 2.0
	pm.initial_velocity_min = 1.5 if is_snow else 24.0
	pm.initial_velocity_max = 2.8 if is_snow else 30.0
	pm.gravity = Vector3(0.3, -1.2, 0.2) if is_snow else Vector3(0, -9.8, 0)
	if is_snow:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.6
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11) if is_snow else Vector2(0.03, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.9) if is_snow else Color(0.72, 0.78, 0.86, 0.32)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if is_snow else BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.draw_pass_1 = q
	p.amount = 2600 if is_snow else 3200
	p.lifetime = 9.0 if is_snow else 1.25
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _setup_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(24000, 24000)
	sea.mesh = pm
	sea.material_override = water_mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func _build_lakes() -> void:
	for l in W.lakes:
		var poly: PackedVector2Array = l["poly"]
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			continue
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var lv: float = l["lv"] + 0.05
		for p in poly:
			v.append(Vector3(p.x, lv, p.y))
			n.append(Vector3.UP)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_INDEX] = tri
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = water_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(mi)


# ---------------------------------------------------------------- koordinatės
func _set_origin(o: Vector2) -> void:
	origin = o
	world_root.position = Vector3(-origin.x, 0.0, -origin.y)
	water_mat.set_shader_parameter("origin", origin)


func player_data_pos() -> Vector2:
	if mode == "air" and plane != null:
		return plane.data_pos()
	if mode == "ferry":
		return _ferry_pos
	if truck == null:
		return origin
	return Vector2(truck.global_position.x + origin.x, truck.global_position.z + origin.y)


func player_heading() -> float:
	if mode == "air" and plane != null:
		var f: Vector3 = plane.fwd()
		return atan2(f.z, f.x)
	if mode == "ferry":
		return atan2(_ferry_dir.y, _ferry_dir.x)
	return truck.heading() if truck != null else 0.0


func _active_node() -> Node3D:
	if mode == "air" and plane != null:
		return plane
	if mode == "ferry" and _ferry_node != null:
		return _ferry_node
	return truck


func _ground_y(x: float, z: float) -> float:
	var y: float = maxf(W.th(x, z), 0.0)
	var nr: Dictionary = W.nearest_road(x, z, 30.0)
	if nr["e"] >= 0 and nr["d"] < W.HW[W.EK[nr["e"]]]:
		y = W.ry(x, z)
	var cd: Dictionary = W.city_dist(x, z)
	if cd["d"] < 48.0:
		y = maxf(cd["c"]["y"], 0.8) + 0.38
	return y


func ground_at(x: float, z: float) -> float:
	var rh: float = W.runway_height(x, z)
	if rh > -999.0:
		return rh
	var y: float = maxf(W.th(x, z), 0.0)
	var nr: Dictionary = W.nearest_road(x, z, 20.0)
	if nr["e"] >= 0 and nr["d"] < W.HW[W.EK[nr["e"]]] + 0.5:
		y = W.ry(x, z)
	return y


func _hitch_data() -> Vector2:
	var hp: Vector3 = truck.to_global(Vector3(0, 0, -2.0))
	return Vector2(hp.x + origin.x, hp.z + origin.y)


func _truck_fwd_data() -> Vector2:
	var f: Vector3 = truck.global_transform.basis.z
	return Vector2(f.x, f.z)


func _hook_trailer() -> void:
	if job.is_empty() or job.get("type", "cargo") != "cargo" or truck.vtype != 0:
		trailer.visible = false
		truck.load_t = 0.0
		return
	var cargo: String = job["cargo"]
	var kind := 0
	if cargo in [tr("Chemikalai"), tr("Gėrimai")]:
		kind = 1
	elif cargo in [tr("Maistas"), tr("Vaistai")]:
		kind = 2
	var h := hash(cargo + str(job["to"]))
	var cols := [Color(0.12, 0.30, 0.62), Color(0.70, 0.12, 0.10), Color(0.10, 0.45, 0.25), Color(0.85, 0.55, 0.08), Color(0.35, 0.35, 0.38), Color(0.45, 0.15, 0.45)]
	trailer.build(kind, cols[absi(h) % cols.size()], COMPANIES[absi(h / 7) % COMPANIES.size()])
	trailer.attach(_hitch_data(), _truck_fwd_data())
	truck.load_t = float(job.get("tons", 18.0))


func job_target():
	if job.is_empty():
		return {}
	return W.cities[job["to"]]


# ---------------------------------------------------------------- pasaulio krovimas
func _update_chunks() -> void:
	var p := player_data_pos()
	var c: Vector2i = W.chunk_of(p.x, p.y)
	var want := {}
	for i in range(-view_r, view_r + 1):
		for j in range(-view_r, view_r + 1):
			if i * i + j * j <= view_r * view_r + 1:
				want[Vector2i(c.x + i, c.y + j)] = true
	for k in chunks.keys():
		if not want.has(k) and maxi(absi(k.x - c.x), absi(k.y - c.y)) > view_r + 1:
			var node: Node3D = chunks[k]
			var b: StaticBody3D = node.get_meta("body")
			if b != null and b.get_parent() == null:
				b.free()
			node.queue_free()
			chunks.erase(k)
	queue.clear()
	for k in want.keys():
		if not chunks.has(k):
			queue.append(k)
	queue.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	_update_collision(c)


## Susidūrimai įjungiami tik 3x3 gabalams aplink sunkvežimį – fizika daug lengvesnė
func _update_collision(c: Vector2i) -> void:
	for k in chunks.keys():
		var node: Node3D = chunks[k]
		var b: StaticBody3D = node.get_meta("body")
		if b == null:
			continue
		var near: bool = maxi(absi(k.x - c.x), absi(k.y - c.y)) <= 1
		if near and b.get_parent() == null:
			node.add_child(b)
		elif not near and b.get_parent() != null:
			node.remove_child(b)


## Starte: pastatyti artimiausius gabalus iškart
func _build_near_now() -> void:
	var p := player_data_pos()
	var c: Vector2i = W.chunk_of(p.x, p.y)
	while not queue.is_empty() and (queue[0] - c).length_squared() <= 2:
		var k: Vector2i = queue.pop_front()
		if chunks.has(k):
			continue
		var node: Node3D = await builder.build_async(k, null)
		world_root.add_child(node)
		chunks[k] = node
	_update_collision(c)


var _building := false


func _build_one() -> void:
	if _building or queue.is_empty():
		return
	var k: Vector2i = queue.pop_front()
	if chunks.has(k):
		return
	_building = true
	var node: Node3D = await builder.build_async(k, get_tree())
	_building = false
	if chunks.has(k):
		var nb: StaticBody3D = node.get_meta("body")
		if nb != null:
			nb.free()
		node.free()
		return
	world_root.add_child(node)
	chunks[k] = node
	var p := player_data_pos()
	_update_collision(W.chunk_of(p.x, p.y))


func _update_far(force: bool) -> void:
	var p := player_data_pos()
	if not force and p.distance_to(far_center) < 2500.0:
		return
	far_center = Vector2(snappedf(p.x, 200.0), snappedf(p.y, 200.0))
	var N := 90
	var step := 200.0
	var half := N * step * 0.5
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv2 := PackedVector2Array()
	for j in N + 1:
		for i in N + 1:
			var x := far_center.x - half + i * step
			var z := far_center.y - half + j * step
			var h: float = W.th(x, z)
			v.append(Vector3(x - far_center.x, h - 2.5, z - far_center.y))
			nrm.append(W.normal_at(x, z))
			uv2.append(Vector2(x, z))
			col.append(Color(0.6 if h > 2.0 and h < 160.0 else 0.0, 0.0, 0.0))
	var idx := PackedInt32Array()
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			idx.append_array(PackedInt32Array([a, a + N + 1, a + 1, a + 1, a + N + 1, a + N + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv2
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if far_mesh == null:
		far_mesh = MeshInstance3D.new()
		far_mesh.material_override = builder.mat_terrain
		far_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_root.add_child(far_mesh)
	far_mesh.mesh = m
	far_mesh.position = Vector3(far_center.x, 0.0, far_center.y)


# ---------------------------------------------------------------- kadras
func _physics_process(_dt: float) -> void:
	if not started:
		return
	var tp: Vector3 = _active_node().global_position
	if Vector2(tp.x, tp.z).length() > SHIFT_AT:
		var d := Vector3(tp.x, 0.0, tp.z)
		_set_origin(origin + Vector2(d.x, d.z))
		truck.shift_origin(d)
		cam.global_position -= d


func _process(dt: float) -> void:
	if not started:
		return
	var p := player_data_pos()
	km_total += W.real_km(p.distance_to(_last_data)) if p.distance_to(_last_data) < 50.0 else 0.0
	_last_data = p
	# laikas: 1 tikra sekundė = 1 žaidimo minutė
	game_min += dt
	if game_min >= 1440.0:
		game_min -= 1440.0
		_new_day()
	if paused and not hud.is_menu_open():
		paused = false
		Engine.time_scale = 1.0
	tl_t += dt
	builder.set_lights(tl_t)
	var ind_on: bool = truck.blink
	hud.speedo.ind_l = ind_on and (truck.ind == -1 or truck.ind == 2)
	hud.speedo.ind_r = ind_on and (truck.ind == 1 or truck.ind == 2)
	if trailer.visible:
		trailer.set_ind(hud.speedo.ind_l, hud.speedo.ind_r)
	if mode == "road":
		_check_red_light(dt)
	_update_sky()
	_auto_quality(dt)
	if _focus_hint > 0.0:
		_focus_hint -= dt
	# pasaulis
	_stream_t -= dt
	if _stream_t <= 0.0:
		_stream_t = 0.3
		_update_chunks()
		_update_far(false)
	_build_one()
	if trailer.visible and mode == "road":
		trailer.update_pose(_hitch_data(), _truck_fwd_data(), Input.is_action_pressed("brake") and truck.speed > 0.5)
	if mode == "air":
		_update_flight()
	elif mode == "ferry":
		_update_ferry(dt)
	grass.enabled = quality > 0 and mode == "road"
	grass.update(dt)
	_update_weather(dt)
	_update_mirror()
	truck.wiper_on = wx["rain"] > 0.15 or wx["snow"] > 0.4
	if mode == "road":
		_update_fatigue(dt)
		_check_cams(dt)
	var cp := cam.global_position
	rain.global_position = cp + Vector3(0, 16, 0)
	snow.global_position = cp + Vector3(0, 12, 0)
	var an := _active_node().global_position
	sea.position = Vector3(snappedf(an.x, 100.0), 0.02, snappedf(an.z, 100.0))
	_update_camera(dt)
	_places_t -= dt
	if _places_t <= 0.0:
		_places_t = 0.2
		_update_places()
	_route_t -= dt
	if not job.is_empty() and _route_t <= 0.0:
		_route_t = 4.0
		_check_route()
	_hud_t -= dt
	if _hud_t <= 0.0:
		_hud_t = 0.1
		_update_hud()
	_map_t -= dt
	if _map_t <= 0.0:
		_map_t = 0.12
		hud.minimap.queue_redraw()
	_save_t -= dt
	if _save_t <= 0.0:
		_save_t = 10.0
		_save_game()


func _update_sky() -> void:
	var h := game_min / 60.0
	var elev := sin((h - 6.0) / 12.0 * PI)
	var dayf := smoothstep(-0.12, 0.25, elev)
	var golden := (1.0 - smoothstep(0.05, 0.45, elev)) * dayf
	var over: float = wx["over"]
	if elev > -0.05:
		sun.rotation = Vector3(-deg_to_rad(maxf(elev, 0.02) * 72.0), deg_to_rad(h * 15.0 + 90.0), 0.0)
		sun.light_color = Color(1.0, 0.97, 0.92).lerp(Color(1.0, 0.62, 0.38), golden)
		sun.light_energy = lerpf(0.05, 1.3, dayf) * (1.0 - over * 0.65)
	else:
		sun.rotation = Vector3(-deg_to_rad(40.0), deg_to_rad(h * 15.0 - 90.0), 0.0)
		sun.light_color = Color(0.55, 0.65, 1.0)
		sun.light_energy = 0.07 * (1.0 - over * 0.7)
	sun.shadow_enabled = over < 0.8
	_wind += Vector2(0.0009, 0.0003) * get_process_delta_time() * (1.0 + over * 2.0)
	_sky_t -= get_process_delta_time()
	if _sky_t <= 0.0:
		_sky_t = 0.25
		sky_mat.set_shader_parameter("dayf", dayf)
		sky_mat.set_shader_parameter("golden", golden)
		sky_mat.set_shader_parameter("overcast", over)
		sky_mat.set_shader_parameter("cover", 0.38 + 0.25 * float(weather == 1))
		sky_mat.set_shader_parameter("wind", _wind)
	env.ambient_light_energy = lerpf(0.12, 0.75, dayf) * (1.0 - over * 0.3)
	var fog_day := Color(0.72, 0.80, 0.90).lerp(Color(0.95, 0.7, 0.55), golden * 0.6).lerp(Color(0.62, 0.65, 0.70), over)
	env.fog_light_color = Color(0.05, 0.07, 0.12).lerp(fog_day, dayf)
	env.fog_density = 0.0008 + wx["fog"] * 0.006 + wx["rain"] * 0.0012 + wx["snow"] * 0.0022
	var season := int((day - 1) / 7) % 4
	if _sky_t >= 0.249:
		builder.set_night(1.0 - dayf)
		traffic.set_night(1.0 - dayf)
		builder.set_season(maxf(1.0 if season == 3 else 0.0, wx["snow"]), 1.0 if season == 2 else 0.0)
		grass.set_season(maxf(1.0 if season == 3 else 0.0, wx["snow"]), 1.0 if season == 2 else 0.0)
		builder.set_wet(maxf(wx["rain"], wx["snow"] * 0.5))
	truck.set_grip(1.0 - wx["rain"] * 0.22 - wx["snow"] * 0.4 - (0.15 if season == 3 else 0.0))
	truck.rain_level = wx["rain"]
	if truck.manual_lights < 0:
		truck.lights_on = dayf < 0.45 or wx["fog"] > 0.4 or wx["rain"] > 0.5
	else:
		truck.lights_on = truck.manual_lights == 1


var _mframe := 0


## Veidrodis perpiešiamas kas antrą kadrą (perpus pigiau)
func _update_mirror() -> void:
	if not hud.mirror_on():
		return
	_mframe += 1
	if _mframe % 2 == 1:
		return
	hud.mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var t: Transform3D = truck.global_transform
	var b := t.basis * Basis(Vector3.RIGHT, -0.07)
	var mo: Vector3 = [Vector3(0, 4.3, 0.6), Vector3(0, 3.6, -6.4), Vector3(0, 1.6, -2.45)][truck.vtype]
	hud.mirror_cam.global_transform = Transform3D(b, t * mo)
	if hud.mirror_cam.environment == null:
		var e2: Environment = env.duplicate()
		e2.ssao_enabled = false
		e2.ssr_enabled = false
		e2.glow_enabled = false
		hud.mirror_cam.environment = e2
	hud.mirror_cam.environment.fog_density = env.fog_density
	hud.mirror_cam.environment.fog_light_color = env.fog_light_color
	hud.mirror_cam.environment.ambient_light_energy = env.ambient_light_energy


func _update_fatigue(dt: float) -> void:
	if absf(truck.speed) > 1.0:
		fatigue = minf(100.0, fatigue + dt * 100.0 / (14.0 * 60.0))
	var tired := clampf((fatigue - 88.0) / 12.0, 0.0, 1.0)
	hud.set_tired(tired * (0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.002)))
	_fat_warn -= dt
	if fatigue > 75.0 and _fat_warn <= 0.0:
		_fat_warn = 90.0
		hud.toast(tr("Pavargai! Pailsėk mieste arba degalinėje (E → Miegoti)"))


func _check_cams(dt: float) -> void:
	for k in _cam_cool.keys():
		_cam_cool[k] -= dt
		if _cam_cool[k] <= 0.0:
			_cam_cool.erase(k)
	var p := player_data_pos()
	var kmh := absf(truck.speed) * 3.6
	if kmh < limit + 6.0:
		return
	for cm in W.near_list(W.cam_chunks, p.x, p.y):
		if absf(cm["x"] - p.x) < 28.0 and absf(cm["z"] - p.y) < 28.0 and not _cam_cool.has(cm["id"]):
			_cam_cool[cm["id"]] = 25.0
			var fine := int(60.0 + (kmh - limit) * 12.0)
			money -= fine
			hud.flash()
			hud.toast(tr("Greičio kamera! %d km/h (riba %d) – bauda %s €") % [int(kmh), limit, HUD._fmt(fine)])


func _apply_truck() -> void:
	if truck.vtype == 0:
		var t: Dictionary = TRUCKS[model]
		truck.engine_per_wheel = t["power"]
		truck.vmax_base = t["vmax"]
	truck.set_paint(PAINTS[paint][1])


func _wash() -> void:
	if money < 40:
		return
	money -= 40
	truck.wash()
	hud.toast(tr("Transporto priemonė nuplauta – blizga!"))
	_open_place_menu()


func _switch_vehicle(vt: int) -> void:
	if not job.is_empty():
		hud.toast(tr("Pirma pristatyk dabartinį užsakymą."))
		return
	var old = truck
	var t: Transform3D = old.global_transform
	var f: Vector3 = t.basis.z
	var yaw := atan2(f.x, f.z)
	var nt = TRUCK.new()
	nt.vtype = vt
	nt.freeze = true
	nt.name = "Vehicle"
	add_child(nt)
	nt.place(t.origin + Vector3(0, 1.0, 0), yaw)
	nt.crashed.connect(_on_crash)
	nt.fuel = nt.tank * 0.8
	truck = nt
	vtype = vt
	old.queue_free()
	_apply_truck()
	apply_skills()
	trailer.visible = false
	hud.toast(tr("Dabar vairuoji: %s") % Lang.name(VEHICLES[vt][0]))
	await get_tree().physics_frame
	await get_tree().physics_frame
	nt.freeze = false


func _open_dealer() -> void:
	var items := []
	items.append([tr("Sunkvežimiai:"), false])
	for i in TRUCKS.size():
		var t: Dictionary = TRUCKS[i]
		var spec := tr("%d AG · iki %d km/h") % [int(t["power"] / 6.0), int(t["vmax"] * 3.6)]
		if i == model:
			items.append([tr("%s  (%s) – vairuoji dabar") % [t["name"], spec], false])
		elif i in owned:
			items.append([tr("Vairuoti: %s  (%s)") % [t["name"], spec], _choose_truck.bind(i)])
		else:
			items.append([tr("Pirkti: %s  (%s) – %s €") % [t["name"], spec, HUD._fmt(t["price"])], _buy_truck.bind(i)])
	items.append([tr("Dažymas (1 500 €):"), false])
	for i in PAINTS.size():
		if i != paint:
			items.append([tr("Dažyti: %s") % Lang.name(PAINTS[i][0]), _repaint.bind(i)])
	items.append([tr("Kitos transporto priemonės:"), false])
	for v in VEHICLES.size():
		if v == truck.vtype:
			continue
		if v in owned_veh:
			items.append([tr("Važiuoti: %s") % Lang.name(VEHICLES[v][0]), _choose_vehicle.bind(v)])
		else:
			items.append([tr("Pirkti: %s – %s €") % [Lang.name(VEHICLES[v][0]), HUD._fmt(VEHICLES[v][1])], _buy_vehicle.bind(v)])
	hud.open_menu(tr("Transporto priemonių salonas"), items)


func _choose_vehicle(v: int) -> void:
	hud.close_menu()
	_switch_vehicle(v)


func _buy_vehicle(v: int) -> void:
	var price: int = VEHICLES[v][1]
	if money < price:
		hud.toast(tr("Nepakanka pinigų."))
		return
	money -= price
	owned_veh.append(v)
	hud.close_menu()
	_switch_vehicle(v)


func _buy_truck(i: int) -> void:
	var price: int = TRUCKS[i]["price"]
	if money < price:
		hud.toast(tr("Nepakanka pinigų."))
		return
	money -= price
	owned.append(i)
	model = i
	_apply_truck()
	hud.toast(tr("Nusipirkai %s!") % TRUCKS[i]["name"])
	_save_game()
	_open_dealer()


func _choose_truck(i: int) -> void:
	model = i
	_apply_truck()
	_open_dealer()


func _repaint(i: int) -> void:
	if money < 1500:
		hud.toast(tr("Nepakanka pinigų."))
		return
	money -= 1500
	paint = i
	_apply_truck()
	hud.toast(tr("Sunkvežimis nudažytas: %s") % Lang.name(PAINTS[i][0]))
	_open_dealer()


func _sleep() -> void:
	fatigue = 0.0
	game_min += 480.0
	while game_min >= 1440.0:
		game_min -= 1440.0
		_new_day()
	hud.close_menu()
	hud.toast(tr("Išsimiegojai 8 valandas. Nuovargis dingo."))


func _new_day() -> void:
	day += 1
	career.daily()
	_announce_daily()


func apply_skills() -> void:
	truck.fuel_mult = career.fuel_mult()


func _check_red_light(dt: float) -> void:
	for k in _tl_cool.keys():
		_tl_cool[k] -= dt
		if _tl_cool[k] <= 0.0:
			_tl_cool.erase(k)
	var p := player_data_pos()
	var fwd := _truck_fwd_data().normalized()
	for n in W.near_list(W.tl_chunks, p.x, p.y):
		var np := Vector2(W.NX[n], W.NZ[n])
		var d := p.distance_to(np)
		if d > 60.0:
			_tl_prev.erase(n)
			continue
		var prev: float = _tl_prev.get(n, 999.0)
		_tl_prev[n] = d
		if prev > 12.0 and d <= 12.0 and absf(truck.speed) > 2.0 and not _tl_cool.has(n):
			var din := (np - p).normalized()
			if din.dot(fwd) < 0.5:
				continue
			var st: int = W.tl_state(W.tl_group(n, din), tl_t)
			if st == 0:
				_tl_cool[n] = 20.0
				money -= 200
				hud.flash()
				hud.toast(tr("Važiavai per raudoną šviesą! Bauda 200 €"))


# ---------------------------------------------------------------- pauzė
func _open_pause() -> void:
	paused = true
	Engine.time_scale = 0.0
	var qn: String = [tr("žema"), tr("vidutinė"), tr("aukšta")][quality]
	var items := [
		[tr("Tęsti žaidimą"), hud.close_menu],
		[tr("Grafika: %s (keisti)") % qn, _pause_quality],
		[tr("Garsas: %d %% (keisti)") % int(volume * 100.0), _pause_volume],
		[tr("Radijas: kita stotis / išjungti (U)"), _pause_radio],
		[tr("Valdymo langas (F1)"), _pause_help],
		[tr("Kalba: lietuvių  →  English"), _pause_lang],
		[(tr("★ Atnaujinti iki %s") % updater.info["latest"]) if updater and updater.info.get("newer", false) else tr("Ieškoti atnaujinimų"), _pause_update],
		[tr("Kelionių žurnalas (G)"), _open_logbook],
		[tr("Įmonė, įgūdžiai, bankas (J)"), career.open_company],
		[tr("Pradėti naują žaidimą"), _confirm_new],
		[tr("Išsaugoti ir išeiti"), _quit],
	]
	hud.open_menu(tr("Pauzė"), items)


func _pause_quality() -> void:
	_auto_q = false
	set_quality((quality + 2) % 3)
	_open_pause()


func _pause_volume() -> void:
	var opts := [1.0, 0.7, 0.4, 0.0]
	var i := opts.find(volume)
	volume = opts[(i + 1) % opts.size()]
	AudioServer.set_bus_mute(0, volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	_open_pause()


func _pause_radio() -> void:
	hud.toast(radio.toggle())
	_open_pause()


func _pause_lang() -> void:
	Lang.set_lang(Lang.next_lang())
	_update_hud()
	_open_pause()


func _pause_help() -> void:
	hud.toggle_help()
	_open_pause()


func _confirm_new() -> void:
	hud.open_menu(tr("Tikrai pradėti iš naujo?"), [[tr("Visa pažanga bus ištrinta."), false], [tr("Taip, pradėti naują žaidimą"), _new_game], [tr("Ne, grįžti"), _open_pause]])


func _new_game() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	Engine.time_scale = 1.0
	started = false
	get_tree().reload_current_scene()


func _quit() -> void:
	Engine.time_scale = 1.0
	_save_game()
	get_tree().quit()


# ---------------------------------------------------------------- oro uostai ir skrydžiai
func _open_airport() -> void:
	var a: Dictionary = at_airport
	var items := []
	if not license:
		items.append([tr("Norint skraidinti krovinius reikia lakūno licencijos."), false])
		items.append([tr("Pirkti lakūno licenciją – 25 000 €"), _buy_license])
	elif not job.is_empty():
		items.append([tr("Pirma pristatyk dabartinį užsakymą."), false])
	else:
		f_offers.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(a["id"]) + str(day) + str(int(game_min / 120.0)))
		var tries := 0
		while f_offers.size() < 3 and tries < 100:
			tries += 1
			var b: Dictionary = W.airports[rng.randi() % W.airports.size()]
			if b["id"] == a["id"]:
				continue
			var km: float = W.real_km(Vector2(b["x"] - a["x"], b["z"] - a["z"]).length())
			if km < 250.0 or km > 1700.0:
				continue
			f_offers.append({"to": b, "from": a, "km": km, "pay": int((km * 7.0 + 900.0) * career.pay_mult())})
		items.append([tr("Krovinių skrydžiai (lėktuvas laukia ant tako):"), false])
		for i in f_offers.size():
			var o: Dictionary = f_offers[i]
			items.append([tr("Skristi į %s  ·  %d km  ·  %s €") % [o["to"]["name"], int(o["km"]), HUD._fmt(o["pay"])], _start_flight.bind(i)])
	hud.open_menu(tr("Oro uostas  ·  ") + str(a["name"]), items)


func _buy_license() -> void:
	if money < 25000:
		hud.toast(tr("Nepakanka pinigų (reikia 25 000 €)."))
		return
	money -= 25000
	license = true
	hud.toast(tr("Gavai lakūno licenciją!"))
	_open_airport()


func _truck_active(on: bool) -> void:
	truck.visible = on
	truck.freeze = not on
	truck.controls_enabled = on
	truck._audio.stream_paused = not on
	if not on:
		trailer.visible = false
	else:
		_hook_trailer()


func _start_flight(i: int) -> void:
	flight = f_offers[i]
	hud.close_menu()
	if plane == null:
		plane = PLANE.new()
		plane.main = self
		add_child(plane)
		plane.crashed.connect(_on_plane_crash)
	var a: Dictionary = flight["from"]
	_truck_active(false)
	plane.visible = true
	plane.start_at(a["x"] - a["dx"] * 870.0, a["z"] - a["dz"] * 870.0, atan2(a["dx"], a["dz"]))
	mode = "air"
	hud.set_mirror(false)
	var b: Dictionary = flight["to"]
	route = PackedVector2Array([plane.data_pos(), Vector2(b["x"], b["z"])])
	hud.toast(tr("Skrydis į %s! Shift – trauka, S – kelti nosį, A/D – posūkis") % b["name"])


func _update_flight() -> void:
	var b: Dictionary = flight["to"]
	route = PackedVector2Array([plane.data_pos(), Vector2(b["x"], b["z"])])
	if plane.on_ground and plane.speed < 6.0 and plane.data_pos().distance_to(Vector2(b["x"], b["z"])) < 1300.0:
		_end_flight(true)


func _end_flight(ok: bool) -> void:
	mode = "road"
	plane.visible = false
	route = PackedVector2Array()
	if ok:
		var b: Dictionary = flight["to"]
		var pay: int = flight["pay"]
		money += pay
		career.add_xp(int(flight["km"] * 1.2))
		career.check_stats()
		hud.toast(tr("Sėkmingai nusileidai %s! +%s €") % [b["name"], HUD._fmt(pay)])
		# vilkikas atgabenamas į atvykimo miestą
		var tx: float = b["x"]
		var tz: float = b["z"]
		if W.city_by_id.has(b["id"]):
			var c: Dictionary = W.city_by_id[b["id"]]
			tx = c["x"]
			tz = c["z"]
		_truck_active(true)
		_teleport_truck(tx, tz)
	else:
		_truck_active(true)
	flight = {}


func _on_plane_crash() -> void:
	money -= 5000
	hud.flash()
	hud.toast(tr("Lėktuvo avarija! Remontas ir draudimas: −5 000 €"))
	_end_flight(false)


func _teleport_truck(x: float, z: float) -> void:
	_set_origin(Vector2(x, z))
	var n: int = W.nearest_node(x, z)
	var yaw := 0.0
	if n >= 0 and W.ADJ[n].size() > 0:
		var o: int = W.ADJ[n][0][0]
		yaw = atan2(W.NX[o] - W.NX[n], W.NZ[o] - W.NZ[n])
	truck.freeze = true
	truck.place(Vector3(0, _ground_y(x, z) + 1.5, 0), yaw)
	_last_data = Vector2(x, z)
	_update_chunks()
	await _build_near_now()
	truck.place(Vector3(0, _ground_y(x, z) + 1.5, 0), yaw)
	if trailer.visible:
		trailer.attach(_hitch_data(), _truck_fwd_data())
	await get_tree().physics_frame
	truck.freeze = false


func _plane_camera(dt: float) -> void:
	var t: Transform3D = plane.global_transform
	var f: Vector3 = t.basis.z
	if cam_mode == 1:
		cam.global_transform = Transform3D(t.basis * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.06), t * Vector3(0, 4.6, 13.6))
		cam.fov = 66.0
		return
	var flat := Vector3(f.x, 0.0, f.z).normalized() if Vector2(f.x, f.z).length() > 0.01 else Vector3.BACK
	var target := t.origin - flat * 42.0 + Vector3.UP * 11.0
	cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-dt * 4.0))
	cam.look_at(t.origin + f * 12.0 + Vector3.UP * 3.0, Vector3.UP)
	cam.fov = lerpf(cam.fov, 62.0 + plane.speed * 0.08, minf(1.0, dt * 2.0))


# ---------------------------------------------------------------- jūrų uostai ir keltai
func _open_port() -> void:
	var a: Dictionary = at_port
	var items := []
	var opts := []
	for b in W.ports:
		if b["id"] == a["id"]:
			continue
		var km: float = W.real_km(Vector2(b["x"] - a["x"], b["z"] - a["z"]).length()) * 1.2
		if km < 80.0 or km > 1500.0:
			continue
		opts.append([km, b])
	opts.sort_custom(func(x, y): return x[0] < y[0])
	items.append([tr("Keltai (su tavo transporto priemone ir kroviniu):"), false])
	for i in mini(6, opts.size()):
		var km: float = opts[i][0]
		var b: Dictionary = opts[i][1]
		var price := int(km * 1.3 + 150.0)
		items.append([tr("Keltas į %s  ·  %d km  ·  %s €  ·  ~%d val.") % [b["name"], int(km), HUD._fmt(price), maxi(1, int(km / 30.0))], _start_ferry.bind(b, price, km)])
	hud.open_menu(tr("Uostas  ·  ") + str(a["name"]), items)


func _make_ship() -> Node3D:
	var g := Node3D.new()
	var mk := func(size: Vector3, p: Vector3, c: Color) -> void:
		var bm := BoxMesh.new()
		bm.size = size
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.5
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = m
		mi.position = p
		g.add_child(mi)
	mk.call(Vector3(24, 8, 120), Vector3(0, 1.0, 0), Color(0.1, 0.18, 0.4))
	mk.call(Vector3(24.2, 1.5, 120.2), Vector3(0, 5.4, 0), Color(0.92, 0.92, 0.9))
	mk.call(Vector3(20, 9, 40), Vector3(0, 10.5, 10), Color(0.95, 0.95, 0.94))
	mk.call(Vector3(20.2, 1.4, 40.2), Vector3(0, 12.0, 10), Color(0.06, 0.08, 0.12))
	mk.call(Vector3(4, 6, 5), Vector3(0, 18.0, -2), Color(0.8, 0.15, 0.1))
	mk.call(Vector3(16, 3, 12), Vector3(0, 16.5, 26), Color(0.95, 0.95, 0.94))
	var lb := Label3D.new()
	lb.text = tr("EUROPOS KELTAS")
	lb.font_size = 120
	lb.pixel_size = 0.05
	lb.position = Vector3(12.2, 3.0, 0)
	lb.rotation = Vector3(0, PI * 0.5, 0)
	lb.modulate = Color(1, 1, 1)
	g.add_child(lb)
	return g


func _start_ferry(b: Dictionary, price: int, km: float) -> void:
	if money < price:
		hud.toast(tr("Nepakanka pinigų."))
		return
	money -= price
	hud.close_menu()
	_ferry_from = at_port
	_ferry_to = b
	_ferry_to["km"] = km
	_ferry_dir = W.water_dir(at_port["x"], at_port["z"])
	_ferry_pos = Vector2(at_port["x"], at_port["z"]) + _ferry_dir * 140.0
	_ferry_t = 0.0
	_truck_active(false)
	_ferry_node = _make_ship()
	world_root.add_child(_ferry_node)
	_ferry_node.position = Vector3(_ferry_pos.x, 0.0, _ferry_pos.y)
	_ferry_node.rotation.y = atan2(_ferry_dir.x, _ferry_dir.y)
	mode = "ferry"
	hud.set_mirror(false)
	hud.toast(tr("Keltas išplaukia į %s...") % b["name"])


func _update_ferry(dt: float) -> void:
	_ferry_t += dt
	_ferry_pos += _ferry_dir * 9.0 * dt
	_ferry_node.position = Vector3(_ferry_pos.x, 0.0, _ferry_pos.y)
	# kamera sukasi aplink keltą
	var a := _ferry_t * 0.25 + 0.8
	var c := _ferry_node.global_position
	cam.global_position = c + Vector3(cos(a) * 110.0, 38.0, sin(a) * 110.0)
	cam.look_at(c + Vector3(0, 8, 0), Vector3.UP)
	cam.fov = 55.0
	if _ferry_t > 9.0:
		_ferry_node.queue_free()
		_ferry_node = null
		mode = "road"
		var km: float = _ferry_to["km"]
		game_min += clampf(km * 2.0, 60.0, 900.0)
		while game_min >= 1440.0:
			game_min -= 1440.0
			_new_day()
		var wd: Vector2 = W.water_dir(_ferry_to["x"], _ferry_to["z"])
		var land := Vector2(_ferry_to["x"], _ferry_to["z"]) - wd * 60.0
		_truck_active(true)
		_teleport_truck(land.x, land.y)
		if not job.is_empty():
			_make_route()
		hud.toast(tr("Atplaukei į %s!") % _ferry_to["name"])


func _hide_help() -> void:
	if hud._help.visible:
		hud.toggle_help()


func _auto_quality(dt: float) -> void:
	if not _auto_q:
		return
	_fps_t += dt
	if _fps_t < 0.0:
		return
	_fps_n += 1
	if _fps_t >= 6.0:
		var fps := _fps_n / _fps_t
		_fps_t = 0.0
		_fps_n = 0
		if fps < 27.0 and quality > 0:
			set_quality(quality - 1)
			hud.toast(tr("Grafika sumažinta dėl greičio (F3 – keisti)"))
		elif fps > 58.0 and quality < 2 and _raised < 1:
			_raised += 1
			set_quality(quality + 1)
			hud.toast(tr("Kompiuteris spėja – grafika padidinta (F3 – keisti)"))


func set_quality(q: int) -> void:
	quality = q
	env.ssao_enabled = q >= 2
	env.glow_enabled = q >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [90.0, 180.0, 260.0][q]
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if q == 2 else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = [0.6, 0.77, 1.0][q]
	vp.fsr_sharpness = 0.3
	view_r = 2 if q == 0 else 3
	sun.light_angular_distance = 0.5 if q == 2 else 0.0
	if traffic != null:
		traffic.max_cars = [8, 14, 20][q]
	sun.shadow_blur = 1.5 if q == 2 else 1.0
	if q == 0 and hud.mirror_on():
		hud.set_mirror(false)


func _update_weather(dt: float) -> void:
	var now := day * 1440.0 + game_min
	if now > wx_until:
		var season := int((day - 1) / 7) % 4
		var r := randf()
		var nw := 0
		if season == 3:
			nw = 0 if r < 0.3 else (1 if r < 0.55 else (4 if r < 0.85 else 3))
		else:
			nw = 0 if r < 0.4 else (1 if r < 0.65 else (2 if r < 0.88 else 3))
		if nw != weather:
			weather = nw
			hud.toast([tr("Oras giedrėja"), tr("Debesuojasi"), tr("Prasidėjo lietus – stabdymas ilgesnis"), tr("Rūkas – važiuok atsargiai"), tr("Sninga – kelias slidus!")][weather])
		wx_until = now + 120.0 + randf() * 300.0
	var tgt := {"over": [0.0, 0.45, 0.9, 0.7, 0.85][weather], "rain": 1.0 if weather == 2 else 0.0, "fog": 1.0 if weather == 3 else 0.0, "snow": 1.0 if weather == 4 else 0.0}
	for k in wx:
		wx[k] = move_toward(wx[k], tgt[k], dt * 0.05)
	env.ssr_enabled = quality >= 2 and wx["rain"] > 0.3
	rain.emitting = wx["rain"] > 0.05
	rain.amount_ratio = clampf(wx["rain"], 0.05, 1.0)
	snow.emitting = wx["snow"] > 0.05
	snow.amount_ratio = clampf(wx["snow"], 0.05, 1.0)


func _update_camera(dt: float) -> void:
	if mode == "air":
		_plane_camera(dt)
		return
	if mode == "ferry":
		return
	var t: Transform3D = truck.global_transform
	var fwd := t.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.BACK
	if not orbiting:
		cam_yaw = lerpf(cam_yaw, 0.0, minf(1.0, dt * (0.8 if absf(truck.speed) > 2.0 else 0.25)))
	match cam_mode:
		0, 2:
			var yaw := atan2(fwd.x, fwd.z) + cam_yaw
			var back := Vector3(sin(yaw), 0.0, cos(yaw))
			var dist: float = (cam_dist * [1.0, 1.15, 0.55][truck.vtype] + (8.0 if trailer.visible else 0.0)) if cam_mode == 0 else 60.0
			var height: float = 3.6 + dist * 0.22 if cam_mode == 0 else 38.0
			var target: Vector3 = t.origin - back * dist + Vector3.UP * height
			var gy: float = W.th(target.x + origin.x, target.z + origin.y)
			target.y = maxf(target.y, gy + 1.5)
			cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-dt * 6.0))
			cam.look_at(t.origin + Vector3.UP * 2.2 + fwd * 3.0, Vector3.UP)
			cam.fov = lerpf(cam.fov, 60.0 + absf(truck.speed) * 0.35, minf(1.0, dt * 2.0))
		1:
			var b := t.basis * Basis(Vector3.UP, PI + cam_yaw) * Basis(Vector3.RIGHT, -0.10)
			cam.global_transform = Transform3D(b, t * truck.eye)
			cam.fov = 64.0


func _unhandled_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			orbiting = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_dist = maxf(7.0, cam_dist - 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_dist = minf(45.0, cam_dist + 1.5)
	elif event is InputEventMouseMotion and orbiting:
		cam_yaw -= event.relative.x * 0.006
	if event.is_action_pressed("pause"):
		if hud.is_menu_open():
			hud.close_menu()
		else:
			_open_pause()
		return
	if event.is_action_pressed("ind_left"):
		truck.set_ind(-1)
	elif event.is_action_pressed("ind_right"):
		truck.set_ind(1)
	elif event.is_action_pressed("hazard"):
		truck.set_ind(2)
	elif event.is_action_pressed("company"):
		career.open_company()
	elif event.is_action_pressed("logbook"):
		_open_logbook()
	elif event.is_action_pressed("photo"):
		_photo()
	elif event.is_action_pressed("cruise"):
		_toggle_cruise()
	elif event.is_action_pressed("cruise_up"):
		_cruise_step(5.0)
	elif event.is_action_pressed("cruise_down"):
		_cruise_step(-5.0)
	elif event.is_action_pressed("radio"):
		hud.toast(radio.toggle())
	if event.is_action_pressed("interact"):
		if hud.is_menu_open():
			hud.close_menu()
		else:
			_open_place_menu()
	elif event.is_action_pressed("camera"):
		cam_mode = (cam_mode + 1) % 3
		cam_yaw = 0.0
		hud.toast([tr("Kamera: iš už nugaros"), tr("Kamera: kabina"), tr("Kamera: iš viršaus")][cam_mode])
	elif event.is_action_pressed("lights"):
		truck.manual_lights = (truck.manual_lights + 2) % 3 - 1
		hud.toast([tr("Žibintai: automatiniai"), tr("Žibintai išjungti"), tr("Žibintai įjungti")][truck.manual_lights + 1])
	elif event.is_action_pressed("reset"):
		truck.reset_upright()
	elif event.is_action_pressed("tow"):
		_tow()
	elif event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("mirror"):
		hud.set_mirror(not hud.mirror_on())
	elif event.is_action_pressed("fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event.is_action_pressed("quality"):
		_auto_q = false
		set_quality((quality + 2) % 3)
		hud.toast(tr("Grafika: ") + [tr("žema"), tr("vidutinė"), tr("aukšta")][quality])
	elif event.is_action_pressed("bigmap"):
		hud.toggle_bigmap()
	elif event.is_action_pressed("zoom_map"):
		hud.minimap.mpp = 5.0 if hud.minimap.mpp > 10.0 else 14.0
	elif hud.is_menu_open() and not at_city.is_empty() and job.is_empty():
		for i in 3:
			if event.is_action_pressed("pick%d" % (i + 1)) and i < offers.size():
				_accept(i)


# ---------------------------------------------------------------- vietos, užsakymai
func _update_places() -> void:
	var p := player_data_pos()
	at_city = {}
	at_station = {}
	at_airport = {}
	at_port = {}
	var cd: Dictionary = W.city_dist(p.x, p.y)
	var cc: Dictionary = cd["c"]
	if cd["d"] < 60.0:
		at_city = cc
	elif cc.get("has_depot", false) and p.distance_to(cc["dock"]) < 40.0:
		at_city = cc
	else:
		at_airport = {}
		at_port = {}
		for a in W.airports:
			if absf(a["x"] - p.x) < 600.0 and absf(a["z"] - p.y) < 600.0:
				at_airport = a
		for pt in W.ports:
			if absf(pt["x"] - p.x) < 170.0 and absf(pt["z"] - p.y) < 170.0:
				at_port = pt
		for s in W.near_list(W.station_chunks, p.x, p.y):
			if absf(s["x"] - p.x) < 40.0 and absf(s["z"] - p.y) < 40.0:
				at_station = s
				break


func _open_place_menu() -> void:
	if mode != "road":
		return
	if absf(truck.speed) > 2.0:
		hud.toast(tr("Pirma sustok."))
		return
	var items := []
	var price := 1.55
	if not at_city.is_empty():
		var c = at_city
		if not job.is_empty() and job["to"] == c["i"]:
			var pk := _parked_ok()
			items.append([tr("Pristatyti krovinį: %s  (~%s €)%s") % [Lang.name(job["cargo"]), HUD._fmt(_job_pay(pk)), tr("  +20 % už parkavimą!") if pk else ""], _deliver])
			if not pk and c.get("has_depot", false):
				items.append([tr("Patarimas: atbuline pastatyk priekabą žalioje vietoje prie sandėlio rampos – gausi +20 %."), false])
		elif job.is_empty():
			_make_offers(c)
			items.append([tr("Užsakymai (spausk 1–3):"), false])
			for i in offers.size():
				var o = offers[i]
				var tons_s: String = (tr(" (%d t)") % int(o["tons"])) if o["tons"] > 0.0 else ""
				var star: String = "★ " if o.get("star", false) else ""
				items.append([star + "%d.  %s%s → %s  ·  %d km  ·  %s €" % [i + 1, Lang.name(o["cargo"]), tons_s, W.cities[o["to"]]["name"], int(o["km"]), HUD._fmt(o["pay"])], _accept.bind(i)])
		else:
			items.append([tr("Turi užsakymą į %s.") % W.cities[job["to"]]["name"], false])
		price = 1.55
	elif not at_station.is_empty():
		price = 1.68
	elif not at_airport.is_empty():
		_open_airport()
		return
	elif not at_port.is_empty():
		_open_port()
		return
	else:
		hud.toast(tr("Sustok mieste, degalinėje, oro uoste ar jūrų uoste."))
		return
	var need := int(truck.tank - truck.fuel)
	items.append([tr("Įpilti kuro: %d L  ·  %s €") % [need, HUD._fmt(int(need * price))], _refuel.bind(price)])
	if truck.damage > 0.5:
		items.append([tr("Remontas: %s €") % HUD._fmt(int(truck.damage * 70.0)), _repair])
	if fatigue > 15.0:
		items.append([tr("Miegoti 8 valandas (nuovargis %d %%)") % int(fatigue), _sleep])
	if truck.dirt > 0.05:
		items.append([tr("Plovykla (purvas %d %%) – 40 €") % int(truck.dirt * 100.0), _wash])
	if not at_city.is_empty():
		items.append([tr("Transporto priemonių salonas ir dažymas"), _open_dealer])
		items.append([tr("Įmonė: garažai, vairuotojai, bankas, įgūdžiai (J)"), career.open_company])
	var title: String = at_city["name"] if not at_city.is_empty() else tr("Degalinė")
	hud.open_menu(title, items)


func _make_offers(c) -> void:
	offers.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(c["id"]) + str(day) + str(int(game_min / 180.0)))
	var tries := 0
	while offers.size() < 3 and tries < 200:
		tries += 1
		var t = W.cities[rng.randi() % W.cities.size()]
		if t["id"] == c["id"]:
			continue
		var km: float = W.real_km(Vector2(t["x"] - c["x"], t["z"] - c["z"]).length()) * 1.25
		if truck.vtype == 1:
			if km < 60.0 or km > 550.0:
				continue
			var pax := 16 + rng.randi() % 34
			offers.append({"type": "bus", "to": t["i"], "from": c["i"], "cargo": tr("Keleiviai (%d)") % pax, "km": km, "pay": int(pax * (km * 0.11 + 6.0) * career.pay_mult()), "tons": 0.0})
			continue
		if truck.vtype == 2:
			if km < 30.0 or km > 450.0:
				continue
			offers.append({"type": "courier", "to": t["i"], "from": c["i"], "cargo": tr("Siunta"), "km": km, "pay": int((km * 1.8 + 120.0) * career.pay_mult()), "tons": 0.0, "deadline": km * 1.1 + 40.0})
			continue
		if km < 120.0 or km > career.max_km():
			continue
		var cg: Array = CARGO[rng.randi() % CARGO.size()]
		if cg[0] == "Chemikalai" and career.skills["adr"] < 1:
			continue
		offers.append({"type": "cargo", "to": t["i"], "from": c["i"], "cargo": cg[0], "km": km, "pay": int((km * cg[1] + 300.0) * career.pay_mult()), "tons": float(8 + rng.randi() % 17)})
	offers.sort_custom(func(a, b): return a["km"] < b["km"])
	var dj := _daily_job()
	if truck.vtype == 0 and not dj.is_empty() and dj["from"] == c["i"]:
		offers.pop_back()
		offers.push_front(dj)


func _accept(i: int) -> void:
	if i >= offers.size():
		return
	job = offers[i]
	job["t0"] = day * 1440.0 + game_min
	hud.close_menu()
	var extra := tr(" Puspriekabė prikabinta!") if job.get("type", "cargo") == "cargo" else (tr(" Keleiviai įlipo.") if job["type"] == "bus" else tr(" Spėk per %d min!") % int(job["deadline"]))
	hud.toast(tr("Užsakymas priimtas: %s į %s.%s") % [Lang.name(job["cargo"]), W.cities[job["to"]]["name"], extra])
	_hook_trailer()
	_make_route()


func _make_route() -> void:
	if job.is_empty():
		route = PackedVector2Array()
		return
	var p := player_data_pos()
	var from: int = W.nearest_node(p.x, p.y)
	var to: int = W.cities[job["to"]]["node"]
	route = W.route(from, to)
	if route.size() > 0:
		route.insert(0, p)


func _check_route() -> void:
	if route.size() < 2:
		_make_route()
		return
	var p := player_data_pos()
	var best := 1e9
	var bi := 0
	for i in route.size():
		var d := p.distance_to(route[i])
		if d < best:
			best = d
			bi = i
	if best > 180.0:
		_make_route()
	elif bi > 2:
		route = route.slice(bi - 1)


## Ar priekaba tvarkingai pastatyta prie žalios rampos vietos
func _parked_ok() -> bool:
	if job.is_empty() or not trailer.visible:
		return false
	var c: Dictionary = W.cities[job["to"]]
	if not c.get("has_depot", false):
		return false
	var tdir: Vector2 = (_hitch_data() - trailer.axle).normalized()
	var rear: Vector2 = trailer.axle - tdir * 1.6
	return rear.distance_to(c["dock"]) < 3.5 and tdir.dot(c["dock_n"]) > 0.94


func _job_pay(parked: bool) -> int:
	var cd: float = job.get("cdmg", 0.0)
	var pay := float(job["pay"]) * (1.0 - cd / 100.0 * 0.8)
	if parked:
		pay *= 1.2
	if job.get("type", "cargo") == "courier":
		pay *= 1.25 if _courier_left() >= 0.0 else 0.7
	return int(pay)


func _courier_left() -> float:
	var now := day * 1440.0 + game_min
	return float(job["t0"]) + float(job["deadline"]) - now


func _deliver() -> void:
	var pk := _parked_ok()
	var pay := _job_pay(pk)
	money += pay
	deliveries += 1
	var cd: float = job.get("cdmg", 0.0)
	var msg := tr("Krovinys pristatytas! +%s €") % HUD._fmt(pay)
	if job.get("star", false):
		msg = "★ " + msg
	if cd > 1.0:
		msg += tr("  (krovinys apgadintas %d %%)") % int(cd)
	if pk:
		msg += tr("  · tobulas parkavimas +20 %")
		career.unlock("perfect")
	hud.toast(msg)
	career.add_xp(int(job["km"] * 1.5) + (150 if pk else 0) + (100 if cd < 1.0 else 0))
	career.countries[W.cities[job["to"]]["country"]] = true
	var hr := game_min / 60.0
	if hr < 5.0 or hr >= 22.0:
		career.unlock("night")
	career.check_stats()
	_log_delivery(pay)
	job = {}
	route = PackedVector2Array()
	_hook_trailer()
	hud.close_menu()
	_save_game()


func _refuel(price: float) -> void:
	var need: float = truck.tank - truck.fuel
	var can := minf(need, maxf(0.0, money) / price)
	truck.fuel += can
	money -= int(can * price)
	hud.toast(tr("Įpilta %d L kuro") % int(can))
	_open_place_menu()


func _repair() -> void:
	var cost := int(truck.damage * 70.0)
	money -= cost
	truck.damage = 0.0
	hud.toast(tr("Sunkvežimis suremontuotas"))
	_open_place_menu()


func _tow() -> void:
	if truck.fuel > 20.0 and truck.damage < 95.0:
		hud.toast(tr("Pagalbos kviesti nereikia."))
		return
	money -= 600
	truck.fuel = maxf(truck.fuel, 120.0)
	truck.damage = minf(truck.damage, 60.0)
	hud.toast(tr("Atvyko pagalba: įpilta kuro, sutaisyta (−600 €)"))


func _on_crash(amount: float) -> void:
	if not job.is_empty():
		job["cdmg"] = minf(100.0, float(job.get("cdmg", 0.0)) + amount * 0.7)
	if amount > 4.0:
		hud.toast(tr("Avarija! Žala +%d %%%s") % [int(amount), tr("  ·  krovinys apgadintas") if not job.is_empty() else ""])


func _update_hud() -> void:
	var h := int(game_min / 60.0)
	var mi := int(game_min) % 60
	var vname: String = TRUCKS[model]["name"] if truck.vtype == 0 else Lang.name(VEHICLES[truck.vtype][0])
	var info := tr("%s   ·   Lygis %d   ·   Pristatymai: %d   ·   %d km") % [vname, career.level, deliveries, int(km_total)]
	if truck.cruise > 0.0:
		info += "   ·   " + tr("Kruizas %d km/h") % int(round(truck.cruise * 3.6))
	if truck.cruise_cancelled:
		truck.cruise_cancelled = false
		hud.toast(tr("Kruizo kontrolė išjungta"))
	hud.update_fatigue(fatigue)
	var wname: String = [tr("giedra"), tr("debesuota"), tr("lietus"), tr("rūkas"), tr("sninga")][weather]
	var sname: String = [tr("pavasaris"), tr("vasara"), tr("ruduo"), tr("žiema")][int((day - 1) / 7) % 4]
	hud.update_stats(money, tr("%02d:%02d  ·  %d diena  ·  %s, %s") % [h, mi, day, sname, wname], truck.fuel, truck.tank, truck.damage, info)
	var p := player_data_pos()
	var cdl: Dictionary = W.city_dist(p.x, p.y)
	if cdl["d"] < cdl["c"]["Rs"] + 150.0:
		limit = 50
	else:
		var nrl: Dictionary = W.nearest_road(p.x, p.y, 30.0)
		limit = 90 if nrl["e"] >= 0 and W.EK[nrl["e"]] == 0 else 80
	if mode == "air":
		hud.update_speed(plane.speed * 3.6, 0, 600.0 + plane.throttle * 1800.0, truck.fuel / truck.tank, 0)
	else:
		hud.update_speed(truck.speed * 3.6, truck.gear, truck.rpm, truck.fuel / truck.tank, limit)
	if not job.is_empty():
		var t = W.cities[job["to"]]
		var dist: float = W.real_km(p.distance_to(Vector2(t["x"], t["z"])))
		var cdm: float = job.get("cdmg", 0.0)
		if job.get("type", "cargo") == "courier":
			var lm := _courier_left()
			hud.set_job(tr("Siunta → %s   ·   liko ~%d km   ·   %s   ·   %s €") % [t["name"], int(dist), (tr("laikas %d:%02d") % [int(lm / 60.0), int(lm) % 60]) if lm >= 0.0 else tr("VĖLUOJI!"), HUD._fmt(_job_pay(false))])
			return
		hud.set_job(tr("%s → %s   ·   liko ~%d km   ·   %s €   ·   krovinys %d %%") % [Lang.name(job["cargo"]), t["name"], int(dist), HUD._fmt(_job_pay(false)), int(100.0 - cdm)])
	else:
		hud.set_job("")
	var hint := ""
	if mode == "air":
		var dest: Dictionary = flight["to"]
		var dk: float = W.real_km(plane.data_pos().distance_to(Vector2(dest["x"], dest["z"])))
		hint = tr("Aukštis %d m  ·  trauka %d %%  ·  %s: %d km   (Shift/Ctrl – trauka, W/S – nosis, A/D – posūkis)") % [int(plane.altitude() * 3.0), int(plane.throttle * 100.0), dest["name"], int(dk)]
		if plane.on_ground and plane.speed < 3.0 and dk > 5.0:
			hint = tr("Didink trauką (Shift), įsibėgėk iki ~220 km/h ir kelk nosį (S)")
		hud.set_hint(hint)
		return
	elif mode == "ferry":
		hud.set_hint(tr("Plaukiama keltu į %s...") % _ferry_to["name"])
		return
	elif _focus_hint > 0.0 and absf(truck.speed) < 0.5:
		hint = tr("Jei klavišai neveikia – spustelk pele žaidimo vaizdą. Važiuoti: W / A / S / D")
	elif truck.fuel <= 0.0:
		hint = tr("Baigėsi kuras! Spausk T – pagalba kelyje (600 €)")
	elif not at_city.is_empty() and not job.is_empty() and job["to"] == at_city["i"]:
		hint = tr("Puikiai pastatyta! Spausk E ir pristatyk (+20 %)") if _parked_ok() else tr("Atbuline pastatyk priekabą žalioje vietoje prie rampos (+20 %) arba spausk E")
	elif not at_city.is_empty():
		hint = tr("%s – sustok ir spausk E") % at_city["name"]
	elif not at_station.is_empty():
		hint = tr("Degalinė – sustok ir spausk E")
	elif fatigue > 85.0:
		hint = tr("Labai pavargęs! Sustok mieste ar degalinėje ir pamiegok (E)")
	elif truck.fuel < truck.tank * 0.2:
		hint = tr("Mažai kuro! Ieškok degalinės (D žemėlapyje) arba miesto.")
	elif job.is_empty():
		var cd: Dictionary = W.city_dist(p.x, p.y)
		hint = tr("Važiuok į miestą %s (%d km) ir paimk užsakymą") % [cd["c"]["name"], int(W.real_km(cd["d"]))]
	hud.set_hint(hint)


# ---------------------------------------------------------------- išsaugojimas
func _save_game() -> void:
	if truck == null:
		return
	if mode != "road":
		return
	var cf := ConfigFile.new()
	var p := player_data_pos()
	cf.set_value("game", "money", money)
	cf.set_value("game", "x", p.x)
	cf.set_value("game", "z", p.y)
	cf.set_value("game", "yaw", atan2(truck.global_transform.basis.z.x, truck.global_transform.basis.z.z))
	cf.set_value("game", "fuel", truck.fuel)
	cf.set_value("game", "damage", truck.damage)
	cf.set_value("game", "time", game_min)
	cf.set_value("game", "day", day)
	cf.set_value("game", "deliveries", deliveries)
	cf.set_value("game", "km", km_total)
	cf.set_value("game", "job", job)
	cf.set_value("game", "owned", owned)
	cf.set_value("game", "model", model)
	cf.set_value("game", "paint", paint)
	cf.set_value("game", "fatigue", fatigue)
	cf.set_value("game", "career", career.to_dict())
	cf.set_value("game", "vtype", truck.vtype)
	cf.set_value("game", "owned_veh", owned_veh)
	cf.set_value("game", "license", license)
	cf.set_value("game", "dirt", truck.dirt)
	cf.set_value("game", "volume", volume)
	cf.set_value("game", "logbook", logbook)
	cf.save(SAVE_PATH)


func _load_game() -> Dictionary:
	var c: Dictionary = W.city_by_id["vilnius"]
	var o: int = W.ADJ[c["node"]][0][0] if W.ADJ[c["node"]].size() > 0 else c["node"]
	var yaw0 := atan2(W.NX[o] - c["x"], W.NZ[o] - c["z"])
	var start := {"x": c["x"], "z": c["z"], "yaw": yaw0}
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return start
	money = int(cf.get_value("game", "money", 4000))
	start["x"] = float(cf.get_value("game", "x", c["x"]))
	start["z"] = float(cf.get_value("game", "z", c["z"]))
	start["yaw"] = float(cf.get_value("game", "yaw", yaw0))
	game_min = float(cf.get_value("game", "time", 480.0))
	day = int(cf.get_value("game", "day", 1))
	deliveries = int(cf.get_value("game", "deliveries", 0))
	km_total = float(cf.get_value("game", "km", 0.0))
	owned = cf.get_value("game", "owned", [0])
	model = int(cf.get_value("game", "model", 0))
	paint = int(cf.get_value("game", "paint", 0))
	fatigue = float(cf.get_value("game", "fatigue", 0.0))
	var cdict = cf.get_value("game", "career", {})
	if typeof(cdict) == TYPE_DICTIONARY:
		career.from_dict(cdict)
	volume = float(cf.get_value("game", "volume", 1.0))
	var lb = cf.get_value("game", "logbook", [])
	if typeof(lb) == TYPE_ARRAY:
		logbook = lb
	owned_veh = cf.get_value("game", "owned_veh", [0])
	license = bool(cf.get_value("game", "license", false))
	truck.dirt = float(cf.get_value("game", "dirt", 0.0))
	AudioServer.set_bus_mute(0, volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	var j = cf.get_value("game", "job", {})
	if typeof(j) == TYPE_DICTIONARY and j.has("to"):
		job = j
	call_deferred("_restore_truck_state", float(cf.get_value("game", "fuel", 520.0)), float(cf.get_value("game", "damage", 0.0)))
	return start


func _restore_truck_state(fuel: float, dmg: float) -> void:
	truck.fuel = fuel
	truck.damage = dmg
	_apply_truck()
	apply_skills()
	if not job.is_empty():
		_make_route()
		while not started:
			await get_tree().process_frame
		await get_tree().physics_frame
		await get_tree().physics_frame
		_hook_trailer()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and started:
		_save_game()


# ---------------------------------------------------------------- v9: kruizas, nuotraukos, žurnalas, dienos užsakymas
func _toggle_cruise() -> void:
	if mode != "road":
		return
	if truck.cruise > 0.0:
		truck.cruise = 0.0
		hud.toast(tr("Kruizo kontrolė išjungta"))
		return
	var kmh: float = truck.speed * 3.6
	if kmh < 30.0:
		hud.toast(tr("Kruizo kontrolė įsijungia nuo 30 km/h"))
		return
	truck.cruise = round(kmh / 5.0) * 5.0 / 3.6
	hud.toast(tr("Kruizo kontrolė: %d km/h  (PgUp / PgDn – keisti, stabdys – išjungti)") % int(round(truck.cruise * 3.6)))
	_update_hud()


func _cruise_step(d: float) -> void:
	if mode != "road" or truck.cruise <= 0.0:
		return
	var kmh := clampf(round(truck.cruise * 3.6 / 5.0) * 5.0 + d, 30.0, 130.0)
	truck.cruise = kmh / 3.6
	hud.toast(tr("Kruizo kontrolė: %d km/h  (PgUp / PgDn – keisti, stabdys – išjungti)") % int(kmh))
	_update_hud()


## F12: nuotrauka be HUD, išsaugoma į Paveikslėliai/Roads of Europe
func _photo() -> void:
	hud.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	hud.visible = true
	if img == null:
		return
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if dir == "":
		dir = OS.get_user_data_dir()
	dir = dir.path_join("Roads of Europe")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("Roads of Europe %s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", " "))
	if img.save_png(path) == OK:
		hud.toast(tr("Nuotrauka išsaugota: %s") % path)
	else:
		hud.toast(tr("Nepavyko išsaugoti nuotraukos"))


func _log_delivery(pay: int) -> void:
	var from_name := "?"
	if job.has("from") and int(job["from"]) < W.cities.size():
		from_name = W.cities[job["from"]]["name"]
	logbook.push_front({"day": day, "time": "%02d:%02d" % [int(game_min / 60.0), int(game_min) % 60],
		"from": from_name, "to": W.cities[job["to"]]["name"], "cargo": job["cargo"],
		"km": int(job["km"]), "pay": pay, "star": job.get("star", false)})
	if logbook.size() > 60:
		logbook.resize(60)


## G: iš viso, rekordai ir paskutinės kelionės
func _open_logbook() -> void:
	var items := []
	var earned := 0
	var best := {}
	var longest := {}
	for e in logbook:
		earned += int(e["pay"])
		if best.is_empty() or int(e["pay"]) > int(best["pay"]):
			best = e
		if longest.is_empty() or int(e["km"]) > int(longest["km"]):
			longest = e
	items.append([tr("Iš viso: %d pristatymų  ·  %d km  ·  uždirbta %s € (paskutiniai %d)") % [deliveries, int(km_total), HUD._fmt(earned), logbook.size()], false])
	if not best.is_empty():
		items.append([tr("Brangiausias: %s → %s  ·  %s €") % [best["from"], best["to"], HUD._fmt(int(best["pay"]))], false])
		items.append([tr("Ilgiausias: %s → %s  ·  %d km") % [longest["from"], longest["to"], int(longest["km"])], false])
	var dj := _daily_job()
	if not dj.is_empty():
		items.append([tr("★ Šiandienos užsakymas: %s → %s  ·  %s  (+60 %%)") % [W.cities[dj["from"]]["name"], W.cities[dj["to"]]["name"], Lang.name(dj["cargo"])], false])
	items.append([tr("Paskutinės kelionės:"), false])
	if logbook.is_empty():
		items.append([tr("Dar nieko – pristatyk pirmą krovinį!"), false])
	for i in mini(15, logbook.size()):
		var e: Dictionary = logbook[i]
		items.append([("★ " if e.get("star", false) else "") + tr("%d d. %s  ·  %s → %s  ·  %s  ·  %d km  ·  %s €") % [int(e["day"]), e["time"], e["from"], e["to"], Lang.name(e["cargo"]), int(e["km"]), HUD._fmt(int(e["pay"]))], false])
	hud.open_menu(tr("Kelionių žurnalas"), items)


## Vienas gerai apmokamas krovinys per dieną (+60 %), tą dieną visiems tas pats.
func _daily_job() -> Dictionary:
	if W == null or W.cities.size() < 2:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily" + str(day))
	for k in 300:
		var a = W.cities[rng.randi() % W.cities.size()]
		var b = W.cities[rng.randi() % W.cities.size()]
		if a["id"] == b["id"]:
			continue
		var km: float = W.real_km(Vector2(b["x"] - a["x"], b["z"] - a["z"]).length()) * 1.25
		if km < 200.0 or km > minf(900.0, career.max_km()):
			continue
		var cg: Array = CARGO[rng.randi() % CARGO.size()]
		if cg[0] == "Chemikalai":
			continue
		return {"type": "cargo", "to": b["i"], "from": a["i"], "cargo": cg[0], "km": km,
			"pay": int((km * cg[1] + 300.0) * career.pay_mult() * 1.6), "tons": float(10 + rng.randi() % 12), "star": true}
	return {}


func _announce_daily() -> void:
	var dj := _daily_job()
	if dj.is_empty():
		return
	hud.toast(tr("★ Šiandienos užsakymas: %s → %s  ·  %s  (+60 %%)") % [W.cities[dj["from"]]["name"], W.cities[dj["to"]]["name"], Lang.name(dj["cargo"])])



# ---------------------------------------------------------------- atnaujinimai
func _start_updater() -> void:
	updater = UPDATER.new()
	add_child(updater)
	updater.cleanup()
	updater.checked.connect(_on_update_checked)
	updater.progress.connect(func(t): hud.toast(t))
	if updater.due():
		get_tree().create_timer(25.0).timeout.connect(func(): updater.check())


var _update_manual := false

func _on_update_checked(i: Dictionary) -> void:
	if i.has("error"):
		if _update_manual:
			hud.toast(tr("Nepavyko patikrinti atnaujinimų"))
		_update_manual = false
		return
	if i.get("newer", false):
		hud.toast(tr("Yra nauja Roads of Europe versija %s! Esc → Atnaujinti") % i["latest"])
		if _update_manual:
			_open_update()
	elif _update_manual:
		hud.toast(tr("Turite naujausią versiją (%s)") % i.get("current", ""))
	_update_manual = false


func _pause_update() -> void:
	if updater.info.get("newer", false):
		_open_update()
		return
	_update_manual = true
	hud.toast(tr("Tikrinama…"))
	updater.check()


func _open_update() -> void:
	var i: Dictionary = updater.info
	var items := []
	items.append([tr("Dabar turite %s, nauja versija: %s.") % [i.get("current", ""), i.get("latest", "")], false])
	if str(i.get("notes", "")) != "":
		items.append([str(i["notes"]), false])
	if str(i.get("asset", "")) != "":
		items.append([tr("Atnaujinti dabar (žaidimas atsidarys iš naujo)"), updater.install])
	else:
		items.append([tr("Atsisiųsti naują versiją"), updater.install])
	items.append([tr("Vėliau"), _open_pause])
	hud.open_menu(tr("Atnaujinimas"), items)
