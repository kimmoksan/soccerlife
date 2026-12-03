extends Node3D
## 프로토타입: 쿼터뷰 도시 + 카툰 셰이딩 + 장소 루프 (집 / 훈련장 / 경기장 / 기자회견장)
## 지금은 임시 도형. Tripo 모델이 준비되면 _build_place / _build_player 의 메시만 교체한다.

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const PlayerScript := preload("res://scripts/player.gd")

const PLACES := [
	{"id": "home", "name": "집", "pos": Vector3(-30, 0, 25), "size": Vector3(8, 5, 8), "color": Color("f2c48d")},
	{"id": "training", "name": "훈련장", "pos": Vector3(30, 0, 25), "size": Vector3(14, 4, 10), "color": Color("8fd3a8")},
	{"id": "stadium", "name": "경기장", "pos": Vector3(30, 0, -28), "size": Vector3(22, 8, 16), "color": Color("7fb2f0")},
	{"id": "press", "name": "기자회견장", "pos": Vector3(-30, 0, -25), "size": Vector3(10, 6, 8), "color": Color("e9a0b4")},
]
const DAILY_PAY := 1_200_000  # 임시 일당(원). 연봉 시스템 들어오면 교체
const ROAD_HALF := 4.0
const CAM_DIST := 60.0

var font := SystemFont.new()
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var prompt: Label
var toast: Label
var current_place := {}
var day := 1
var money := 0
var trained_today := false


func _ready() -> void:
	font.font_names = PackedStringArray(["Malgun Gothic", "Noto Sans KR", "Apple SD Gothic Neo"])
	_setup_input()
	_build_environment()
	_build_ground()
	for p in PLACES:
		_build_place(p)
	_build_filler()
	_build_player()
	_build_hud()
	if "--capture" in OS.get_cmdline_user_args():
		_capture()


func _process(_delta: float) -> void:
	camera.position = player.position + camera.basis.z * CAM_DIST


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not current_place.is_empty():
		_interact(current_place.id)


# ---------- 게임 루프 (임시) ----------

func _interact(id: String) -> void:
	match id:
		"home":
			day += 1
			trained_today = false
			_toast("푹 잤다. %d일차 아침이 밝았다." % day)
		"training":
			if trained_today:
				_toast("오늘 훈련은 이미 끝났다. 집에 가서 쉬자.")
			else:
				trained_today = true
				money += DAILY_PAY
				_toast("훈련 지휘 완료. 일당 +%s" % _won(DAILY_PAY))
		"stadium":
			_toast("다음 홈경기는 토요일. (경기 시스템 준비 중)")
		"press":
			_toast("기자들이 질문을 기다리고 있다. (기자회견 준비 중)")
	_refresh_hud()


func _enter(p: Dictionary) -> void:
	current_place = p
	prompt.text = "[E]  %s 들어가기" % p.name
	prompt.visible = true


func _exit(p: Dictionary) -> void:
	if current_place == p:
		current_place = {}
		prompt.visible = false


# ---------- 월드 ----------

func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("bfe3f5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d6ff")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(150, 150)
	_mesh(plane, Color("9ccc7a"), Vector3.ZERO, false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)
	# 십자 도로
	for size in [Vector3(140, 0.05, ROAD_HALF * 2), Vector3(ROAD_HALF * 2, 0.05, 140)]:
		var b := BoxMesh.new()
		b.size = size
		_mesh(b, Color("d8d4cc"), Vector3(0, 0.025, 0), false)


func _build_place(p: Dictionary) -> void:
	var size: Vector3 = p.size
	var pos: Vector3 = p.pos
	var body_mesh := BoxMesh.new()
	body_mesh.size = size
	_mesh(body_mesh, p.color, pos + Vector3(0, size.y / 2, 0))
	var roof := BoxMesh.new()
	roof.size = Vector3(size.x + 0.8, 0.7, size.z + 0.8)
	_mesh(roof, p.color.darkened(0.35), pos + Vector3(0, size.y + 0.35, 0))
	_static_box(pos + Vector3(0, size.y / 2, 0), size)

	var label := Label3D.new()
	label.text = p.name
	label.font = font
	label.font_size = 96
	label.pixel_size = 0.025
	label.outline_size = 28
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = pos + Vector3(0, size.y + 3, 0)
	add_child(label)

	# 입구는 세로 도로 쪽 면, 입구에서 도로까지 길을 깐다
	var side := -signf(pos.x)
	var door := pos + Vector3(side * (size.x / 2 + 1.5), 0, 0)
	var path_len := absf(door.x) - ROAD_HALF
	var path := BoxMesh.new()
	path.size = Vector3(path_len, 0.04, 3)
	_mesh(path, Color("d8d4cc"), Vector3(signf(door.x) * (ROAD_HALF + path_len / 2), 0.02, pos.z), false)
	var mat := BoxMesh.new()
	mat.size = Vector3(2.4, 0.1, 3.2)
	_mesh(mat, Color("ffd43b"), door + Vector3(0, 0.05, 0), false)

	var area := Area3D.new()
	area.position = door + Vector3(0, 1, 0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3, 2, 4)
	cs.shape = sh
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(b): if b == player: _enter(p))
	area.body_exited.connect(func(b): if b == player: _exit(p))


