extends Node3D
## 도시: 정의(city_defs) → 배치(city_gen) → 그리기·스트리밍·이동·실내.
## - city_far: 항상 로드(지형·물·다리·길·건물 몸통·지붕·랜드마크·대중교통 풍경, 256m 타일 MultiMesh)
## - city_chunk: 근처만 로드(청크 128m: 창문·간판·글씨·소품·주차 차·충돌·오클루더)
## - city_life: 행인(횡단·감독 알아보기)·페리·트램 / traffic: NPC 차 / car: 내 차 / interiors: 실내
## - 근처 가게(SHELL_R 안)는 1층을 속이 빈 실내로 바꿔서 심리스로 들어간다. 나머지 건물 문은 페이드 실내.
## 좌표: 배치는 축 정렬 '설계 좌표', 화면·물리는 휜 '월드 좌표' (gen.warp). 플레이어 위치는 to_plan 으로 바꿔 쓴다.
## 사용: CityScript.new().build(main)  (main.gd 는 그대로)
## 키: F 차 타기/내리기, T 빠른 이동(택시·대중교통·기사 차), E 들어가기

signal incident(kind: String, fine: int, info: Dictionary)  # 교통 위반·사고 → 커리어/평판 훅
signal traveled(mode: String, minutes: int, cost: int)  # 빠른 이동 → 시간·돈 훅
signal entered(kind: String, info: Dictionary)  # 가게·집 실내 → 소비 시스템 훅
signal recognized(info: Dictionary)  # 시민이 감독을 알아봄 → 평판·이벤트 훅

const CityDefs := preload("res://scripts/city_defs.gd")
const CityGen := preload("res://scripts/city_gen.gd")
const CityFar := preload("res://scripts/city_far.gd")
const CityChunk := preload("res://scripts/city_chunk.gd")
const CityLife := preload("res://scripts/city_life.gd")
const Batch := preload("res://scripts/city_batch.gd")
const Traffic := preload("res://scripts/traffic.gd")
const Car := preload("res://scripts/car.gd")
const Interiors := preload("res://scripts/interiors.gd")
const DEFAULT_CITY := "이스탄불"  # 기준 도시 (무직일 때 보여줄 도시)
const LOAD_R := 300.0
const UNLOAD_R := 400.0
const SHELL_R := 55.0
const AVENUE_SIDE := CityGen.AVENUE_RH + 1.5  # 큰길 중심 → 인도
const BRIDGE_Y := 0.05  # 다리 상판 = 물가 길 높이 (차가 턱 없이 올라감)
const WATER_Y := -0.3
const INTERIOR_POS := Vector3(6000, 0, 6000)  # 페이드 실내를 짓는 곳 (도시 밖, 월드 좌표)
const SHIRTS := ["e86a5c", "4aa3df", "f2c14e", "7bc47f", "b58bd6", "f5f5f0", "38404f", "e99a5a"]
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
const FARE_BASE := 4800
const FARE_KM := 1500

var main: Node3D
var gen: CityGen
var def: Dictionary
var ident: Dictionary
var city_name := ""
var hour := 8.5  # shortcut: career 에 시간이 없어서 고정(--hour=). 시간 흐름은 인생 시뮬 붙일 때
var matchday := false
var chauffeur := false  # 기사 차: 명성·부 조건은 커리어에서 켠다
var fame := -1.0  # 감독 명성 0~1 (시민이 알아보는 확률). 음수면 고용 여부로 짐작
var lots: Array[Rect2] = []  # 모든 부지 (설계 좌표, 기존 테스트 호환)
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
var movers: Array = []  # 페리·트램 {node, a, b, t, speed, boat}
var far_ground := {}  # lot id → [MultiMesh, index, Transform3D] (가게 1층: 실내 열면 숨김)
var rng := RandomNumberGenerator.new()
var unit := BoxMesh.new()
var prism := PrismMesh.new()
var dome := SphereMesh.new()
var _mats := {}
var _meshes := {}
var _fade: ColorRect
var _tick := 0.0
var _speeding := 0.0
var _last_fine := {}
var _in_node := -1
var _spawn := Vector3(-23, 0, 25)  # --spawn= (설계 좌표)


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
			_spawn = Vector3(float(xz[0]), 0, float(xz[1]))
	city_name = city if city != "" else _club_city()
	def = CityDefs.get_def(city_name, _club_country())
	ident = def.identity
	var reserve: Array[Rect2] = []
	for p in m.PLACES:  # 장소 건물 + 입구~큰길 앞마당은 비운다
		var s: Vector3 = p.size
		var c: Vector3 = p.pos
		reserve.append(Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z).grow(3))
		reserve.append(Rect2(minf(0, c.x), c.z - s.z / 2 - 3.5, absf(c.x), s.z + 7))
	var tg := Time.get_ticks_usec()
	gen = CityGen.new().generate(def, reserve)
	stats.gen_ms = (Time.get_ticks_usec() - tg) / 1000.0
	Batch.gen = gen
	for l in gen.lots:
		lots.append(l.r)
	rng.seed = def.seed
	unit.size = Vector3.ONE
	prism.size = Vector3.ONE
	dome.radius = 0.5
	dome.height = 0.5
	dome.is_hemisphere = true
	dome.radial_segments = 16
	dome.rings = 6
	_apply_sky()
	var tf := Time.get_ticks_usec()
	CityFar.terrain(self)
	CityFar.build(self)
	CityFar.transit(self)
	stats.far_ms = (Time.get_ticks_usec() - tf) / 1000.0
	traffic = Traffic.new()
	traffic.setup(self)
	add_child(traffic)
	_spawn_car()
	var tc := Time.get_ticks_usec()
	_stream(_spawn, true)
	stats.chunks_ms = (Time.get_ticks_usec() - tc) / 1000.0
	stats.chunks = chunks.size()
	CityLife.init(self)
	_build_fade()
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


