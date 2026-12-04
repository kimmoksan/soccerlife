extends Node3D
## 도시: 정의(city_defs) → 배치(city_gen) → 그리기·스트리밍·이동·실내.
## - 항상 로드: 땅·물·길·인도·건물 몸통·지붕·랜드마크 (256m 타일 MultiMesh, 인스턴스 색 1 머티리얼)
## - 근처만 로드(청크 128m, LOAD_R 안): 창문·간판·글씨·가로수·가로등·벤치·주차 차·충돌·오클루더
## - 근처 가게(SHELL_R 안)는 1층을 속이 빈 실내로 바꿔서 심리스로 들어간다. 나머지 건물 문은 페이드 실내.
## 사용: CityScript.new().build(main)  (main.gd 는 그대로)
## 키: F 차 타기/내리기, T 빠른 이동(택시·대중교통·기사 차), E 들어가기

signal incident(kind: String, fine: int, info: Dictionary)  # 교통 위반·사고 → 커리어/평판 훅
signal traveled(mode: String, minutes: int, cost: int)  # 빠른 이동 → 시간·돈 훅
signal entered(kind: String, info: Dictionary)  # 가게·집 실내 → 소비 시스템 훅

const CityDefs := preload("res://scripts/city_defs.gd")
const CityGen := preload("res://scripts/city_gen.gd")
const Traffic := preload("res://scripts/traffic.gd")
const Car := preload("res://scripts/car.gd")
const Interiors := preload("res://scripts/interiors.gd")
const DEFAULT_CITY := "리스본"  # shortcut: 기준 도시 확정 전 임시. 무직일 때 보여줄 도시
const TILE := 256.0
const LOAD_R := 300.0
const UNLOAD_R := 400.0
const SHELL_R := 55.0
const SIDEWALK := 3.0
const AVENUE_SIDE := CityGen.AVENUE_RH + 1.5  # 큰길 중심 → 인도
const INTERIOR_POS := Vector3(6000, 0, 6000)  # 페이드 실내를 짓는 곳 (도시 밖)
const SHOPS := [
	"카페",
	"편의점",
	"치킨",
	"분식",
	"약국",
	"꽃집",
	"빵집",
	"PC방",
	"노래방",
	"안경",
	"서점",
	"미용실",
	"국밥",
	"세탁소",
	"문구",
	"피자",
	"마트",
	"헬스"
]
const BRIGHT := ["e8505b", "f2a541", "3fa7d6", "59c3a5", "9b6cd1", "f6d55c", "ef7fb4"]
const SHIRTS := ["e86a5c", "4aa3df", "f2c14e", "7bc47f", "b58bd6", "f5f5f0", "38404f", "e99a5a"]
const HAIRS := ["2b2018", "5a3a22", "d9b25a", "1a1a1a", "8a5a3c"]
## 시간대별 비율(0~23시): 출퇴근에 높고 새벽에 낮다
const TRAFFIC_CURVE := [
	0.1,
	0.06,
	0.05,
	0.05,
	0.08,
	0.2,
	0.5,
	0.9,
	1.0,
	0.7,
	0.55,
	0.6,
	0.7,
	0.65,
	0.6,
	0.65,
	0.8,
	1.0,
	0.95,
	0.7,
	0.5,
	0.4,
	0.3,
	0.18
]
const WALK_CURVE := [
	0.05,
	0.03,
	0.02,
	0.02,
	0.05,
	0.12,
	0.3,
	0.6,
	0.8,
	0.7,
	0.75,
	0.85,
	1.0,
	0.95,
	0.85,
	0.85,
	0.9,
	1.0,
	1.0,
	0.9,
	0.75,
	0.55,
	0.35,
	0.15
]
const MAX_WALKERS := 36
const FARE_BASE := 4800
const FARE_KM := 1500

var main: Node3D
var gen: CityGen
var def: Dictionary
var city_name := ""
var hour := 8.5  # shortcut: career 에 시간이 없어서 고정(--hour=). 시간 흐름은 인생 시뮬 붙일 때
var matchday := false
var chauffeur := false  # 기사 차: 명성·부 조건은 커리어에서 켠다
var lots: Array[Rect2] = []  # 모든 부지 (기존 테스트 호환)
var walkers: Array = []
var incidents: Array = []
var traffic: Traffic
var car: Car
var driving := false
var chunks := {}  # Vector2i → Node3D
var load_queue: Array = []
var shells := {}  # lot id → Node3D
var interior: Node3D
var interior_back := Vector3.ZERO
var target := {}  # E 로 들어갈 곳
var stats := {}  # 성능 수치 (생성 ms 등)
var rng := RandomNumberGenerator.new()
var _mats := {}
var _meshes := {}
var _unit := BoxMesh.new()
var _prism := PrismMesh.new()
var _far_ground: Dictionary  # lot id → [MultiMesh, index, Transform3D] (가게 1층: 실내 열면 숨김)
var _fade: ColorRect
var _tick := 0.0
var _speeding := 0.0
var _last_fine := {}
var _in_node := -1
var _player_pos := Vector3(-23, 0, 25)


func build(m: Node3D, city := "") -> Node3D:
	var t0 := Time.get_ticks_usec()
	main = m
	name = "City"
	m.add_child(self)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):
			hour = float(a.substr(7))
		elif a.begins_with("--city="):
			city = a.substr(7)
		elif a.begins_with("--spawn="):
			var xz := a.substr(8).split(",")
			_player_pos = Vector3(float(xz[0]), 0, float(xz[1]))
	city_name = city if city != "" else _club_city()
	def = CityDefs.get_def(city_name, _club_country())
	var reserve: Array[Rect2] = []
	for p in m.PLACES:  # 장소 건물 + 입구~큰길 앞마당은 비운다
		var s: Vector3 = p.size
		var c: Vector3 = p.pos
		reserve.append(Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z).grow(3))
		reserve.append(Rect2(minf(0, c.x), c.z - s.z / 2 - 3.5, absf(c.x), s.z + 7))
	var tg := Time.get_ticks_usec()
	gen = CityGen.new().generate(def, reserve)
	stats.gen_ms = (Time.get_ticks_usec() - tg) / 1000.0
	for l in gen.lots:
		lots.append(l.r)
	rng.seed = def.seed
	_unit.size = Vector3.ONE
	_prism.size = Vector3.ONE
	var tf := Time.get_ticks_usec()
	_build_far()
	stats.far_ms = (Time.get_ticks_usec() - tf) / 1000.0
	traffic = Traffic.new()
	traffic.setup(self)
	add_child(traffic)
	_spawn_car()
	var tc := Time.get_ticks_usec()
	_stream(_player_pos, true)
	stats.chunks_ms = (Time.get_ticks_usec() - tc) / 1000.0
	stats.chunks = chunks.size()
	_walkers_init()
	_build_fade()
	for n in m.get_children():  # 그림자는 가까이만 (3인칭 도시, OPENSOURCE.md 15장) → 해상도↑
		if n is DirectionalLight3D:
			n.directional_shadow_max_distance = 80.0
	stats.build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	call_deferred("_start_modes")
	return self