func _build_filler() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		var pos := Vector3(rng.randf_range(-68, 68), 0, rng.randf_range(-68, 68))
		if not _is_free(pos, 2.5):
			continue
		_tree(pos, rng)
	# 외곽 배경 건물
	for i in 40:
		var pos := Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
		if maxf(absf(pos.x), absf(pos.z)) < 52 or not _is_free(pos, 6):
			continue
		var size := Vector3(rng.randf_range(5, 9), rng.randf_range(4, 14), rng.randf_range(5, 9))
		var b := BoxMesh.new()
		b.size = size
		var c := Color.from_hsv(rng.randf_range(0.0, 1.0), 0.18, 0.92)
		_mesh(b, c, pos + Vector3(0, size.y / 2, 0))
		_static_box(pos + Vector3(0, size.y / 2, 0), size)


func _is_free(pos: Vector3, margin: float) -> bool:
	if absf(pos.x) < ROAD_HALF + margin or absf(pos.z) < ROAD_HALF + margin:
		return false
	for p in PLACES:
		var size: Vector3 = p.size
		var d: Vector3 = (pos - p.pos).abs()
		if d.x < size.x / 2 + margin + 3 and d.z < size.z / 2 + margin:
			return false
		# 입구 길
		if absf(pos.z - p.pos.z) < 2 + margin and absf(pos.x) < absf(p.pos.x):
			return false
	return true


func _tree(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.25
	trunk.bottom_radius = 0.35
	trunk.height = 1.6
	_mesh(trunk, Color("8a5a3c"), pos + Vector3(0, 0.8, 0))
	var r := rng.randf_range(1.2, 1.9)
	var crown := SphereMesh.new()
	crown.radius = r
	crown.height = r * 2
	_mesh(crown, Color("6cbf5e").lerp(Color("3f8f4f"), rng.randf()), pos + Vector3(0, 1.6 + r * 0.8, 0))
	_static_box(pos + Vector3(0, 1, 0), Vector3(0.7, 2, 0.7))


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(-23, 1, 25)
	var body := CapsuleMesh.new()
	body.radius = 0.5
	body.height = 1.8
	var mi := MeshInstance3D.new()
	mi.mesh = body
	mi.material_override = _toon(Color("2f4fa8"))
	player.add_child(mi)
	var nose := BoxMesh.new()  # 바라보는 방향 표시
	nose.size = Vector3(0.5, 0.25, 0.3)
	var nm := MeshInstance3D.new()
	nm.mesh = nose
	nm.material_override = _toon(Color("f4f1ea"))
	nm.position = Vector3(0, 0.45, -0.5)
	player.add_child(nm)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.5
	sh.height = 1.8
	cs.shape = sh
	player.add_child(cs)
	add_child(player)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 34
	camera.rotation_degrees = Vector3(-35, 45, 0)
	add_child(camera)
	camera.position = player.position + camera.basis.z * CAM_DIST


# ---------- HUD ----------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 22
	root.theme = theme
	layer.add_child(root)

	hud = _panel_label(root)
	hud.position = Vector2(24, 20)

	prompt = _panel_label(_column(root, BoxContainer.ALIGNMENT_END, -48))
	prompt.visible = false
	toast = _panel_label(_column(root, BoxContainer.ALIGNMENT_BEGIN, 24))
	toast.modulate.a = 0.0
	_refresh_hud()


func _column(root: Control, align: BoxContainer.AlignmentMode, margin: int) -> VBoxContainer:
	# 화면 가운데 위/아래에 라벨을 붙이는 세로 칸
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = align
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if margin > 0:
		box.offset_top = margin
	else:
		box.offset_bottom = margin
	root.add_child(box)
	return box


func _panel_label(parent: Control) -> Label:
	var l := Label.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.12, 0.18, 0.82)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_color_override("font_color", Color("f4f1ea"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


func _refresh_hud() -> void:
	hud.text = "%d일차   ·   잔고 %s" % [day, _won(money)]


func _toast(text: String) -> void:
	toast.text = text
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(toast, "modulate:a", 0.0, 0.6)


# ---------- 유틸 ----------

func _toon(color: Color, outline := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	if outline:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		m.next_pass = o
	return m


func _mesh(mesh: Mesh, color: Color, pos: Vector3, outline := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _toon(color, outline)
	mi.position = pos
	add_child(mi)
	return mi


func _static_box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


func _won(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return "₩" + s + out


func _capture() -> void:
	var out := "user://capture.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	for i in 60:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