# ---------- 좌표 ----------


func to_world(p: Vector3) -> Vector3:
	## 설계 → 월드 (y 그대로)
	var w: Vector2 = gen.warp(Vector2(p.x, p.z))
	return Vector3(w.x, p.y, w.y)


func to_plan(q: Vector3) -> Vector3:
	var p: Vector2 = gen.unwarp(Vector2(q.x, q.z))
	return Vector3(p.x, q.y, p.y)


func world_xf(xf: Transform3D) -> Transform3D:
	## 설계 변환 → 월드 (노드·충돌용: 기울이지 않고 돌리기만)
	var o := Vector2(xf.origin.x, xf.origin.z)
	return Transform3D(Basis(Vector3.UP, gen.warp_yaw(o)) * xf.basis, to_world(xf.origin))


func player_pos() -> Vector3:
	## 월드 좌표
	if main.get("player") and is_instance_valid(main.player):
		return main.player.position
	return to_world(_spawn)


func plan_pos() -> Vector3:
	return to_plan(player_pos())


func surface_y(p: Vector2) -> float:
	## 걷고 달리는 면의 높이 (설계 좌표, 물 위 = 다리)
	var h := gen.height(p)
	return BRIDGE_Y if h <= CityGen.SEABED else h


func ground(p: Vector3) -> Vector3:
	## 같은 x,z 의 땅 위 점 (설계 좌표)
	return Vector3(p.x, surface_y(Vector2(p.x, p.z)), p.z)


func pt(r: Dictionary, t: float, o: float, y := 0.0) -> Vector3:
	## 길 기준 좌표(진행 t, 옆 o) → 설계 좌표
	return Vector3(r.c + o, y, t) if r.v else Vector3(t, y, r.c + o)


func sz(r: Dictionary, along: float, across: float, h: float) -> Vector3:
	return Vector3(across, h, along) if r.v else Vector3(along, h, across)


func reserved_at(p: Vector3, margin: float) -> bool:
	for r in gen.reserved:
		if r.grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _process(delta: float) -> void:
	if driving:
		main.player.position = car.position + Vector3(0, 1.0, 0)
		main.cam_pivot.rotation.y = lerp_angle(
			main.cam_pivot.rotation.y, car.rotation.y, 2.5 * delta
		)
	var p := plan_pos()
	_tick += delta
	if _tick > 0.25:
		_tick = 0.0
		_stream(p, false)
		_update_shells(player_pos())
		_update_target(player_pos())
		_check_moved()
	if not load_queue.is_empty():  # 한 프레임에 한 청크씩 (끊김 방지)
		var key: Vector2i = load_queue.pop_front()
		if not chunks.has(key):
			_build_chunk(key)
	CityLife.step(self, delta, p)
	CityLife.transit_step(self, delta)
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


# ---------- 하늘 ----------