func _club_city() -> String:
	if main.get("career") and main.career.employed():
		return main.career.world.clubs[main.career.club].city
	return DEFAULT_CITY


func _club_country() -> String:
	if main.get("career") and main.career.employed():
		var cl: Dictionary = main.career.world.clubs[main.career.club]
		return (
			main.career.world.countries[cl.country].name if cl.country is int else str(cl.country)
		)
	return ""


func player_pos() -> Vector3:
	if main.get("player") and is_instance_valid(main.player):
		return main.player.position
	return _player_pos


func _process(delta: float) -> void:
	var p := player_pos()
	if driving:
		main.player.position = car.position + Vector3(0, 1.0, 0)
		var yaw := car.rotation.y
		main.cam_pivot.rotation.y = lerp_angle(main.cam_pivot.rotation.y, yaw, 2.5 * delta)
	_tick += delta
	if _tick > 0.25:
		_tick = 0.0
		_stream(p, false)
		_update_shells(p)
		_update_target(p)
		_check_moved()
	if not load_queue.is_empty():  # 한 프레임에 한 청크씩 (끊김 방지)
		var key: Vector2i = load_queue.pop_front()
		if not chunks.has(key):
			_build_chunk(key)
	_walkers_step(delta, p)
	if driving:
		_rules(delta)


func _unhandled_input(event: InputEvent) -> void:
	if main.dialog.visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F:
			if driving:
				_exit_car()
			elif interior == null and player_pos().distance_to(car.position) < 4.0:
				_enter_car()
		KEY_T:
			if interior == null:
				_travel_menu()
		KEY_E:
			if not target.is_empty() and main.current_place.is_empty():
				_use_target()


# ---------- 항상 로드: 원경 레이어 ----------


class Batch:
	## MultiMesh 버퍼를 한 번에 채운다 (set_instance_* 반복보다 빠름)
	var buf := PackedFloat32Array()
	var n := 0

	func add(xf: Transform3D, c: Color) -> int:
		var b := xf.basis
		var o := xf.origin
		buf.append_array(
			[
				b.x.x,
				b.y.x,
				b.z.x,
				o.x,
				b.x.y,
				b.y.y,
				b.z.y,
				o.y,
				b.x.z,
				b.y.z,
				b.z.z,
				o.z,
				c.r,
				c.g,
				c.b,
				c.a
			]
		)
		n += 1
		return n - 1

	func box(center: Vector3, size: Vector3, c: Color, yaw := 0.0) -> int:
		return add(Transform3D(Basis(Vector3.UP, yaw).scaled(size), center), c)


func _c(color: Color) -> Color:
	## 스타일 채도 (main._toon 과 같은 식) — 인스턴스 색은 CPU 에서 미리
	# 인스턴스 색(COLOR)은 셰이더가 sRGB 변환을 안 하므로 선형으로 넘긴다
	return Color.from_hsv(color.h, clampf(color.s * main.style.sat, 0, 1), color.v).srgb_to_linear()


func _inst_mat(outline: bool, box := true) -> Material:
	var key := "inst%s%s" % [outline, box]
	if not _mats.has(key):
		var m: ShaderMaterial = main._toon(Color.WHITE, outline)
		m.set_shader_parameter("use_color", true)
		if outline:
			m.next_pass.set_shader_parameter("box", box)
			m.next_pass.set_shader_parameter("use_color", main.style.tint_outline)
		_mats[key] = m
	return _mats[key]


