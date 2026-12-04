extends RefCounted
## 실내. 두 방식 (SPEC 4.5):
##  - shop_shell: 작은 가게 1층을 속이 빈 방으로 → 문으로 그냥 걸어 들어간다 (심리스)
##  - pocket: 그 밖의 건물 → 도시 밖(INTERIOR_POS)에 방을 지어 페이드로 옮긴다
## 가구는 템플릿 데이터 [크기, 색, 위치(문 기준: x 옆, z 안쪽 깊이)]. shortcut: 임시 도형, Tripo 가구 GLB 로 교체

const WALL := 0.25
const TEMPLATES := {
	"home":
	{
		"size": Vector3(10, 3.4, 8),
		"floor": "c9a27a",
		"wall": "f3ead8",
		"items":
		[
			[Vector3(2.2, 0.5, 1.6), "f5f5f0", Vector3(3.4, 0.25, 6.6)],  # 침대
			[Vector3(2.2, 0.25, 0.4), "8a5a3c", Vector3(3.4, 0.7, 7.6)],  # 머리판
			[Vector3(2.4, 0.8, 0.9), "4a6a92", Vector3(-3.0, 0.4, 5.0)],  # 소파
			[Vector3(1.6, 0.9, 0.12), "1c1c24", Vector3(-3.0, 1.3, 7.7)],  # TV
			[Vector3(1.4, 0.75, 0.9), "b07a4a", Vector3(-3.0, 0.38, 3.4)],  # 탁자
			[Vector3(3.0, 0.95, 0.7), "d8d4cc", Vector3(-3.4, 0.48, 1.0)],  # 부엌 조리대
			[Vector3(3.0, 0.02, 2.2), "e8a0a0", Vector3(-3.0, 0.02, 4.4)],  # 러그
			[Vector3(0.5, 1.2, 0.5), "6cbf5e", Vector3(4.4, 0.6, 1.0)],  # 화분
		],
	},
	"office":
	{
		"size": Vector3(12, 3.4, 10),
		"floor": "b9b4aa",
		"wall": "e9eef2",
		"items":
		[
			[Vector3(3.0, 1.0, 0.7), "8a5a3c", Vector3(0, 0.5, 2.5)],  # 안내 데스크
			[Vector3(1.6, 0.75, 0.8), "d8d4cc", Vector3(-3.5, 0.38, 6.0)],
			[Vector3(1.6, 0.75, 0.8), "d8d4cc", Vector3(-0.5, 0.38, 6.0)],
			[Vector3(1.6, 0.75, 0.8), "d8d4cc", Vector3(2.5, 0.38, 6.0)],
			[Vector3(0.5, 2.0, 3.0), "9aa3ad", Vector3(5.6, 1.0, 6.5)],  # 서류장
			[Vector3(0.5, 1.2, 0.5), "6cbf5e", Vector3(-5.5, 0.6, 1.0)],
		],
	},
	"hall":
	{
		"size": Vector3(20, 6.0, 16),
		"floor": "a7a9ad",
		"wall": "c2b8a3",
		"items":
		[
			[Vector3(1.5, 1.5, 1.5), "b07a4a", Vector3(-6, 0.75, 8)],  # 상자
			[Vector3(1.5, 1.5, 1.5), "b07a4a", Vector3(-6, 2.25, 8)],
			[Vector3(1.5, 1.5, 1.5), "c08a5a", Vector3(-4.2, 0.75, 8)],
			[Vector3(6.0, 2.5, 1.2), "8f9aa3", Vector3(5, 1.25, 12)],  # 선반
			[Vector3(2.0, 1.6, 3.8), "f2c14e", Vector3(4, 0.8, 5)],  # 지게차
		],
	},
}


static func _template(zone: String) -> String:
	if zone in ["house", "villa", "apartment", "oldtown"]:
		return "home"
	return "hall" if zone == "industrial" else "office"


static func _box(
	city: Node3D,
	parent: Node3D,
	body: StaticBody3D,
	size: Vector3,
	color: Color,
	pos: Vector3,
	solid := true
) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = city.mat(color, size.y > 0.1)
	parent.add_child(mi)
	if solid and body:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = pos
		body.add_child(cs)