func _apply_sky() -> void:
	## 도시마다 하늘색·안개·햇빛 각도 (main 이 만든 환경을 덮어씀)
	var sky: Dictionary = ident.sky
	for n in main.get_children():
		if n is WorldEnvironment:
			var env: Environment = n.environment
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			if sm:
				sm.sky_top_color = Color(sky.sky)
				sm.sky_horizon_color = Color(sky.horizon)
				sm.ground_horizon_color = Color(sky.horizon)
			env.fog_light_color = Color(sky.horizon)
			env.fog_density = sky.fog
		elif n is DirectionalLight3D:
			n.light_color = Color(sky.sun)
			n.rotation_degrees.x = sky.sun_pitch
			n.directional_shadow_max_distance = 80.0  # 그림자는 가까이만 → 해상도↑ (OPENSOURCE.md 15장)


# ---------- 그리기 도구 (city_far · city_chunk · city_draw · traffic 이 씀) ----------


func _c(color: Color) -> Color:
	## 스타일 채도 (main._toon 과 같은 식). 인스턴스 색(COLOR)은 셰이더가 sRGB 변환을 안 하므로 선형으로
	return Color.from_hsv(color.h, clampf(color.s * main.style.sat, 0, 1), color.v).srgb_to_linear()


func inst_mat(outline: bool, box := true) -> Material:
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