func mat(color: Color, outline := true) -> Material:
	var key := "%s%s" % [color.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = main._toon(color, outline)
	return _mats[key]


func _mmi(
	parent: Node, mesh: Mesh, b: Batch, material: Material, vis_end := 0.0, shadow := true
) -> MultiMeshInstance3D:
	if b.n == 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = b.n
	mm.buffer = b.buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	mi.visibility_range_end = vis_end
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


func _build_far() -> void:
	var ground := PlaneMesh.new()
	ground.size = Vector2(def.size + 1200, def.size + 1200)
	var gm := MeshInstance3D.new()
	gm.mesh = ground
	gm.material_override = mat(Color("9ccc7a"), false)
	add_child(gm)
	# Jolt 의 WorldBoundaryShape3D 는 크기 한계(기본 2km)가 있어서 도시 끝에서 떨어진다 → 큰 박스 땅
	var body := StaticBody3D.new()
	add_child(body)
	_shape(body, Vector3(0, -1, 0), Vector3(def.size + 1200, 2, def.size + 1200))
	var walls := StaticBody3D.new()  # 물가 난간 (물에 못 들어감)
	add_child(walls)
	for w in gen.water:
		var pm := PlaneMesh.new()
		pm.size = w.size
		var wm := MeshInstance3D.new()
		wm.mesh = pm
		wm.material_override = mat(Color("4f9fd6"), false)
		wm.position = Vector3(w.get_center().x, 0.06, w.get_center().y)
		add_child(wm)
		_shape(
			walls,
			Vector3(w.get_center().x, 0.6, w.get_center().y),
			Vector3(w.size.x, 1.2, w.size.y)
		)
	# 타일별 배치
	var flat := {}
	var bld := {}
	var roof := {}
	var tiles := {}
	var road_c := _c(Color("7a808c"))
	var walk_c := _c(Color("d8d4cc"))
	for r in gen.roads:
		var rr: Rect2 = gen.road_rect(r)
		var key := _tile(rr.get_center())
		var f: Batch = _get_batch(flat, key)
		var mid: Variant = (r.a + r.b) / 2.0
		var length: float = r.b - r.a
		f.box(_pt(r, mid, 0, 0.02), _sz(r, length + r.rh * 2, r.rh * 2, 0.04), road_c)
		# 세로 길 인도는 교차로 모퉁이까지 덮고, 가로 길 인도는 그 바깥에서 시작
		var t0: float = r.a + (gen.node_rh[r.n0].x if r.v else gen.node_rh[r.n0].y + r.sw)
		var t1: float = r.b - (gen.node_rh[r.n1].x if r.v else gen.node_rh[r.n1].y + r.sw)
		if t1 > t0:
			for side in [-1.0, 1.0]:
				f.box(
					_pt(r, (t0 + t1) / 2, side * (r.rh + r.sw / 2), 0.03),
					_sz(r, t1 - t0, r.sw, 0.06),
					walk_c
				)
	for b in gen.blocks:
		var col: Variant = {"lots": "cfc8bb", "park": "8cc46e", "plaza": "e4d6b8", "yard": "cfc8bb"}[
			b.kind
		]
		if b.kind == "lots" and b.zone in ["house", "villa", "apartment"]:
			col = "a9d48a"
		var br: Rect2 = b.r
		_get_batch(flat, _tile(br.get_center())).box(
			Vector3(br.get_center().x, 0.015, br.get_center().y),
			Vector3(br.size.x, 0.03, br.size.y),
			_c(Color(col))
		)
	for k in gen.lots.size():
		var l: Dictionary = gen.lots[k]
		var lr: Rect2 = l.r
		var c := lr.get_center()
		var key := _tile(c)
		var bb: Batch = _get_batch(bld, key)
		var wall := _c(l.wall)
		var h: float = l.h
		if l.enter == "seamless":
			var gh: float = l.fh
			var xf := Transform3D(
				Basis.from_scale(Vector3(lr.size.x, gh, lr.size.y)), Vector3(c.x, gh / 2, c.y)
			)
			var idx := bb.add(xf, wall)
			_far_ground[k] = [key, idx, xf]
			bb.box(
				Vector3(c.x, gh + (h - gh) / 2, c.y), Vector3(lr.size.x, h - gh, lr.size.y), wall
			)
		else:
			bb.box(Vector3(c.x, h / 2, c.y), Vector3(lr.size.x, h, lr.size.y), wall)
		if l.roof_type == "gable":
			var along_x: bool = absf(l.front.y) > 0.5  # 용마루는 길과 나란히
			var size := (
				Vector3(lr.size.y + 0.6, 2.0, lr.size.x + 0.6)
				if along_x
				else Vector3(lr.size.x + 0.6, 2.0, lr.size.y + 0.6)
			)
			_get_batch(roof, key).box(
				Vector3(c.x, h + 1.0, c.y), size, _c(l.roof), PI / 2 if along_x else 0.0
			)
		else:
			bb.box(
				Vector3(c.x, h + 0.25, c.y),
				Vector3(lr.size.x + 0.3, 0.5, lr.size.y + 0.3),
				wall.darkened(0.3)
			)
	for m in gen.landmarks:
		_landmark(
			m,
			_get_batch(bld, _tile(m.r.get_center())),
			_get_batch(flat, _tile(m.r.get_center())),
			_get_batch(roof, _tile(m.r.get_center()))
		)
	for key in flat.keys() + bld.keys() + roof.keys():
		tiles[key] = true
	var bld_mm := {}
	for key in tiles:
		var node := Node3D.new()
		node.name = "Far_%d_%d" % [key.x, key.y]
		add_child(node)
		_mmi(node, _unit, flat.get(key, Batch.new()), _inst_mat(false), 0.0, false)
		var bm := _mmi(node, _unit, bld.get(key, Batch.new()), _inst_mat(true))
		if bm:
			bld_mm[key] = bm.multimesh
		_mmi(node, _prism, roof.get(key, Batch.new()), _inst_mat(true))
	for k in _far_ground:
		_far_ground[k][0] = bld_mm[_far_ground[k][0]]
	stats.instances_far = 0
	for d in [flat, bld, roof]:
		for key in d:
			stats.instances_far += d[key].n


func _get_batch(d: Dictionary, key: Vector2i) -> Batch:
	if not d.has(key):
		d[key] = Batch.new()
	return d[key]


func _landmark(m: Dictionary, bld: Batch, flat: Batch, roof: Batch) -> void:
	var r: Rect2 = m.r
	var c := r.get_center()
	var col: Variant = _c(m.color)
	var h: float = m.h
	match m.kind:
		"stadium":  # 잔디 + 네 면 관중석
			flat.box(
				Vector3(c.x, 0.05, c.y),
				Vector3(r.size.x - 24, 0.1, r.size.y - 24),
				_c(Color("5cb85c"))
			)
			for s in [-1.0, 1.0]:
				bld.box(
					Vector3(c.x, h / 2, c.y + s * (r.size.y / 2 - 6)), Vector3(r.size.x, h, 12), col
				)
				bld.box(
					Vector3(c.x + s * (r.size.x / 2 - 6), h / 2, c.y),
					Vector3(12, h, r.size.y - 24),
					col.lightened(0.15)
				)
		"cathedral":  # 본당 + 종탑 둘 + 지붕
			bld.box(Vector3(c.x, h * 0.3, c.y), Vector3(r.size.x, h * 0.6, r.size.y), col)
			roof.box(
				Vector3(c.x, h * 0.6 + 3, c.y),
				Vector3(r.size.x + 1, 6, r.size.y + 1),
				_c(Color("8a5a4a"))
			)
			for s in [-1.0, 1.0]:
				bld.box(
					Vector3(c.x + s * r.size.x * 0.32, h / 2, r.position.y + 4),
					Vector3(7, h, 7),
					col.darkened(0.05)
				)
		"tower":
			bld.box(Vector3(c.x, h / 2, c.y), Vector3(r.size.x, h, r.size.y), col)
			bld.box(
				Vector3(c.x, h + 2, c.y),
				Vector3(r.size.x * 0.6, 4, r.size.y * 0.6),
				col.darkened(0.15)
			)
		_:  # 시장 등: 큰 홀 + 박공지붕
			bld.box(Vector3(c.x, h / 2, c.y), Vector3(r.size.x, h, r.size.y), col)
			roof.box(
				Vector3(c.x, h + 2, c.y),
				Vector3(r.size.x + 1, 4, r.size.y + 1),
				_c(Color("a8603a"))
			)


func _pt(r: Dictionary, t: float, o: float, y := 0.0) -> Vector3:
	## 길 기준 좌표(진행 t, 옆 o) → 월드
	return Vector3(r.c + o, y, t) if r.v else Vector3(t, y, r.c + o)


func _sz(r: Dictionary, along: float, across: float, h: float) -> Vector3:
	return Vector3(across, h, along) if r.v else Vector3(along, h, across)


# ---------- 근처만 로드: 청크 ----------


func _stream(p: Vector3, now: bool) -> void:
	var c := gen.chunk_of(Vector2(p.x, p.z))
	var n := ceili(LOAD_R / CityGen.CHUNK)
	var want := []
	for x in range(c.x - n, c.x + n + 1):
		for z in range(c.y - n, c.y + n + 1):
			var key := Vector2i(x, z)
			var d := gen.chunk_rect(key).get_center().distance_to(Vector2(p.x, p.z))
			if d < LOAD_R and not chunks.has(key):
				want.append([d, key])
	want.sort_custom(func(a, b): return a[0] < b[0])
	load_queue.clear()
	for w in want:
		if now:
			_build_chunk(w[1])
		else:
			load_queue.append(w[1])
	for key in chunks.keys():
		if gen.chunk_rect(key).get_center().distance_to(Vector2(p.x, p.z)) > UNLOAD_R:
			chunks[key].queue_free()
			chunks.erase(key)


func _build_chunk(key: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [key.x, key.y]
	add_child(node)
	chunks[key] = node
	var cr := gen.chunk_rect(key)
	var crng := RandomNumberGenerator.new()
	crng.seed = hash([def.seed, key])
	var flat := Batch.new()  # 차선·횡단보도
	var detail := Batch.new()  # 창문·문·간판판
	var obox := Batch.new()  # 외곽선 있는 작은 박스: 차양·돌출 간판·가로등 머리·벤치·주차 차
	var trunk := Batch.new()
	var crown := Batch.new()
	var pole := Batch.new()
	var body := StaticBody3D.new()
	node.add_child(body)
	var occ_v := PackedVector3Array()
	var occ_i := PackedInt32Array()
	for k in gen.chunk_roads.get(key, []):
		_road_details(gen.roads[k], cr, flat, obox, trunk, crown, pole, body, crng)
	for k in gen.chunk_lots.get(key, []):
		var l: Dictionary = gen.lots[k]
		_lot_details(l, node, detail, obox, crng)
		var lr: Rect2 = l.r
		var h: float = l.h
		var y0: float = l.fh if l.enter == "seamless" else 0.0
		_shape(
			body,
			Vector3(lr.get_center().x, (y0 + h) / 2, lr.get_center().y),
			Vector3(lr.size.x, h - y0, lr.size.y)
		)
		if h > 7:
			_occluder_box(occ_v, occ_i, lr, h)
	for k in gen.chunk_blocks.get(key, []):
		_block_details(gen.blocks[k], cr, flat, obox, trunk, crown, body, crng)
	for k in gen.chunk_marks.get(key, []):
		var m: Dictionary = gen.landmarks[k]
		var mr: Rect2 = m.r
		if m.kind == "stadium":
			for s in [-1.0, 1.0]:
				_shape(
					body,
					Vector3(
						mr.get_center().x, m.h / 2, mr.get_center().y + s * (mr.size.y / 2 - 6)
					),
					Vector3(mr.size.x, m.h, 12)
				)
				_shape(
					body,
					Vector3(
						mr.get_center().x + s * (mr.size.x / 2 - 6), m.h / 2, mr.get_center().y
					),
					Vector3(12, m.h, mr.size.y - 24)
				)
		else:
			_shape(
				body,
				Vector3(mr.get_center().x, m.h / 2, mr.get_center().y),
				Vector3(mr.size.x, m.h, mr.size.y)
			)
		_label(
			node,
			m.name,
			Transform3D(Basis(), Vector3(mr.get_center().x, m.h + 6, mr.get_center().y)),
			Color.WHITE,
			0.08,
			0.0,
			true
		)
	_mmi(node, _unit, flat, _inst_mat(false), 0.0, false)
	_mmi(node, _unit, detail, _inst_mat(false), 220.0, false)
	_mmi(node, _unit, obox, _inst_mat(true), 200.0)
	_mmi(node, _cyl(0.18, 0.26, 2.4), trunk, _inst_mat(true, false), 260.0)
	_mmi(node, _sphere(1.4, 2.6), crown, _inst_mat(true, false), 300.0)
	_mmi(node, _cyl(0.07, 0.09, 4.4), pole, _inst_mat(true, false), 160.0, false)
	if not occ_v.is_empty():
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(occ_v, occ_i)
		var oi := OccluderInstance3D.new()
		oi.occluder = occ
		node.add_child(oi)
	stats.chunk_ms_max = maxf(stats.get("chunk_ms_max", 0.0), (Time.get_ticks_usec() - t0) / 1000.0)


func _cyl(top: float, bottom: float, h: float) -> Mesh:
	var key := "c%s_%s_%s" % [top, bottom, h]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = 8
		_meshes[key] = m
	return _meshes[key]


func _sphere(r: float, h: float) -> Mesh:
	var key := "s%s_%s" % [r, h]
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 10
		m.rings = 6
		_meshes[key] = m
	return _meshes[key]


func _road_details(
	r: Dictionary,
	cr: Rect2,
	flat: Batch,
	obox: Batch,
	trunk: Batch,
	crown: Batch,
	pole: Batch,
	body: StaticBody3D,
	crng: RandomNumberGenerator
) -> void:
	var white := _c(Color("f4f1ea"))
	var yaw := 0.0 if r.v else PI / 2
	var in0: float = (gen.node_rh[r.n0].x if r.v else gen.node_rh[r.n0].y) + r.sw + 0.5
	var in1: float = (gen.node_rh[r.n1].x if r.v else gen.node_rh[r.n1].y) + r.sw + 0.5
	var a: float = r.a + in0
	var b: float = r.b - in1
	# 중앙선 점선 (차 다니는 길)
	if r.cars:
		var t := a + 1.5
		while t < b - 1.5:
			var p := _pt(r, t, 0, 0.045)
			if cr.has_point(Vector2(p.x, p.z)):
				flat.box(p, Vector3(0.22, 0.01, 2.2), white, yaw)
			t += 5.0
		# 교차로 앞 횡단보도
		for end in [[r.a, r.n0, 1.0], [r.b, r.n1, -1.0]]:
			var cross_rh: float = gen.node_rh[end[1]].x if r.v else gen.node_rh[end[1]].y
			if cross_rh <= 0:
				continue
			var tt: float = end[0] + end[2] * (cross_rh + 1.6)
			var o: float = -r.rh + 0.7
			while o < r.rh - 0.5:
				var p := _pt(r, tt, o, 0.045)
				if cr.has_point(Vector2(p.x, p.z)):
					flat.box(p, Vector3(0.6, 0.01, 2.6), white, yaw)
				o += 1.1
	# 인도 소품: 나무 · 가로등 · 나무 · 벤치 반복 (좁은 골목은 가로등만)
	var narrow: bool = r.sw < 2
	for side in [-1.0, 1.0]:
		var t := a + 2.0
		var k := 0
		while t < b - 1.0:
			var p := _pt(r, t, side * (r.rh + 0.9))
			if cr.has_point(Vector2(p.x, p.z)) and not _reserved(p, 1.5):
				var kind := k % 4
				if narrow:
					kind = 1 if k % 2 == 0 else -1
				if narrow and kind == 1:  # 좁은 골목: 벽에 붙은 등 (차양 위)
					obox.box(
						_pt(r, t, side * (r.rh + r.sw - 0.3), 3.9),
						Vector3(0.4, 0.3, 0.4),
						_c(Color("fff0b3"))
					)
					kind = -1
				match kind:
					1:
						var lp := _pt(r, t, side * (r.rh + 0.5))
						pole.add(Transform3D(Basis(), lp + Vector3(0, 2.2, 0)), _c(Color("4b5260")))
						obox.box(
							lp + Vector3(0, 4.45, 0), Vector3(0.5, 0.22, 0.5), _c(Color("fff0b3"))
						)
						_shape(body, lp + Vector3(0, 1.5, 0), Vector3(0.3, 3, 0.3))
					3:
						if r.kind == "avenue" and crng.randf() < 0.5:  # 주차된 차
							_parked_car(obox, body, _pt(r, t, side * (r.rh - 1.1)), yaw, crng)
						else:
							_tree(p, 0.9, trunk, crown, body, crng)
					-1:
						pass
					_:
						_tree(p, 0.9, trunk, crown, body, crng)
			k += 1
			t += 6.0 if not narrow else 9.0


func _parked_car(
	obox: Batch, body: StaticBody3D, p: Vector3, yaw: float, crng: RandomNumberGenerator
) -> void:
	var col: Variant = _c(Color(Traffic.CAR_COLORS[crng.randi() % Traffic.CAR_COLORS.size()]))
	obox.box(p + Vector3(0, 0.55, 0), Vector3(1.8, 0.7, 4.2), col, yaw)
	obox.box(p + Vector3(0, 1.15, 0), Vector3(1.6, 0.55, 2.2), col.lightened(0.2), yaw)
	_shape(body, p + Vector3(0, 0.7, 0), Vector3(1.8, 1.4, 4.2).rotated(Vector3.UP, yaw).abs())


func _tree(
	p: Vector3,
	scale: float,
	trunk: Batch,
	crown: Batch,
	body: StaticBody3D,
	crng: RandomNumberGenerator
) -> void:
	var s := scale * crng.randf_range(0.85, 1.15)
	trunk.add(
		Transform3D(Basis.from_scale(Vector3.ONE * scale), p + Vector3(0, 1.2 * scale, 0)),
		_c(Color("8a5a3c"))
	)
	var greens := ["6cbf5e", "559f4f", "7fcf6a"]
	crown.add(
		Transform3D(Basis.from_scale(Vector3.ONE * s), p + Vector3(0, 2.4 * scale + 1.1 * s, 0)),
		_c(Color(greens[crng.randi() % 3]))
	)
	_shape(body, p + Vector3(0, 1, 0), Vector3(0.6, 2, 0.6))


func _block_details(
	b: Dictionary,
	cr: Rect2,
	flat: Batch,
	obox: Batch,
	trunk: Batch,
	crown: Batch,
	body: StaticBody3D,
	crng: RandomNumberGenerator
) -> void:
	var r: Rect2 = b.r.intersection(cr)
	if r.size.x < 2 or r.size.y < 2:
		return
	match b.kind:
		"park":  # 나무 많이 + 산책길
			var n := int(r.get_area() / 90.0)
			for i in n:
				var p := Vector3(
					crng.randf_range(r.position.x, r.end.x),
					0,
					crng.randf_range(r.position.y, r.end.y)
				)
				if absf(p.x - b.r.get_center().x) > 2.5 and absf(p.z - b.r.get_center().y) > 2.5:
					_tree(p, crng.randf_range(0.9, 1.5), trunk, crown, body, crng)
			if b.r.has_point(cr.get_center()) or cr.has_point(b.r.get_center()):
				var c: Vector2 = b.r.get_center()
				flat.box(
					Vector3(c.x, 0.035, c.y), Vector3(b.r.size.x, 0.02, 3), _c(Color("e4d6b8"))
				)
				flat.box(
					Vector3(c.x, 0.035, c.y), Vector3(3, 0.02, b.r.size.y), _c(Color("e4d6b8"))
				)
		"plaza":  # 분수 + 벤치 + 가장자리 나무
			if cr.has_point(b.r.get_center()):
				var c: Vector2 = b.r.get_center()
				obox.box(Vector3(c.x, 0.4, c.y), Vector3(10, 0.8, 10), _c(Color("cfc6b4")))
				flat.box(Vector3(c.x, 0.82, c.y), Vector3(9, 0.02, 9), _c(Color("6fb8e8")))
				obox.box(Vector3(c.x, 2.0, c.y), Vector3(1.2, 2.4, 1.2), _c(Color("e8dcc0")))
				_shape(body, Vector3(c.x, 0.5, c.y), Vector3(10, 1, 10))
				for i in 8:  # 분수 둘레 벤치
					var a := i * TAU / 8
					var bp := Vector3(c.x, 0, c.y) + Vector3(sin(a), 0, cos(a)) * 9.0
					obox.box(
						bp + Vector3(0, 0.45, 0), Vector3(1.6, 0.12, 0.5), _c(Color("b07a4a")), a
					)
					obox.box(
						bp + Vector3(sin(a), 0, cos(a)) * 0.22 + Vector3(0, 0.78, 0),
						Vector3(1.6, 0.4, 0.1),
						_c(Color("b07a4a")),
						a
					)
			# 광장 안 가로등 격자 + 노점
			var gx := snappedf(r.position.x, 24.0) + 12.0
			while gx < r.end.x:
				var gz := snappedf(r.position.y, 24.0) + 12.0
				while gz < r.end.y:
					var gp := Vector3(gx, 0, gz)
					if (
						b.r.grow(-3).has_point(Vector2(gx, gz))
						and gp.distance_to(Vector3(b.r.get_center().x, 0, b.r.get_center().y)) > 14
					):
						if crng.randf() < 0.25:
							var sc := _c(Color(BRIGHT[crng.randi() % BRIGHT.size()]))
							obox.box(
								gp + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.4), _c(Color("e9dcc6"))
							)
							obox.box(gp + Vector3(0, 2.3, 0), Vector3(2.8, 0.2, 1.8), sc)
							_shape(body, gp + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.4))
						else:
							obox.box(
								gp + Vector3(0, 2.2, 0),
								Vector3(0.16, 4.4, 0.16),
								_c(Color("4b5260"))
							)
							obox.box(
								gp + Vector3(0, 4.45, 0),
								Vector3(0.5, 0.22, 0.5),
								_c(Color("fff0b3"))
							)
					gz += 24.0
				gx += 24.0
			var t := r.position.x + 4
			while t < r.end.x - 2:
				for z in [b.r.position.y + 2.5, b.r.end.y - 2.5]:
					if r.has_point(Vector2(t, z)):
						_tree(Vector3(t, 0, z), 1.0, trunk, crown, body, crng)
				t += 12.0
		"lots":  # 블록 안마당 나무 몇 그루
			var n := int(r.get_area() / 700.0)
			for i in n:
				var p := Vector2(
					crng.randf_range(r.position.x, r.end.x), crng.randf_range(r.position.y, r.end.y)
				)
				if not _on_lot(p, 2.5):
					_tree(
						Vector3(p.x, 0, p.y), crng.randf_range(0.9, 1.3), trunk, crown, body, crng
					)


