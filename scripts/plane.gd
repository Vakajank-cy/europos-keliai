extends Node3D
## Lėktuvas su paprastu (arkadiniu) skrydžio modeliu.
## W / S – nosis žemyn / aukštyn, A / D – posūkis (pokrypis), Shift / Ctrl – trauka, Tarpas – stabdžiai ant žemės.

signal crashed

const TAKEOFF := 62.0           # m/s
const STALL := 48.0
const VMAX := 125.0
const GEAR_H := 2.2

var main
var pos := Vector3.ZERO          # duomenų koordinatės (x, aukštis, z)
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var speed := 0.0
var throttle := 0.0
var on_ground := true
var vs := 0.0                    # vertikalus greitis
var _audio: AudioStreamPlayer
var _pb: AudioStreamGeneratorPlayback
var _ph := 0.0
var _beacon: StandardMaterial3D
var _bt := 0.0


func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(size: Vector3, p: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = p
	add_child(mi)
	return mi


func _cyl(r1: float, r2: float, h: float, p: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r2
	cm.height = h
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	add_child(mi)
	return mi


func _ready() -> void:
	var white := _mat(Color(0.94, 0.95, 0.96), 0.3, 0.2)
	var blue := _mat(Color(0.08, 0.25, 0.6), 0.3, 0.3)
	var dark := _mat(Color(0.08, 0.09, 0.1), 0.4)
	var glass := _mat(Color(0.05, 0.08, 0.12), 0.05, 0.6)
	var metal := _mat(Color(0.7, 0.72, 0.75), 0.25, 0.9)
	_beacon = _mat(Color(1, 0.1, 0.1), 0.3)
	_beacon.emission_enabled = true
	_beacon.emission = Color(1, 0.1, 0.05)
	var R := PI * 0.5
	# fiuzeliažas (išilgai +Z)
	_cyl(1.7, 1.7, 26.0, Vector3(0, 3.6, 0), Vector3(R, 0, 0), white)
	_cyl(0.3, 1.7, 4.0, Vector3(0, 3.6, 15.0), Vector3(R, 0, 0), white)
	_cyl(1.7, 0.45, 7.0, Vector3(0, 4.1, -16.5), Vector3(R, 0, 0), white)
	_box(Vector3(2.2, 0.5, 1.2), Vector3(0, 4.3, 15.6), glass)
	_box(Vector3(3.42, 0.35, 24.0), Vector3(0, 4.0, 0.5), blue)
	for i in 18:
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.05, 0.32, 0.35), Vector3(1.69 * sx, 4.45, 11.0 - i * 1.25), dark)
	# sparnai, varikliai
	_box(Vector3(30.0, 0.45, 4.6), Vector3(0, 3.0, 1.0), white)
	for sx in [-1.0, 1.0]:
		_cyl(0.95, 0.95, 4.2, Vector3(6.5 * sx, 2.1, 2.6), Vector3(R, 0, 0), metal)
		_cyl(0.8, 0.8, 0.1, Vector3(6.5 * sx, 2.1, 4.75), Vector3(R, 0, 0), dark)
		_box(Vector3(0.4, 0.6, 0.2), Vector3(14.9 * sx, 3.0, 0.2), _beacon if sx > 0.0 else _mat(Color(0.1, 1, 0.3), 0.3))
	# uodega
	_box(Vector3(0.4, 6.0, 4.0), Vector3(0, 7.6, -18.0), blue)
	_box(Vector3(11.0, 0.35, 3.0), Vector3(0, 4.6, -18.5), white)
	_box(Vector3(0.5, 0.25, 0.5), Vector3(0, 10.7, -18.6), _beacon)
	# važiuoklė
	for g in [[0.0, 13.0], [2.4, 0.5], [-2.4, 0.5]]:
		_box(Vector3(0.25, 1.6, 0.25), Vector3(g[0], 1.6, g[1]), metal)
		_cyl(0.55, 0.55, 0.45, Vector3(g[0], 0.55, g[1]), Vector3(0, 0, R), dark)
	for sx in [-1.0, 1.0]:
		var lb := Label3D.new()
		lb.text = "ROADS OF EUROPE AIR"
		lb.font_size = 96
		lb.pixel_size = 0.02
		lb.modulate = Color(0.08, 0.25, 0.6)
		lb.double_sided = false
		lb.position = Vector3(1.72 * sx, 5.0, 3.0)
		lb.rotation = Vector3(0, PI * 0.5 * sx, 0)
		add_child(lb)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.12
	_audio = AudioStreamPlayer.new()
	_audio.stream = gen
	_audio.volume_db = -10.0
	add_child(_audio)
	_audio.play()
	_pb = _audio.get_stream_playback() as AudioStreamGeneratorPlayback