func mmi(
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


func cyl(top: float, bottom: float, h: float) -> Mesh:
	var key := "c%s_%s_%s" % [top, bottom, h]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = 8
		_meshes[key] = m
	return _meshes[key]


func sphere(r: float, h: float) -> Mesh:
	var key := "s%s_%s" % [r, h]
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 10
		m.rings = 6
		_meshes[key] = m
	return _meshes[key]


func shape(body: StaticBody3D, center: Vector3, size: Vector3, yaw := 0.0) -> void:
	## 충돌 상자 (설계 좌표 → 월드). 휜 도시에선 긴 상자를 잘라서 휜 모양을 따라가게
	var long := maxf(size.x, size.z)
	if Batch.curved() and long > Batch.MAX_PIECE:
		var rot := Basis(Vector3.UP, yaw)
		var along_x := size.x >= size.z
		var k := ceili(long / Batch.MAX_PIECE)
		var axis: Vector3 = rot.x if along_x else rot.z
		var piece := (
			Vector3(size.x / k + 0.3, size.y, size.z)
			if along_x
			else Vector3(size.x, size.y, size.z / k + 0.3)
		)
		for i in k:
			shape(body, center + axis * (long * ((i + 0.5) / k - 0.5)), piece, yaw)
		return
	var cs := CollisionShape3D.new()
	if Batch.curved():  # 휜 자리는 상자가 평행사변형으로 기울어 있어서, 그 모서리 그대로 볼록 충돌
		var xf := Batch.to_world(Transform3D(Basis(Vector3.UP, yaw), center))
		var pts := PackedVector3Array()
		for i in 8:
			pts.append(
				xf * ((Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * 0.5) * size)
			)
		var cv := ConvexPolygonShape3D.new()
		cv.points = pts
		cs.shape = cv
	else:
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	body.add_child(cs)


func label(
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
	l.transform = world_xf(xf)
	l.visibility_range_end = vis_end
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)


func tree(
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
	shape(body, p + Vector3(0, 1, 0), Vector3(0.6, 2, 0.6))


func face(l: Dictionary) -> Transform3D:
	## 건물 앞면 가운데 기준 (설계 좌표. x: 앞면 가로, y: 위(1층 바닥=0), z: 길 쪽 바깥)
	var r: Rect2 = l.r
	var f: Vector2 = l.front
	var ctr := r.get_center()
	var depth := r.size.y if absf(f.y) > 0.5 else r.size.x
	return Transform3D(
		Basis(Vector3.UP, atan2(f.x, f.y)),
		Vector3(ctr.x, l.top, ctr.y) + Vector3(f.x, 0, f.y) * depth / 2
	)


func shop_name(l: Dictionary) -> String:
	## 가게 종류 (나라마다 다름: COUNTRY.shops)
	var shops: Array = CityDefs.country_of(def).get("shops", CityDefs.SHOPS)
	return shops[l.seed % shops.size()]


func lot_width(l: Dictionary) -> float:
	return l.r.size.x if absf(l.front.y) > 0.5 else l.r.size.y


func _door_plan(l: Dictionary) -> Vector3:
	return ground(face(l) * Vector3(0, 0, 1.0))


func door_pos(l: Dictionary) -> Vector3:
	## 문 앞 (월드 좌표)
	return to_world(_door_plan(l))


# ---------- 청크 스트리밍 ----------


func _stream(p: Vector3, now: bool) -> void:
	## p: 설계 좌표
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
	chunks[key] = CityChunk.build(self, key)
	stats.chunk_ms_max = maxf(stats.get("chunk_ms_max", 0.0), (Time.get_ticks_usec() - t0) / 1000.0)


# ---------- 실내: 가게 심리스 / 나머지 페이드 ----------


func _update_shells(world_p: Vector3) -> void:
	var p := to_plan(world_p)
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
			var fg: Array = far_ground[k]
			fg[0].set_instance_transform(fg[1], fg[2])
	for k in near:
		if not shells.has(k):
			var l: Dictionary = gen.lots[k]
			shells[k] = Interiors.shop_shell(self, l, world_xf(face(l)), lot_width(l))
			var fg: Array = far_ground[k]
			fg[0].set_instance_transform(
				fg[1], Transform3D(Basis.from_scale(Vector3.ZERO), fg[2].origin)
			)


func _update_target(world_p: Vector3) -> void:
	var p := to_plan(world_p)
	var best := {}
	var bd := 1.8
	if interior != null:
		var exit: Vector3 = interior.get_meta("exit")
		if Vector3(world_p.x, 0, world_p.z).distance_to(Vector3(exit.x, 0, exit.z)) < bd:
			best = {"kind": "exit", "text": "[E]  밖으로 나가기"}
	elif not driving:
		var c := gen.chunk_of(Vector2(p.x, p.z))
		for x in range(c.x - 1, c.x + 2):
			for z in range(c.y - 1, c.y + 2):
				for k in gen.chunk_lots.get(Vector2i(x, z), []):
					var l: Dictionary = gen.lots[k]
					if l.enter == "fade":
						var dp := _door_plan(l)
						var d := Vector2(dp.x, dp.z).distance_to(Vector2(p.x, p.z))
						if d < bd:
							bd = d
							best = {"kind": "door", "lot": k, "text": "[E]  들어가기"}
					elif l.enter == "seamless" and l.r.grow(-0.6).has_point(Vector2(p.x, p.z)):
						best = {"kind": "shop", "lot": k, "text": "[E]  %s 둘러보기" % shop_name(l)}
		if world_p.distance_to(car.position) < 4.0:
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
			entered.emit("shop", {"lot": target.lot, "name": shop_name(l)})
			main._toast("%s — 아직 물건이 없다 (소비 시스템 연결 예정)" % shop_name(l))


func _enter_interior(l: Dictionary) -> void:
	interior_back = (
		to_world(_door_plan(l) + Vector3(l.front.x, 0, l.front.y) * 1.5) + Vector3(0, 1, 0)
	)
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
	var p := ground(Vector3(side * (CityGen.AVENUE_RH - 1.3), 0, 18))
	car.position = to_world(p) + Vector3(0, 0.6, 0)
	car.rotation.y = (0.0 if side > 0 else PI) + gen.warp_yaw(Vector2(p.x, p.z))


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
	## p: 설계 좌표
	for k in gen.chunk_roads.get(gen.chunk_of(Vector2(p.x, p.z)), []):
		var r: Dictionary = gen.roads[k]
		var rr: Rect2 = gen.road_rect(r)
		if rr.grow(-minf(r.sw, minf(rr.size.x, rr.size.y) / 2 - 0.1)).has_point(Vector2(p.x, p.z)):
			return r
	return {}


func _limit_here() -> int:
	var r := road_at(to_plan(car.position))
	return int(gen.speed_limit(r)) if not r.is_empty() else int(def.speed.street)


func _rules(delta: float) -> void:
	## 교통 법규: 과속(제한+10 을 3초 넘게) · 신호 위반(빨간불에 교차로 진입) · 보행자
	var kmh := car.linear_velocity.length() * 3.6
	var limit := _limit_here()
	_speeding = _speeding + delta if kmh > limit + 10 else 0.0
	if _speeding > 3.0:
		_speeding = -20.0  # 한 번 걸리면 20초 쉼
		_violation("speeding", {"kmh": int(kmh), "limit": limit})
	var node := -1
	var cp := to_plan(car.position)
	var p := Vector2(cp.x, cp.z)
	var ni := gen.nearest_node(p)
	var rh: Vector2 = gen.node_rh[ni]
	var np: Vector2 = gen.nodes[ni]
	if absf(p.x - np.x) < rh.y and absf(p.y - np.y) < rh.x:
		node = ni
	if node != _in_node and node >= 0 and traffic.has_light(node):
		var v := car.linear_velocity.rotated(Vector3.UP, -gen.warp_yaw(p))  # 설계 좌표 기준 방향
		var vertical := absf(v.z) > absf(v.x)
		if v.length() > 2.0 and traffic.light(node, vertical) == 2:
			_violation("red_light", {"node": node})
	_in_node = node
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
	## 갈 곳 (pos: 설계 좌표)
	var out := []
	for p in main.PLACES:
		var s: Vector3 = p.size
		var side := -signf(p.pos.x)
		out.append({"name": p.name, "pos": p.pos + Vector3(side * (s.x / 2 + 2.5), 1, 0)})
	for m in gen.landmarks:
		var n := gen.nodes[gen.nearest_node(m.r.get_center())]
		out.append(
			{
				"name": m.name,
				"pos": ground(Vector3(n.x + AVENUE_SIDE, 0, n.y + AVENUE_SIDE)) + Vector3(0, 1, 0)
			}
		)
	return out


func trip(dest: Vector3, mode: String) -> Dictionary:
	## 빠른 이동 시간(분)·요금(원). dest: 설계 좌표. 교통량이 많으면 차가 느려지고, 대중교통은 페리를 탈 수 있다
	var p := plan_pos()
	var by_transit := mode == "transit"
	var km := gen.path_length(Vector2(p.x, p.z), Vector2(dest.x, dest.z), by_transit) / 1000.0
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
	var names := {"taxi": "택시", "transit": "대중교통", "chauffeur": "기사 차"}
	if "ferry" in ident.transit:
		names.transit = "대중교통(페리 포함)"
	for mode in ["taxi", "transit", "chauffeur"]:
		if mode == "chauffeur" and not chauffeur:
			continue
		var t := trip(d.pos, mode)
		opts.append(
			[
				(
					"%s · %d분 · %s"
					% [names[mode], t.minutes, main.career.won(t.cost) if t.cost > 0 else "무료"]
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
	_fade_do(func(): main.player.position = to_world(d.pos))
	traveled.emit(mode, t.minutes, t.cost)
	# shortcut: 시간·요금은 신호만(career 에 시각·지출 API 생기면 연결)
	main._toast("%s 도착 · %d분" % [d.name, t.minutes])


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
		if a.begins_with("--spawn="):  # 캡처용: 가장 가까운 교차로에 선다 (건물 안에 서지 않게, 휜 자리·언덕 높이)
			var nd: Vector2 = gen.nodes[gen.nearest_node(Vector2(_spawn.x, _spawn.z))]
			main.player.position = to_world(ground(Vector3(nd.x, 0, nd.y))) + Vector3(0, 1, 0)
		elif a.begins_with("--look="):
			var xz := a.substr(7).split(",")
			var d: Vector3 = to_world(Vector3(float(xz[0]), 0, float(xz[1]))) - main.player.position
			main.cam_pivot.rotation.y = atan2(-d.x, -d.z)
			main.player.rotation.y = main.cam_pivot.rotation.y
		elif a.begins_with("--cam="):  # 캡처용 카메라: 거리,내려다보는 각도(도)
			var dp := a.substr(6).split(",")
			main.cam_arm.spring_length = float(dp[0])
			main.cam_arm.collision_mask = 0  # 높은 카메라가 건물에 걸려 당겨지지 않게
			main.cam_pivot.rotation.x = deg_to_rad(-float(dp[1]))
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
							and l.r.get_center().distance_to(Vector2(_spawn.x, _spawn.z)) < 200
						):
							var fr := Vector3(l.front.x, 0, l.front.y)
							var depth: float = l.r.size.y if absf(fr.z) > 0.5 else l.r.size.x
							main.player.position = (
								to_world(_door_plan(l) - fr * (1.0 + depth * 0.25))
								+ Vector3(0, 1, 0)
							)
							_update_shells(main.player.position)
							main.cam_pivot.rotation.y = (
								atan2(fr.x, fr.z) + gen.warp_yaw(l.r.get_center())
							)  # 문 쪽에서 안을 본다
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
	## 헤드리스면 렌더링이 없어서 FPS 는 CPU 쪽(스트리밍·교통·행인) 비용만 반영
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
	var start := plan_pos()
	while t < 30.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		main.player.position = to_world(ground(start + Vector3(0, 0, -15.0 * t))) + Vector3(0, 1, 0)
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
