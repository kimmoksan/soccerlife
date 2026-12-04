extends VehicleBody3D
## 내 차: 엔진 내장 VehicleBody3D (레이캐스트 바퀴 서스펜션). W/S 가속·후진, A/D 조향, Space 사이드 브레이크.
## 법규·사고 판정은 city.gd(_rules, on_crash). 이 파일은 조작감만.
## shortcut: 수동 튜닝 값. 차종(국산차~스포츠카)별 값은 소비 시스템에서 차를 살 때 정의

const ENGINE := 4200.0
const BRAKE_FORCE := 45.0
const STEER := 0.5
const TOP_SPEED := 45.0  # m/s

var city: Node3D
var active := false
var _last_v := Vector3.ZERO


func _ready() -> void:
	mass = 1250.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.2, 0)
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_hit)
	var col := Color("c0392b")
	_box(Vector3(1.85, 0.6, 4.3), col, Vector3(0, 0.55, 0))
	_box(Vector3(1.6, 0.55, 2.2), col.lightened(0.3), Vector3(0, 1.1, 0.25))
	_box(Vector3(1.5, 0.35, 0.05), Color("2a2a35"), Vector3(0, 1.1, -0.87))  # 앞유리
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.85, 1.1, 4.3)
	cs.shape = sh
	cs.position.y = 0.75
	add_child(cs)
	for x in [-0.85, 0.85]:
		for z in [-1.35, 1.4]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(x, 0.45, z)
			w.use_as_steering = z < 0
			w.use_as_traction = z > 0  # 후륜 구동
			w.wheel_radius = 0.36
			w.wheel_rest_length = 0.18
			w.suspension_travel = 0.2
			w.suspension_stiffness = 45.0
			w.suspension_max_force = 12000.0
			w.damping_compression = 2.2
			w.damping_relaxation = 2.8
			w.wheel_friction_slip = 2.6
			w.wheel_roll_influence = 0.15
			var tire := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.36
			tm.bottom_radius = 0.36
			tm.height = 0.26
			tire.mesh = tm
			tire.rotation.z = PI / 2
			tire.material_override = city.mat(Color("22232a"), false)
			w.add_child(tire)
			add_child(w)


func _box(size: Vector3, color: Color, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = city.mat(color)
	add_child(mi)


func _physics_process(delta: float) -> void:
	_last_v = linear_velocity
	if not active:
		engine_force = 0.0
		brake = 8.0
		return
	var throttle := Input.get_action_strength("move_up") - Input.get_action_strength("move_down")
	var steer_in := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var fwd_speed := -linear_velocity.dot(global_basis.z)  # 앞(−Z)이 +
	# 앞으로 가는 중에 S = 브레이크, 멈추면 후진
	if throttle < 0 and fwd_speed > 1.0:
		engine_force = 0.0
		brake = BRAKE_FORCE * -throttle
	else:
		brake = 0.0
		engine_force = -throttle * ENGINE * (1.0 if absf(fwd_speed) < TOP_SPEED else 0.0)
	if Input.is_key_pressed(KEY_SPACE):
		brake = BRAKE_FORCE * 0.6
	# 빠를수록 조향각을 줄인다 (고속 안정)
	var max_steer := STEER / (1.0 + absf(fwd_speed) / 15.0)
	steering = move_toward(steering, steer_in * max_steer, 2.5 * delta)


func _on_hit(other: Node) -> void:
	var impact := (_last_v - linear_velocity).length()
	if active and city:
		city.on_crash(other, maxf(impact, _last_v.length() * 0.5))
