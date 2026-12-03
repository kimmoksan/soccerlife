extends Node3D
## 프로토타입: 3인칭 도시 + 카툰 셰이딩 + 감독 커리어 루프.
## 지금은 임시 도형. Tripo 모델이 준비되면 _build_place / _make_chibi 의 메시만 교체한다.
## 실행 인자 (-- 뒤): --style=sd|comic  --capture --out=경로  --demo-match  --spawn=x,z  --look=x,z

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const INK_EDGES := preload("res://shaders/ink_edges.gdshader")
const PlayerScript := preload("res://scripts/player.gd")
const CareerScript := preload("res://scripts/career.gd")

const STYLES := {
	# 둥글고 밝은 SD 카툰: 옅은 그늘, 색 있는 얇은 외곽선, 가장자리 하이라이트
	"sd": {"shadow": 0.45, "hatch": false, "rim": 0.35, "outline": 0.07, "tint_outline": true,
		"sat": 0.85, "ink_edges": false, "sky": "6fb6ec", "horizon": "d9eef8", "sun": "fff4e0"},
	# 코믹 잉크: 진한 그늘 + 사선 해칭, 굵은 검은 선, 채도 높게
	"comic": {"shadow": 0.22, "hatch": true, "rim": 0.0, "outline": 0.14, "tint_outline": false,
		"sat": 1.25, "ink_edges": true, "sky": "5aa0d8", "horizon": "f1d29a", "sun": "ffe2b0"},
}
const PLACES := [
	{"id": "home", "name": "집", "pos": Vector3(-30, 0, 25), "size": Vector3(8, 5, 8), "color": Color("f2c48d")},
	{"id": "training", "name": "훈련장", "pos": Vector3(30, 0, 25), "size": Vector3(14, 4, 10), "color": Color("8fd3a8")},
	{"id": "stadium", "name": "경기장", "pos": Vector3(30, 0, -28), "size": Vector3(22, 8, 16), "color": Color("7fb2f0")},
	{"id": "press", "name": "기자회견장", "pos": Vector3(-30, 0, -25), "size": Vector3(10, 6, 8), "color": Color("e9a0b4")},
]
const KIT := Color("4aa3df")  # 한강 유나이티드 유니폼
const ROAD_HALF := 4.0
const MOUSE_SENS := 0.003

var style: Dictionary = STYLES.sd
var career = CareerScript.new()
var font := SystemFont.new()
var player: CharacterBody3D
var camera: Camera3D
var cam_pivot: Node3D
var cam_arm: SpringArm3D
var hud: Label
var prompt: Label
var toast: Label
var toast_tween: Tween
var dialog: Control
var dialog_title: Label
var dialog_body: Label
var dialog_buttons: VBoxContainer
var dialog_actions: Array = []
var current_place := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--style=") and STYLES.has(a.substr(8)):
			style = STYLES[a.substr(8)]
	font.font_names = PackedStringArray(["Malgun Gothic", "Noto Sans KR", "Apple SD Gothic Neo"])
	_setup_input()
	_build_environment()
	_build_ground()
	for p in PLACES:
		_build_place(p)
	_build_filler()
	_build_npcs()
	_build_player()
	_build_hud()
	_toast("%s 감독 부임! 연봉 %s, 계약금 %s 입금." % [
		career.CLUBS[career.US].name, career.won(career.salary_year), career.won(career.money)])
	if "--demo-match" in args:
		career.day = 6
		player.position = Vector3(30 - 12.5, 1, -28)
		_refresh_hud()
		_interact("stadium")
	for a in args:
		if a.begins_with("--spawn="):  # 캡처용 시작 위치 x,z
			var xz := a.substr(8).split(",")
			player.position = Vector3(float(xz[0]), 1, float(xz[1]))
		elif a.begins_with("--look="):  # 캡처용: 이 지점을 바라보게
			var xz := a.substr(7).split(",")
			var d := Vector3(float(xz[0]), 0, float(xz[1])) - player.position
			cam_pivot.rotation.y = atan2(-d.x, -d.z)
			cam_pivot.rotation.x = deg_to_rad(-18)
			player.rotation.y = cam_pivot.rotation.y
	if "--capture" in args:
		_capture()