func _on_lot(p: Vector2, margin: float) -> bool:
	for k in gen.chunk_lots.get(gen.chunk_of(p), []):
		if gen.lots[k].r.grow(margin).has_point(p):
			return true
	return false


func _reserved(p: Vector3, margin: float) -> bool:
	for r in gen.reserved:
		if r.grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _face(l: Dictionary) -> Transform3D:
	## 건물 앞면 가운데 기준 (x: 앞면 가로, y: 위, z: 길 쪽 바깥)
	var r: Rect2 = l.r
	var f: Vector2 = l.front
	var c := r.get_center()
	var depth := r.size.y if absf(f.y) > 0.5 else r.size.x
	return Transform3D(
		Basis(Vector3.UP, atan2(f.x, f.y)), Vector3(c.x, 0, c.y) + Vector3(f.x, 0, f.y) * depth / 2
	)


func lot_width(l: Dictionary) -> float:
	return l.r.size.x if absf(l.front.y) > 0.5 else l.r.size.y


func door_pos(l: Dictionary) -> Vector3:
	return _face(l) * Vector3(0, 0, 1.0)


func _lot_details(
	l: Dictionary, node: Node3D, detail: Batch, obox: Batch, crng: RandomNumberGenerator
) -> void:
	var f := _face(l)
	var w := lot_width(l)
	var fh: float = l.fh
	var lit := _c(Color("bfe0f2"))
	var win := _c(Color("4a6a92"))
	var glass := _c(Color("34506e"))
	var start := 1
	if l.store:
		if l.enter != "seamless":  # 열리는 가게는 실내(interiors.gd)가 쇼윈도를 만든다
			detail.add(
				(
					f
					* Transform3D(
						Basis.from_scale(Vector3(w * 0.8, 2.0, 0.1)), Vector3(0, 1.25, 0.03)
					)
				),
				glass
			)
		var awning := Color(BRIGHT[crng.randi() % BRIGHT.size()])
		obox.box(
			f * Vector3(0, 2.75, 0.65),
			Vector3(w * 0.9, 0.28, 1.3),
			_c(awning),
			f.basis.get_euler().y
		)
		detail.box(
			f * Vector3(0, 3.55, 0.08),
			Vector3(w * 0.75, 0.85, 0.16),
			_c(Color("fbf7ec")),
			f.basis.get_euler().y
		)
		_label(
			node,
			SHOPS[l.seed % SHOPS.size()],
			f * Transform3D(Basis(), Vector3(0, 3.55, 0.18)),
			awning.darkened(0.25),
			0.011,
			60.0
		)
	else:
		start = 0
		detail.box(
			f * Vector3(0, 1.0, 0.04),
			Vector3(1.1, 2.0, 0.16),
			_c(Color("8a5a3c")),
			f.basis.get_euler().y
		)
	for fl in range(start, l.floors):
		var y: float = fl * fh + fh * 0.5
		if l.zone == "downtown" and fl > 0:  # 통유리 띠창
			detail.add(
				(
					f
					* Transform3D(
						Basis.from_scale(Vector3(w - 1.2, 1.5, 0.1)), Vector3(0, y + 0.1, 0.03)
					)
				),
				glass
			)
			continue
		var x := -w / 2 + 1.3
		while x < w / 2 - 0.9:
			if fl > 0 or absf(x) > 1.3:
				detail.add(
					f * Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 0.1)), Vector3(x, y, 0.03)),
					lit if crng.randf() < 0.25 else win
				)
			x += 2.1
	if l.zone == "downtown" and l.floors >= 6 and crng.randf() < 0.5:  # 세로 돌출 간판
		var sx := (w / 2 - 0.8) * (1 if crng.randf() < 0.5 else -1)
		obox.box(
			f * Vector3(sx, 6.6, 0.7),
			Vector3(0.3, 4.4, 1.1),
			_c(Color(BRIGHT[crng.randi() % BRIGHT.size()])),
			f.basis.get_euler().y
		)


