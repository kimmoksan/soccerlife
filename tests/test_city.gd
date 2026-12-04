extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_city.gd
## 도시: 장소 안 막힘 · 생성 결정성 · 길/차선 그래프 연결 · 모든 도시 생성 · 차 물리 · NPC 교통 · 실내 · 성능 상한

const CityDefs := preload("res://scripts/city_defs.gd")
const CityGen := preload("res://scripts/city_gen.gd")
const WorldDB := preload("res://scripts/world_db.gd")
const Interiors := preload("res://scripts/interiors.gd")

var failed := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame  # main._ready 가 돌고 나서
	var city = main.get_node("City")
	_places(main, city)
	_determinism()
	_graph(city.gen, city.def.name)
	check(
		city.traffic.lane_graph_reachable() == city.traffic.lanes.size(),
		"차선 그래프 강연결 (%d/%d)" % [city.traffic.lane_graph_reachable(), city.traffic.lanes.size()]
	)
	check(city.traffic.lights.size() > 50, "신호등 %d개" % city.traffic.lights.size())
	_all_cities()
	_perf(city)
	await _edge(main, city)
	await _car(main, city)
	await _traffic(city)
	_interiors(main, city)
	_hooks(city)
	print("city tests: OK" if failed == 0 else "city tests: %d FAILED" % failed)
	quit(failed)


func _places(main: Node3D, city) -> void:
	check(city.lots.size() > 5000, "건물 충분 (%d)" % city.lots.size())
	check(city.walkers.size() >= 10, "행인 %d명" % city.walkers.size())
	for p in main.PLACES:
		var s: Vector3 = p.size
		var c: Vector3 = p.pos
		var body := Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z)
		var path := Rect2(minf(0, c.x), c.z - 2, absf(c.x), 4)  # 큰길 ~ 입구
		for l in city.lots:
			check(not l.intersects(body), "%s 건물과 겹침" % p.id)
			check(not l.intersects(path), "%s 입구 길 막힘" % p.id)
	for l in city.lots:
		check(not l.has_point(Vector2(-23, 25)), "시작 위치 막힘")
	# 부지끼리, 부지와 길은 안 겹친다
	var g = city.gen
	for key in g.chunk_lots:
		var ids: Array = g.chunk_lots[key]
		for a in ids.size():
			var ra: Rect2 = g.lots[ids[a]].r.grow(-0.05)
			for b in range(a + 1, ids.size()):
				check(not ra.intersects(g.lots[ids[b]].r), "부지 겹침 %s" % key)
			for k in g.chunk_roads.get(key, []):
				var rr: Rect2 = g.road_rect(g.roads[k]).grow(-0.05)
				check(not ra.intersects(rr), "부지가 길·인도 위 %s" % key)


func _determinism() -> void:
	var d := CityDefs.get_def("리스본")
	var a = CityGen.new().generate(d)
	var b = CityGen.new().generate(d)
	check(a.signature() == b.signature(), "같은 정의 → 같은 도시")
	var c = CityGen.new().generate(CityDefs.get_def("맨체스터", "잉글랜드"))
	check(a.signature() != c.signature(), "다른 도시 → 다른 배치")
	var m1: Array = CityDefs.get_def("맨체스터").avenues_x
	var m2: Array = CityDefs.get_def("맨체스터").avenues_x
	check(m1 == m2, "자동 정의 결정성")


func _graph(g, label: String) -> void:
	## 걷기 그래프가 한 덩어리이고, 장소·랜드마크까지 길로 갈 수 있다
	var seen := {0: true}
	var stack := [0]
	var adj := []
	adj.resize(g.nodes.size())
	for i in adj.size():
		adj[i] = []
	for r in g.roads:
		adj[r.n0].append(r.n1)
		adj[r.n1].append(r.n0)
	while not stack.is_empty():
		var n: int = stack.pop_back()
		for o in adj[n]:
			if not seen.has(o):
				seen[o] = true
				stack.append(o)
	check(
		seen.size() == g.nodes.size(), "%s 길 그래프 연결 (%d/%d)" % [label, seen.size(), g.nodes.size()]
	)
	var start: Vector2 = Vector2(-23, 25)
	for m in g.landmarks:
		check(g.path_length(start, m.r.get_center()) < INF, "%s → %s 도달" % [label, m.name])
	check(g.node_at(Vector2.ZERO) >= 0, "%s 원점 교차로 (main.PLACES 큰길)" % label)


func _all_cities() -> void:
	## world_db 도시들이 생성되고 길이 이어진다. 기본은 3개 중 1개, 전부는 -- --all-cities
	var t0 := Time.get_ticks_msec()
	var every := 1 if "--all-cities" in OS.get_cmdline_user_args() else 3
	var seen := {}
	for country in WorldDB.COUNTRIES:
		for c in country.cities:
			if seen.has(c):
				continue
			seen[c] = true
			if seen.size() % every != 1 % every:
				continue
			var g = CityGen.new().generate(CityDefs.get_def(c, country.name))
			check(g.lots.size() > 3000, "%s 건물 %d" % [c, g.lots.size()])
			check(g.landmarks.size() >= 2, "%s 랜드마크 %d" % [c, g.landmarks.size()])
			_graph(g, c)
	print("  all cities: %d개, %d ms" % [seen.size(), Time.get_ticks_msec() - t0])