func start_at(x: float, z: float, heading: float) -> void:
	yaw = heading
	pitch = 0.0
	roll = 0.0
	speed = 0.0
	throttle = 0.0
	vs = 0.0
	on_ground = true
	pos = Vector3(x, main.ground_at(x, z) + GEAR_H, z)
	_sync()


func fwd() -> Vector3:
	return Basis.from_euler(Vector3(-pitch, yaw, 0.0), EULER_ORDER_YXZ) * Vector3(0, 0, 1)


func data_pos() -> Vector2:
	return Vector2(pos.x, pos.z)


func altitude() -> float:
	return pos.y - main.ground_at(pos.x, pos.z)


func _physics_process(dt: float) -> void:
	if main == null or not visible:
		return
	var up_in := Input.get_action_strength("brake") - Input.get_action_strength("accel")
	var turn_in := Input.get_axis("steer_right", "steer_left")
	if Input.is_action_pressed("throttle_up"):
		throttle = minf(1.0, throttle + dt * 0.5)
	if Input.is_action_pressed("throttle_down"):
		throttle = maxf(0.0, throttle - dt * 0.5)
	# trauka ir pasipriešinimas
	var acc := throttle * 9.0 - speed * speed * 0.00058 - (0.0 if not on_ground else 0.4)
	acc -= sin(pitch) * 9.8 * 0.6
	if on_ground and Input.is_action_pressed("handbrake"):
		acc -= 7.0
	speed = clampf(speed + acc * dt, 0.0, VMAX)
	var lift := clampf((speed - STALL) / (TAKEOFF - STALL), 0.0, 1.0)
	if on_ground:
		roll = move_toward(roll, 0.0, dt * 2.0)
		yaw += turn_in * dt * 0.45 * clampf(speed / 15.0, 0.0, 1.0) * (1.0 - lift * 0.7)
		if speed > TAKEOFF * 0.85 and up_in > 0.1:
			pitch = minf(0.25, pitch + up_in * dt * 0.35)
		else:
			pitch = move_toward(pitch, 0.0, dt * 0.4)
	else:
		var auth := clampf(speed / 70.0, 0.2, 1.2)
		pitch = clampf(pitch + up_in * dt * 0.6 * auth, -0.7, 0.6)
		roll = clampf(roll + turn_in * dt * 1.1 * auth, -1.0, 1.0)
		if turn_in == 0.0:
			roll = move_toward(roll, 0.0, dt * 0.35)
		yaw += roll * dt * 0.55 * clampf(speed / 80.0, 0.4, 1.3)
		if lift < 1.0:
			pitch = move_toward(pitch, -0.35, dt * (1.0 - lift) * 0.6)
	var f := fwd()
	var v := f * speed
	if not on_ground:
		v.y -= (1.0 - lift) * 14.0
	vs = v.y
	pos += v * dt
	var gy: float = main.ground_at(pos.x, pos.z)
	if pos.y <= gy + GEAR_H:
		if not on_ground:
			if vs < -7.0 or absf(roll) > 0.4 or pitch < -0.15:
				crashed.emit()
				return
			on_ground = true
		pos.y = gy + GEAR_H
		if pitch < 0.0:
			pitch = 0.0
	elif pos.y > gy + GEAR_H + 0.6:
		on_ground = false
	_sync()
	_bt += dt
	_beacon.emission_energy_multiplier = 6.0 if fmod(_bt, 1.2) < 0.15 else 0.0


func _sync() -> void:
	var o: Vector2 = main.origin
	global_transform = Transform3D(Basis.from_euler(Vector3(-pitch, yaw, -roll), EULER_ORDER_YXZ), Vector3(pos.x - o.x, pos.y, pos.z - o.y))


func _process(_dt: float) -> void:
	if _pb == null or not visible:
		return
	var n := _pb.get_frames_available()
	var f := 70.0 + throttle * 140.0 + speed * 0.6
	var inc := TAU * f / 22050.0
	for i in n:
		_ph = fmod(_ph + inc, TAU)
		var s := sin(_ph) * 0.08 + (randf() - 0.5) * (0.06 + throttle * 0.16)
		_pb.push_frame(Vector2(s, s))