func _label(
	parent: Node,
	text: String,
	xf: Transform3D,
	color: Color,
	px: float,
	vis_end := 60.0,
	billboard := false
) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = main.font
	l.font_size = 64
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 12 if billboard else 0
	l.transform = xf
	l.visibility_range_end = vis_end
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)


func _shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = center
	body.add_child(cs)


func _occluder_box(v: PackedVector3Array, idx: PackedInt32Array, r: Rect2, h: float) -> void:
	var b := v.size()
	var rr := r.grow(-0.3)  # 살짝 안쪽 (자기 면을 가리지 않게)
	for y in [0.0, h - 0.3]:
		v.append(Vector3(rr.position.x, y, rr.position.y))
		v.append(Vector3(rr.end.x, y, rr.position.y))
		v.append(Vector3(rr.end.x, y, rr.end.y))
		v.append(Vector3(rr.position.x, y, rr.end.y))
	for q in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]:
		idx.append_array([b + q[0], b + q[1], b + q[2], b + q[0], b + q[2], b + q[3]])


# ---------- 실내: 가게 심리스 / 나머지 페이드 ----------


func _update_shells(p: Vector3) -> void:
	var near := {}
	var c := gen.chunk_of(Vector2(p.x, p.z))
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for k in gen.chunk_lots.get(Vector2i(x, z), []):
				var l: Dictionary = gen.lots[k]
				if (
					l.enter == "seamless"
					and l.r.get_center().distance_to(Vector2(p.x, p.z)) < SHELL_R
				):
					near[k] = true
	for k in shells.keys():
		if not near.has(k):
			shells[k].queue_free()
			shells.erase(k)
			var fg: Array = _far_ground[k]
			fg[0].set_instance_transform(fg[1], fg[2])
	for k in near:
		if not shells.has(k):
			shells[k] = Interiors.shop_shell(
				self, gen.lots[k], _face(gen.lots[k]), lot_width(gen.lots[k])
			)
			var fg: Array = _far_ground[k]
			fg[0].set_instance_transform(
				fg[1], Transform3D(Basis.from_scale(Vector3.ZERO), fg[2].origin)
			)