func _perf(city) -> void:
	var s: Dictionary = city.stats
	print(
		(
			"  perf: gen %.0f ms, far %.0f, chunks %.0f (%d), build %.0f, chunk max %.1f, far inst %d"
			% [
				s.gen_ms,
				s.far_ms,
				s.chunks_ms,
				s.chunks,
				s.build_ms,
				s.chunk_ms_max,
				s.instances_far
			]
		)
	)
	check(s.gen_ms < 600, "생성 600ms 이내 (%.0f)" % s.gen_ms)
	check(s.build_ms < 6000, "도시 로드 6초 이내 (%.0f)" % s.build_ms)
	check(s.chunk_ms_max < 80, "청크 하나 80ms 이내 (%.1f)" % s.chunk_ms_max)
	check(s.instances_far < 120000, "원경 인스턴스 상한 (%d)" % s.instances_far)


func _edge(main: Node3D, city) -> void:
	## 도시 끝(2km 넘는 곳)에서도 땅이 있다 (Jolt WorldBoundary 크기 한계 회귀 방지)
	main._close_dialog()
	main.player.position = Vector3(city.def.size / 2 - 30, 2, -city.def.size / 2 + 30)
	for i in 40:
		await physics_frame
	check(main.player.position.y > -0.5, "도시 끝에서 안 떨어짐 (y %.1f)" % main.player.position.y)


func _car(main: Node3D, city) -> void:
	## VehicleBody3D 가 앞(−Z)으로 달리고, 내리면 걷기로 돌아온다
	main.player.position = city.car.position + Vector3(-2, 1, 0)
	city._enter_car()
	check(city.driving and not main.player.visible, "차 타기")
	for i in 30:
		await physics_frame
	var start: Vector3 = city.car.position
	Input.action_press("move_up")
	for i in 120:
		await physics_frame
	Input.action_release("move_up")
	var moved: Vector3 = city.car.position - start
	var fwd: Vector3 = -city.car.global_basis.z
	check(moved.dot(fwd) > 3.0, "가속하면 앞으로 감 (%.1fm)" % moved.dot(fwd))
	check(absf(city.car.position.y) < 2.0, "차가 땅 위 (y %.2f)" % city.car.position.y)
	Input.action_press("move_down")
	for i in 180:
		await physics_frame
	Input.action_release("move_down")
	city.car.linear_velocity = Vector3.ZERO
	city._exit_car()
	check(not city.driving and main.player.visible, "차에서 내리기")


func _traffic(city) -> void:
	var tr = city.traffic
	city.hour = 8.0
	for i in 90:
		await physics_frame
	check(tr.cars.size() > 10, "출근 시간 NPC 차 %d대" % tr.cars.size())
	var before := {}
	for c in tr.cars:
		before[c.body] = c.body.position
	for i in 120:
		await physics_frame
	var moving := 0
	for c in tr.cars:
		if before.has(c.body) and c.body.position.distance_to(before[c.body]) > 2.0:
			moving += 1
	check(moving > 3, "차가 움직인다 (%d대)" % moving)
	city.hour = 3.0
	tr._manage(city.player_pos())
	check(int(tr.MAX_CARS * tr.density()) < 10, "새벽엔 차가 적다")
	city.hour = 8.0
	# 신호: 한 교차로에서 세로·가로가 동시에 초록이 아니다
	var n: int = tr.lights.keys()[0]
	for s in 60:
		tr.t = s * 0.5
		check(not (tr.light(n, true) == 0 and tr.light(n, false) == 0), "신호 충돌")


func _interiors(main: Node3D, city) -> void:
	var g = city.gen
	var house := {}
	var shop := -1
	for k in g.lots.size():
		var l: Dictionary = g.lots[k]
		if house.is_empty() and l.enter == "fade" and l.zone == "apartment":
			house = l
		if shop < 0 and l.enter == "seamless":
			shop = k
	check(not house.is_empty() and shop >= 0, "실내 후보 있음")
	# 페이드 실내: 들어갔다 나오기
	main.player.position = city.door_pos(house) + Vector3(0, 1, 0)
	city._update_target(main.player.position)
	check(city.target.get("kind", "") == "door", "문 앞에서 [E] 들어가기")
	city._enter_interior(house)
	check(
		city.interior != null and main.player.position.distance_to(city.INTERIOR_POS) < 10, "실내로 이동"
	)
	city._update_target(main.player.position)
	check(city.target.get("kind", "") == "exit", "실내 문 앞 [E] 나가기")
	city._exit_interior()
	check(
		city.interior == null and main.player.position.distance_to(city.door_pos(house)) < 4,
		"밖으로 나옴"
	)
	# 심리스 가게: 가까이 가면 1층이 실내로 열리고, 안에 들어가면 둘러보기
	var l: Dictionary = g.lots[shop]
	main.player.position = Vector3(l.r.get_center().x, 1, l.r.get_center().y)
	city._update_shells(main.player.position)
	city._update_target(main.player.position)
	check(city.shells.has(shop), "가게 실내 열림")
	check(city.target.get("kind", "") == "shop", "가게 안 [E] 둘러보기")
	main.player.position = Vector3(5000, 1, -5000)
	city._update_shells(main.player.position)
	check(city.shells.is_empty(), "멀어지면 가게 실내 닫힘")


func _hooks(city) -> void:
	var got := []
	city.incident.connect(func(kind, fine, _info): got.append([kind, fine]))
	city._violation("red_light", {})
	check(got.size() == 1 and got[0][1] > 0, "신호 위반 → incident 신호·벌금")
	check(city.incidents.size() >= 1, "위반 기록")
	var t: Dictionary = city.trip(Vector3(30, 0, -40), "taxi")
	var tr: Dictionary = city.trip(Vector3(30, 0, -40), "transit")
	check(t.minutes > 0 and t.cost > 0, "택시 시간·요금")
	check(tr.cost < t.cost, "대중교통이 더 쌈")