func _process(_delta: float) -> void:
	cam_pivot.position = player.position + Vector3(0, 1.1, 0)
	player.cam_yaw = cam_pivot.rotation.y


func _input(event: InputEvent) -> void:
	if dialog.visible:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_pivot.rotation.y -= event.relative.x * MOUSE_SENS
		cam_pivot.rotation.x = clampf(cam_pivot.rotation.x - event.relative.y * MOUSE_SENS, deg_to_rad(-60), deg_to_rad(25))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_arm.spring_length = maxf(cam_arm.spring_length - 0.5, 2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_arm.spring_length = minf(cam_arm.spring_length + 0.5, 10.0)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if dialog.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var n: int = event.keycode - KEY_1
			if n >= 0 and n < dialog_actions.size():
				dialog_actions[n].call()
			elif event.keycode == KEY_ESCAPE:
				_close_dialog()
		return
	if event.is_action_pressed("interact") and not current_place.is_empty():
		_interact(current_place.id)


# ---------- 게임 루프 ----------

func _interact(id: String) -> void:
	match id:
		"home":
			var msgs: Array = career.sleep()
			msgs.push_front("푹 잤다. %d일차 (%s) 아침." % [career.day, career.weekday_name()])
			_toast("\n".join(msgs))
		"training":
			if career.is_matchday():
				_toast("오늘은 경기 날이다. 경기장으로 가자!")
			elif career.train():
				_toast("훈련 지휘 완료. 이번 주 컨디션 +%d" % career.form)
			else:
				_toast("오늘 훈련은 이미 끝났다. 집에 가서 쉬자.")
		"stadium":
			_stadium()
		"press":
			_press()
	_refresh_hud()


func _stadium() -> void:
	if career.season_over():
		_show_dialog("시즌 종료", "최종 %d위\n\n%s" % [career.our_position(), career.standings_text()], [["닫기", _close_dialog]])
		return
	var fx: Dictionary = career.next_fixture()
	var opp: Dictionary = career.CLUBS[fx.opp]
	var where := "홈" if fx.home else "원정"
	if not career.is_matchday():
		var when := "오늘 경기는 끝났다." if career.played_today else "%d일 뒤 토요일" % career.days_to_match()
		_show_dialog("다음 경기: vs %s (%s)" % [opp.name, where], "%s\n\n%s" % [when, career.standings_text()], [["닫기", _close_dialog]])
		return
	var body := "%d라운드 · %s\n우리 전력 %d (훈련 +%d)  vs  상대 %d\n\n전술을 고르세요." % [
		career.round_idx + 1, where, career.our_strength(fx.home), career.form, opp.strength]
	var options := []
	for key in career.TACTICS:
		options.append([career.TACTICS[key].name, _play.bind(key)])
	_show_dialog("경기 날! vs %s" % opp.name, body, options)


func _play(tactic: String) -> void:
	var r: Dictionary = career.play_match(tactic)
	var bonus := "\n승리 수당 %s 입금!" % career.won(career.win_bonus) if r.outcome == "win" else ""
	var body := "%s\n이사회 신뢰 %+d%s\n\n다른 경기\n%s\n\n기자들이 기자회견장에서 기다리고 있다." % [
		r.summary, r.board_delta, bonus, "\n".join(r.others)]
	_show_dialog("경기 결과", body, [["확인", _close_dialog]])
	_refresh_hud()


func _press() -> void:
	if not career.press_pending:
		_toast("오늘은 예정된 기자회견이 없다.")
		return
	var options := []
	for i in career.PRESS_ANSWERS.size():
		options.append([career.PRESS_ANSWERS[i].text, _answer.bind(i)])
	_show_dialog("기자회견", "기자: \"%s\"" % career.press_question(), options)


func _answer(i: int) -> void:
	_close_dialog()
	_toast("기자회견 끝. " + career.press(i))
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
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(style.sky)
	sky_mat.sky_horizon_color = Color(style.horizon)
	sky_mat.ground_horizon_color = Color(style.horizon)
	sky_mat.ground_bottom_color = Color("7da862")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.fog_light_color = Color(style.horizon)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.0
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
	sun.light_color = Color(style.sun)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	sun.shadow_bias = 0.15  # 3인칭 낮은 시점에서 먼 땅에 그림자 얼룩(acne) 방지
	sun.shadow_normal_bias = 2.5
	add_child(sun)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	_mesh(plane, Color("9ccc7a"), Vector3.ZERO, false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)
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
	for i in 40:
		var pos := Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
		if maxf(absf(pos.x), absf(pos.z)) < 52 or not _is_free(pos, 6):
			continue
		var size := Vector3(rng.randf_range(5, 9), rng.randf_range(4, 14), rng.randf_range(5, 9))
		var b := BoxMesh.new()
		b.size = size
		_mesh(b, Color.from_hsv(rng.randf(), 0.18, 0.92), pos + Vector3(0, size.y / 2, 0))
		_static_box(pos + Vector3(0, size.y / 2, 0), size)


func _is_free(pos: Vector3, margin: float) -> bool:
	if absf(pos.x) < ROAD_HALF + margin or absf(pos.z) < ROAD_HALF + margin:
		return false
	for p in PLACES:
		var size: Vector3 = p.size
		var d: Vector3 = (pos - p.pos).abs()
		if d.x < size.x / 2 + margin + 6 and d.z < size.z / 2 + margin + 3:
			return false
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


## 머리 큰 SD 캐릭터 (임시). 발바닥이 pos.
func _make_chibi(parent: Node3D, pos: Vector3, shirt: Color, hair: Color, yaw := 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var legs := CylinderMesh.new()
	legs.top_radius = 0.22
	legs.bottom_radius = 0.2
	legs.height = 0.4
	_mesh(legs, Color("2a2a35"), Vector3(0, 0.2, 0), true, root)
	var body := CapsuleMesh.new()
	body.radius = 0.3
	body.height = 0.75
	_mesh(body, shirt, Vector3(0, 0.68, 0), true, root)
	var head := SphereMesh.new()
	head.radius = 0.48
	head.height = 0.96
	_mesh(head, Color("f5d0b0"), Vector3(0, 1.45, 0), true, root)
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.5
	hair_mesh.height = 0.62
	_mesh(hair_mesh, hair, Vector3(0, 1.68, 0.06), true, root)
	var back_hair := SphereMesh.new()  # 뒤통수
	back_hair.radius = 0.46
	back_hair.height = 0.8
	_mesh(back_hair, hair, Vector3(0, 1.5, 0.1), true, root)
	for x in [-0.16, 0.16]:
		var eye := SphereMesh.new()
		eye.radius = 0.06
		eye.height = 0.12
		_mesh(eye, Color("1c1c24"), Vector3(x, 1.45, -0.44), false, root)
	return root


func _build_npcs() -> void:
	# 훈련장 앞 선수들, 기자회견장 앞 기자들
	var hairs := [Color("2b2018"), Color("5a3a22"), Color("d9b25a"), Color("1a1a1a")]
	for i in 6:
		_make_chibi(self, Vector3(14 + (i % 3) * 2.2, 0, 29 + (i / 3) * 2.4), KIT, hairs[i % 4], PI * 0.6)
	var press_shirts := [Color("9a9aa5"), Color("c08a5a"), Color("6d7f99")]
	for i in 3:
		_make_chibi(self, Vector3(-19.5 + i * 1.6, 0, -29.5), press_shirts[i], hairs[(i + 1) % 4], -PI * 0.4)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(-23, 1, 25)
	_make_chibi(player, Vector3(0, -0.9, 0), Color("2b3a67"), Color("1e1a17"))
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.45
	sh.height = 1.8
	cs.shape = sh
	player.add_child(cs)
	add_child(player)

	# 3인칭: 피벗(플레이어 머리 높이) → 스프링암(벽에 닿으면 당겨짐) → 카메라(살짝 오른쪽 어깨 너머)
	cam_pivot = Node3D.new()
	cam_pivot.rotation_degrees = Vector3(-18, 0, 0)
	add_child(cam_pivot)
	cam_arm = SpringArm3D.new()
	cam_arm.spring_length = 6.0
	cam_arm.margin = 0.3
	cam_arm.add_excluded_object(player.get_rid())
	cam_pivot.add_child(cam_arm)
	camera = Camera3D.new()
	camera.fov = 65
	camera.h_offset = 0.6
	cam_arm.add_child(camera)
	cam_pivot.position = player.position + Vector3(0, 1.1, 0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if style.ink_edges:
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2, 2)
		quad.mesh = qm
		quad.extra_cull_margin = 16384
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = INK_EDGES
		quad.material_override = m
		camera.add_child(quad)


# ---------- HUD / 대화창 ----------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	layer.add_child(root)

	hud = _panel_label(root)
	hud.position = Vector2(24, 20)
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	prompt = _panel_label(_column(root, BoxContainer.ALIGNMENT_END, -48))
	prompt.visible = false
	toast = _panel_label(_column(root, BoxContainer.ALIGNMENT_BEGIN, 130))
	toast.modulate.a = 0.0

	dialog = CenterContainer.new()
	dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialog.visible = false
	root.add_child(dialog)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.18, 0.94), 18, 28))
	dialog.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	dialog_title = Label.new()
	dialog_title.add_theme_font_size_override("font_size", 30)
	dialog_title.add_theme_color_override("font_color", Color("ffd43b"))
	vb.add_child(dialog_title)
	dialog_body = Label.new()
	dialog_body.add_theme_color_override("font_color", Color("f4f1ea"))
	dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(dialog_body)
	dialog_buttons = VBoxContainer.new()
	dialog_buttons.add_theme_constant_override("separation", 8)
	vb.add_child(dialog_buttons)
	_refresh_hud()