func _update_target(p: Vector3) -> void:
	var best := {}
	var bd := 1.8
	if interior != null:
		var exit: Vector3 = interior.get_meta("exit")
		if Vector3(p.x, 0, p.z).distance_to(exit) < bd:
			best = {"kind": "exit", "text": "[E]  밖으로 나가기"}
	elif not driving:
		var c := gen.chunk_of(Vector2(p.x, p.z))
		for x in range(c.x - 1, c.x + 2):
			for z in range(c.y - 1, c.y + 2):
				for k in gen.chunk_lots.get(Vector2i(x, z), []):
					var l: Dictionary = gen.lots[k]
					if l.enter == "fade":
						var d := door_pos(l).distance_to(Vector3(p.x, 0, p.z))
						if d < bd:
							bd = d
							best = {"kind": "door", "lot": k, "text": "[E]  들어가기"}
					elif l.enter == "seamless" and l.r.grow(-0.6).has_point(Vector2(p.x, p.z)):
						best = {
							"kind": "shop",
							"lot": k,
							"text": "[E]  %s 둘러보기" % SHOPS[l.seed % SHOPS.size()]
						}
		if player_pos().distance_to(car.position) < 4.0:
			best = {"kind": "car", "text": "[F]  운전하기   ·   [T] 빠른 이동"}
	if driving:
		best = {"kind": "drive", "text": "[F] 내리기   ·   제한 %d km/h" % _limit_here()}
	if (
		best.get("text", "") != target.get("text", "")
		or best.get("lot", -1) != target.get("lot", -1)
	):
		target = best
		if main.current_place.is_empty() and main.get("prompt"):
			main.prompt.text = best.get("text", "")
			main.prompt.visible = not best.is_empty()


func _use_target() -> void:
	match target.kind:
		"door":
			var l: Dictionary = gen.lots[target.lot]
			_fade_do(func(): _enter_interior(l))
		"exit":
			_fade_do(_exit_interior)
		"shop":
			var l: Dictionary = gen.lots[target.lot]
			entered.emit("shop", {"lot": target.lot, "name": SHOPS[l.seed % SHOPS.size()]})
			main._toast("%s — 아직 물건이 없다 (소비 시스템 연결 예정)" % SHOPS[l.seed % SHOPS.size()])


func _enter_interior(l: Dictionary) -> void:
	interior_back = door_pos(l) + Vector3(l.front.x, 0, l.front.y) * 1.5 + Vector3(0, 1, 0)
	interior = Interiors.pocket(self, l, INTERIOR_POS)
	main.player.position = interior.get_meta("spawn")
	entered.emit("building", {"zone": l.zone})