static func _room(
	city: Node3D,
	root: Node3D,
	w: float,
	h: float,
	d: float,
	wall: Color,
	floor_c: Color,
	door_w: float
) -> StaticBody3D:
	## 문 기준 좌표: x 옆, y 위, z 는 바깥(+) / 안쪽(−). 앞벽(z=0)에 문 구멍
	var body := StaticBody3D.new()
	root.add_child(body)
	_box(city, root, body, Vector3(w, 0.06, d), floor_c, Vector3(0, 0.03, -d / 2))  # 바닥 충돌 (도시 밖 실내용)
	_box(city, root, body, Vector3(w, 0.12, d), wall.darkened(0.1), Vector3(0, h + 0.06, -d / 2))  # 천장
	_box(city, root, body, Vector3(w, h, WALL), wall, Vector3(0, h / 2, -d + WALL / 2))
	for s in [-1.0, 1.0]:
		_box(
			city,
			root,
			body,
			Vector3(WALL, h, d),
			wall,
			Vector3(s * (w / 2 - WALL / 2), h / 2, -d / 2)
		)
		var pw := w / 2 - door_w / 2
		_box(
			city,
			root,
			body,
			Vector3(pw, h, WALL),
			wall,
			Vector3(s * (door_w / 2 + pw / 2), h / 2, -WALL / 2)
		)
	_box(
		city,
		root,
		body,
		Vector3(door_w, h - 2.3, WALL),
		wall,
		Vector3(0, 2.3 + (h - 2.3) / 2, -WALL / 2)
	)
	var light := OmniLight3D.new()
	light.position = Vector3(0, h - 0.4, -d / 2)
	light.omni_range = maxf(w, d) * 0.9
	light.light_energy = 0.45
	light.light_color = Color("fff3dc")
	root.add_child(light)
	return body


static func shop_shell(city: Node3D, lot: Dictionary, face: Transform3D, w: float) -> Node3D:
	## 가게 1층 실내 (심리스). 위층은 원경 레이어가 그대로 그린다
	var root := Node3D.new()
	root.transform = face
	city.add_child(root)
	var r: Rect2 = lot.r
	var d := r.size.y if absf(lot.front.y) > 0.5 else r.size.x
	var h: float = lot.fh
	var wall: Color = lot.wall
	var body := _room(city, root, w, h, d, wall, Color("d9c4a0"), 1.8)
	# 쇼윈도 (바깥면), 계산대, 양옆 진열대, 점원
	for s in [-1.0, 1.0]:
		_box(
			city,
			root,
			null,
			Vector3(w / 2 - 1.6, 1.6, 0.06),
			Color("8fc4e8"),
			Vector3(s * (w / 4 + 0.45), 1.4, 0.03),
			false
		)
		_box(
			city,
			root,
			body,
			Vector3(0.6, 1.8, d * 0.55),
			Color("b07a4a"),
			Vector3(s * (w / 2 - 0.6), 0.9, -d * 0.45)
		)
	_box(
		city,
		root,
		body,
		Vector3(minf(w * 0.4, 3.0), 1.0, 0.6),
		Color("8a5a3c"),
		Vector3(w * 0.12, 0.5, -d + 1.8)
	)
	city.main._make_chibi(
		root,
		Vector3(w * 0.12, 0, -d + 0.9),
		Color(city.SHIRTS[lot.seed % city.SHIRTS.size()]),
		Color("2b2018"),
		0.0
	)
	return root


static func pocket(city: Node3D, lot: Dictionary, origin: Vector3) -> Node3D:
	## 페이드로 들어가는 실내. meta: spawn(들어온 위치), exit(나가는 문)
	var tpl: Dictionary = TEMPLATES[_template(lot.zone)]
	var root := Node3D.new()
	root.position = origin
	city.add_child(root)
	var s: Vector3 = tpl.size
	var body := _room(city, root, s.x, s.y, s.z, Color(tpl.wall), Color(tpl.floor), 1.6)
	for it in tpl.items:
		var p: Vector3 = it[2]
		_box(city, root, body, it[0], Color(it[1]), Vector3(p.x, p.y, -p.z), it[0].y > 0.1)
	# 문 밖으로 못 나가게 막고(나가기는 E), 문 앞 매트
	_box(
		city,
		root,
		body,
		Vector3(1.6, 2.3, WALL),
		Color(tpl.wall).darkened(0.25),
		Vector3(0, 1.15, WALL / 2)
	)
	_box(city, root, null, Vector3(1.6, 0.04, 1.0), Color("ffd43b"), Vector3(0, 0.08, -0.8), false)
	root.set_meta("spawn", origin + Vector3(0, 1, -1.6))
	root.set_meta("exit", origin + Vector3(0, 0, -0.8))
	return root