func _make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 22
	theme.set_stylebox("normal", "Button", _box(Color("2c3550"), 10, 14))
	theme.set_stylebox("hover", "Button", _box(Color("3f4c75"), 10, 14))
	theme.set_stylebox("pressed", "Button", _box(Color("ffd43b"), 10, 14))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color("f4f1ea"))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color("1c1c24"))
	return theme


func _show_dialog(title: String, body: String, options: Array) -> void:
	dialog_title.text = title
	dialog_body.text = body
	for c in dialog_buttons.get_children():
		c.queue_free()
	dialog_actions = []
	for i in options.size():
		var b := Button.new()
		b.text = "%d.  %s" % [i + 1, options[i][0]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(options[i][1])
		dialog_buttons.add_child(b)
		dialog_actions.append(options[i][1])
	dialog.visible = true
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_dialog() -> void:
	dialog.visible = false
	player.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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


func _box(color: Color, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	return sb


func _panel_label(parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_stylebox_override("normal", _box(Color(0.1, 0.12, 0.18, 0.82), 12, 18))
	l.add_theme_color_override("font_color", Color("f4f1ea"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


func _refresh_hud() -> void:
	var next := "시즌 종료 · 최종 %d위" % career.our_position()
	if not career.season_over():
		var fx: Dictionary = career.next_fixture()
		var d: int = career.days_to_match()
		var when := "오늘!" if career.is_matchday() else ("%d일 뒤" % d if d > 0 else "다음 주")
		var rank := "리그 %d위" % career.our_position() if career.round_idx > 0 else "개막 전"
		next = "다음 경기 %s vs %s (%s)  ·  %s" % [
			when, career.CLUBS[fx.opp].name, "홈" if fx.home else "원정", rank]
	hud.text = "%d일차 (%s)   ·   잔고 %s   ·   이사회 %d   ·   언론 %d\n%s" % [
		career.day, career.weekday_name(), career.won(career.money), career.board, career.media, next]


func _toast(text: String) -> void:
	toast.text = text
	toast.modulate.a = 1.0
	if toast_tween:
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(2.5)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.6)


# ---------- 유틸 ----------

func _toon(color: Color, outline := true) -> ShaderMaterial:
	var c := Color.from_hsv(color.h, clampf(color.s * style.sat, 0, 1), color.v)
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("shadow_level", style.shadow)
	m.set_shader_parameter("hatch", style.hatch)
	m.set_shader_parameter("rim", style.rim)
	if outline:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("thickness", style.outline)
		o.set_shader_parameter("outline_color", c.darkened(0.6) if style.tint_outline else Color("120d14"))
		m.next_pass = o
	return m


func _mesh(mesh: Mesh, color: Color, pos: Vector3, outline := true, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _toon(color, outline)
	mi.position = pos
	parent.add_child(mi)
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


func _capture() -> void:
	var out := "user://capture.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	for i in 60:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