func _exit_interior() -> void:
	interior.queue_free()
	interior = null
	main.player.position = interior_back


func _build_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


func _fade_do(action: Callable) -> void:
	## 짧은 페이드 (큰 건물·빠른 이동)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	tw.tween_callback(action)
	tw.tween_property(_fade, "color:a", 0.0, 0.3)


# ---------- 차 ----------


func _spawn_car() -> void:
	car = Car.new()
	car.city = self
	add_child(car)
	# 집 앞 큰길(x=0) 가장자리에 세워 둔다
	var side := -1.0 if def.get("drive_left", CityDefs.country_of(def).drive_left) else 1.0
	car.position = Vector3(side * (CityGen.AVENUE_RH - 1.3), 0.6, 18)
	car.rotation.y = 0.0 if side > 0 else PI


func _enter_car() -> void:
	driving = true
	car.active = true
	main.player.visible = false
	main.player.set_physics_process(false)
	main.player.collision_layer = 0
	main.player.collision_mask = 0
	main.cam_arm.spring_length = 8.0
	main.cam_arm.add_excluded_object(car.get_rid())


func _exit_car() -> void:
	if car.linear_velocity.length() > 2.0:
		main._toast("차를 세우고 내리자.")
		return
	driving = false
	car.active = false
	main.player.visible = true
	main.player.set_physics_process(true)
	main.player.collision_layer = 1
	main.player.collision_mask = 1
	main.player.position = car.position + car.global_basis.x * -1.8 + Vector3(0, 1, 0)
	main.cam_arm.spring_length = 6.0


func road_at(p: Vector3) -> Dictionary:
	for k in gen.chunk_roads.get(gen.chunk_of(Vector2(p.x, p.z)), []):
		var r: Dictionary = gen.roads[k]
		if gen.road_rect(r).grow(-r.sw).has_point(Vector2(p.x, p.z)):
			return r
	return {}


func _limit_here() -> int:
	var r := road_at(car.position)
	return int(gen.speed_limit(r)) if not r.is_empty() else int(def.speed.street)


func _rules(delta: float) -> void:
	## 교통 법규: 과속(제한+10 을 3초 넘게) · 신호 위반(빨간불에 교차로 진입)
	var kmh := car.linear_velocity.length() * 3.6
	var limit := _limit_here()
	_speeding = _speeding + delta if kmh > limit + 10 else 0.0
	if _speeding > 3.0:
		_speeding = -20.0  # 한 번 걸리면 20초 쉼
		_violation("speeding", {"kmh": int(kmh), "limit": limit})
	var node := -1
	var p := Vector2(car.position.x, car.position.z)
	var ni := gen.nearest_node(p)
	var rh: Vector2 = gen.node_rh[ni]
	var np: Vector2 = gen.nodes[ni]
	if absf(p.x - np.x) < rh.y and absf(p.y - np.y) < rh.x:
		node = ni
	if node != _in_node and node >= 0 and traffic.has_light(node):
		var v := car.linear_velocity
		var vertical := absf(v.z) > absf(v.x)
		if v.length() > 2.0 and traffic.light(node, vertical) == 2:
			_violation("red_light", {"node": node})
	_in_node = node
	# 행인 치기
	for w in walkers:
		var n: Node3D = w.node
		if (
			n.visible
			and n.position.distance_to(car.position) < 1.6
			and car.linear_velocity.length() > 2.0
		):
			n.rotation.x = -PI / 2  # 넘어짐
			w.down = 3.0
			_violation("pedestrian", {"kmh": int(kmh)})


func on_crash(other: Node, impact: float) -> void:
	## car.gd 가 부딪힐 때 부른다
	if impact > 3.0:
		var what := "car" if other.is_in_group("npc_car") else "object"
		_violation("accident", {"with": what, "kmh": int(impact * 3.6)})


func _violation(kind: String, info: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_fine.get(kind, -99999) < 4000:
		return
	_last_fine[kind] = now
	var fine := int(CityDefs.FINES[kind] * CityDefs.country_of(def).fine)
	incidents.append({"kind": kind, "fine": fine, "info": info})
	incident.emit(kind, fine, info)
	var names := {
		"speeding": "과속", "red_light": "신호 위반", "accident": "접촉 사고", "pedestrian": "보행자 사고"
	}
	var money: String = main.career.won(fine) if main.get("career") else str(fine)
	# shortcut: 벌금은 아직 잔고에서 안 뺀다(훅만). 언론·평판 반영은 인생 시뮬 쪽에서 incident 신호를 받아서
	main._toast("%s! 벌금 %s (기사가 날 수도 있다)" % [names[kind], money])


# ---------- 빠른 이동 ----------


func destinations() -> Array:
	var out := []
	for p in main.PLACES:
		var s: Vector3 = p.size
		var side := -signf(p.pos.x)
		out.append({"name": p.name, "pos": p.pos + Vector3(side * (s.x / 2 + 2.5), 1, 0)})
	for m in gen.landmarks:
		var n := gen.nodes[gen.nearest_node(m.r.get_center())]
		out.append({"name": m.name, "pos": Vector3(n.x + AVENUE_SIDE, 1, n.y + AVENUE_SIDE)})
	return out


func trip(dest: Vector3, mode: String) -> Dictionary:
	## 빠른 이동 시간(분)·요금(원). 교통량이 많으면 차가 느려진다
	var p := player_pos()
	var km := gen.path_length(Vector2(p.x, p.z), Vector2(dest.x, dest.z)) / 1000.0
	var jam: float = TRAFFIC_CURVE[int(hour) % 24]
	var kmh: float = {"taxi": 34.0 - 14.0 * jam, "transit": 18.0, "chauffeur": 34.0 - 14.0 * jam}[mode]
	var wait: float = {"taxi": 4.0, "transit": 8.0, "chauffeur": 0.0}[mode]
	var cost: int = {"taxi": FARE_BASE + int(FARE_KM * km), "transit": 1500, "chauffeur": 0}[mode]
	return {"minutes": int(ceil(wait + km / kmh * 60.0)), "cost": cost, "km": km}


func _travel_menu() -> void:
	var opts := []
	for d in destinations():
		opts.append([d.name, _travel_modes.bind(d)])
	opts.append(["취소", main._close_dialog])
	main._show_dialog("빠른 이동", "어디로 갈까?", opts)


func _travel_modes(d: Dictionary) -> void:
	var opts := []
	for mode in ["taxi", "transit", "chauffeur"]:
		if mode == "chauffeur" and not chauffeur:
			continue
		var t := trip(d.pos, mode)
		var label: Variant = {"taxi": "택시", "transit": "대중교통", "chauffeur": "기사 차"}[mode]
		opts.append(
			[
				(
					"%s · %d분 · %s"
					% [label, t.minutes, main.career.won(t.cost) if t.cost > 0 else "무료"]
				),
				_travel.bind(d, mode)
			]
		)
	opts.append(["취소", main._close_dialog])
	main._show_dialog("%s 가기" % d.name, "어떻게 갈까?", opts)


func _travel(d: Dictionary, mode: String) -> void:
	main._close_dialog()
	if driving:
		car.linear_velocity = Vector3.ZERO
		_exit_car()
	var t := trip(d.pos, mode)
	_fade_do(func(): main.player.position = d.pos)
	traveled.emit(mode, t.minutes, t.cost)
	# shortcut: 시간·요금은 신호만(career 에 시각·지출 API 생기면 연결)
	main._toast("%s 도착 · %d분" % [d.name, t.minutes])


# ---------- 행인 ----------


func _walkers_init() -> void:
	for i in MAX_WALKERS:
		var node: Node3D = main._make_chibi(
			self, Vector3.ZERO, Color(SHIRTS[i % SHIRTS.size()]), Color(HAIRS[i % HAIRS.size()])
		)
		var w := {
			"node": node,
			"a": Vector3.ZERO,
			"b": Vector3.ZERO,
			"fwd": true,
			"speed": rng.randf_range(1.0, 1.6),
			"phase": rng.randf() * TAU,
			"down": 0.0
		}
		walkers.append(w)
		_place_walker(w, _player_pos, 0.0)


func _place_walker(w: Dictionary, p: Vector3, min_d: float) -> void:
	## 근처 인도 아무 곳에 다시 배치 (멀어진 행인 재활용)
	for tries in 12:
		var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(min_d, 110.0)
		var key := gen.chunk_of(Vector2(p.x, p.z) + off)
		var rs: Array = gen.chunk_roads.get(key, [])
		if rs.is_empty():
			continue
		var r: Dictionary = gen.roads[rs[rng.randi() % rs.size()]]
		if r.b - r.a < 14:
			continue
		var o: float = (r.rh + r.sw * 0.6) * (1 if rng.randf() < 0.5 else -1)
		w.a = _pt(r, r.a + r.rh + r.sw + 1, o)
		w.b = _pt(r, r.b - r.rh - r.sw - 1, o)
		var start: Vector3 = w.a.lerp(w.b, rng.randf())
		if start.distance_to(p) < min_d or _reserved(start, 0.5):
			continue
		w.node.position = start
		return


func _walkers_step(delta: float, p: Vector3) -> void:
	var want := int(MAX_WALKERS * WALK_CURVE[int(hour) % 24])
	for i in walkers.size():
		var w: Dictionary = walkers[i]
		var n: Node3D = w.node
		n.visible = i < want and interior == null
		if not n.visible:
			continue
		if w.down > 0:
			w.down -= delta
			if w.down <= 0:
				n.rotation.x = 0
			continue
		if n.position.distance_to(p) > 140:
			_place_walker(w, p, 70.0)
			continue
		var to: Vector3 = w.b if w.fwd else w.a
		var d := to - n.position
		d.y = 0
		if d.length() < 0.2:
			w.fwd = not w.fwd
			continue
		n.position += d.normalized() * w.speed * delta
		n.rotation.y = atan2(-d.x, -d.z)
		w.phase += delta * w.speed * 6.0
		n.position.y = absf(sin(w.phase)) * 0.07  # 통통 걷기


# ---------- 이사 · 실행 모드 ----------


func _check_moved() -> void:
	## 구단을 옮기면 새 도시로 이사 (페이드 후 다시 생성)
	matchday = main.get("career") != null and main.career.employed() and main.career.is_matchday()
	if main.get("career") == null or not main.career.employed():
		return
	var c := _club_city()
	if c != city_name and not driving and interior == null:
		city_name = c  # 중복 방지
		_fade_do(
			func():
				var next = get_script().new()
				name = "CityOld"
				queue_free()
				next.build(main, c)
				main._toast("%s 로 이사 왔다." % c)
		)


func _start_modes() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args or "--perf" in args:
		main._close_dialog()  # 캡처·측정 때는 시작 구단 고르기 창을 닫는다
	for a in args:
		if a.begins_with("--city-cap="):
			match a.substr(11):
				"drive":
					main.player.position = car.position + Vector3(-2, 1, 0)
					_enter_car()
					main.cam_pivot.rotation.y = car.rotation.y
				"shop":
					for k in gen.lots.size():
						var l: Dictionary = gen.lots[k]
						if (
							l.enter == "seamless"
							and (
								l.r.get_center().distance_to(Vector2(_player_pos.x, _player_pos.z))
								< 200
							)
						):
							var dp := door_pos(l)
							var fr := Vector3(l.front.x, 0, l.front.y)
							var depth: float = l.r.size.y if absf(fr.z) > 0.5 else l.r.size.x
							main.player.position = dp - fr * (1.0 + depth * 0.25) + Vector3(0, 1, 0)
							_update_shells(main.player.position)
							main.cam_pivot.rotation.y = atan2(fr.x, fr.z)  # 문 쪽에서 안을 본다
							main.cam_pivot.rotation.x = deg_to_rad(-10)
							break
				"house":
					for l in gen.lots:
						if l.enter == "fade" and l.zone in ["house", "apartment", "villa"]:
							main.player.position = door_pos(l) + Vector3(0, 1, 0)
							_enter_interior(l)
							main.cam_pivot.rotation.y = 0.0
							main.cam_pivot.rotation.x = deg_to_rad(-25)
							break
	if "--perf" in args:
		_perf()


func _perf() -> void:
	## 성능 측정: 큰길을 따라 15m/s 로 30초 이동하며 FPS·드로우콜·메모리 기록 후 종료
	var out := "user://city_perf.txt"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-out="):
			out = a.substr(11)
	main.player.set_physics_process(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # 상한 없이 여유를 본다
	for i in 30:
		await get_tree().process_frame
	var fps := []
	var draws := 0
	var t := 0.0
	var start: Vector3 = main.player.position
	while t < 30.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		main.player.position = start + Vector3(0, 0, -15.0 * t)
		main.cam_pivot.rotation.y = 0
		fps.append(1.0 / maxf(dt, 0.0001))
		draws = maxi(
			draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		)
	fps.sort()
	var lines := [
		(
			"city %s  lots %d  roads %d  nodes %d"
			% [city_name, gen.lots.size(), gen.roads.size(), gen.nodes.size()]
		),
		(
			"build_ms %.0f (gen %.0f, far %.0f, chunks %.0f x%d)  chunk_ms_max %.1f"
			% [
				stats.build_ms,
				stats.gen_ms,
				stats.far_ms,
				stats.chunks_ms,
				stats.chunks,
				stats.chunk_ms_max
			]
		),
		(
			"fps avg %.0f  p5 %.0f  min %.0f  draw_calls_max %d  instances_far %d"
			% [_avg(fps), fps[int(fps.size() * 0.05)], fps[0], draws, stats.instances_far]
		),
		(
			"mem_static_mb %.0f  video_mb %.0f  objects %d  nodes %d"
			% [
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.OBJECT_COUNT),
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
			]
		),
	]
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	print("\n".join(lines))
	get_tree().quit()


func _avg(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)
