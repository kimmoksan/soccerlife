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
	_identity()
	_difference()
	_transit(city.gen)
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
	_life(main, city)
	print("city tests: OK" if failed == 0 else "city tests: %d FAILED" % failed)
	quit(failed)


static func _hit(l: Dictionary, r: Rect2) -> bool:
	return CityGen.obb_hit(l.c, l.u, Vector2(l.w, l.d) / 2, r.get_center(), Vector2.RIGHT, r.size / 2)


func _places(main: Node3D, city) -> void:
	var g = city.gen
	check(g.lots.size() > 5000, "건물 충분 (%d)" % g.lots.size())
	check(city.walkers.size() >= 10, "행인 %d명" % city.walkers.size())
	for p in main.PLACES:
		var s: Vector3 = p.size
		var c: Vector3 = p.pos
		var body := Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z)
		var path := Rect2(minf(0, c.x), c.z - 2, absf(c.x), 4)  # 큰길 ~ 입구
		for l in g.lots:
			check(not _hit(l, body), "%s 건물과 겹침" % p.id)
			check(not _hit(l, path), "%s 입구 길 막힘" % p.id)
	for l in g.lots:
		check(not g.lot_has(l, Vector2(-23, 25)), "시작 위치 막힘")
	# 부지끼리, 부지와 길(차도+인도)은 안 겹친다 (방향 있는 상자 검사)
	var bad_lot := 0
	var bad_road := 0
	for key in g.chunk_lots:
		var ids: Array = g.chunk_lots[key]
		for a in ids.size():
			var la: Dictionary = g.lots[ids[a]]
			var ha := Vector2(la.w, la.d) / 2 - Vector2.ONE * 0.05
			for b in range(a + 1, ids.size()):
				var lb: Dictionary = g.lots[ids[b]]
				if CityGen.obb_hit(la.c, la.u, ha, lb.c, lb.u, Vector2(lb.w, lb.d) / 2):
					bad_lot += 1
			for k in g.road_near(la.c, 30.0):
				var cor: Array = g.road_corridor(g.roads[k], -0.05)
				if CityGen.obb_hit(la.c, la.u, ha, cor[0], cor[1], cor[2]):
					bad_road += 1
	check(bad_lot == 0, "부지 겹침 %d" % bad_lot)
	check(bad_road == 0, "부지가 길·인도 위 %d" % bad_road)


func _determinism() -> void:
	var d := CityDefs.get_def("이스탄불")
	var a = CityGen.new().generate(d)
	var b = CityGen.new().generate(d)
	check(a.signature() == b.signature(), "같은 정의 → 같은 도시")
	var c = CityGen.new().generate(CityDefs.get_def("맨체스터", "잉글랜드"))
	check(a.signature() != c.signature(), "다른 도시 → 다른 배치")
	var m1: Array = CityDefs.get_def("런던", "잉글랜드").avenues
	var m2: Array = CityDefs.get_def("런던", "잉글랜드").avenues
	check(m1 == m2, "자동 정의 결정성")


func _identity() -> void:
	## 모든 도시 정의에 정체성 항목이 다 있다 (손 정의 + 자동 정의 전부)
	for c in CityDefs.HAND:
		check(
			CityDefs.missing(CityDefs.HAND[c]).is_empty(),
			"%s 정체성 %s" % [c, CityDefs.missing(CityDefs.HAND[c])]
		)
	var n := 0
	for country in WorldDB.COUNTRIES:
		for c in country.cities:
			var m := CityDefs.missing(CityDefs.get_def(c, country.name))
			check(m.is_empty(), "%s 정체성 빠짐 %s" % [c, m])
			n += 1
	check(n > 100, "자동 정의 도시 %d개" % n)


static func differ(a: Dictionary, b: Dictionary) -> Array:
	## 두 도시가 갈리는 축 (지표 차가 기준을 넘는 것). 실루엣 축만 센다 (색은 안 셈)
	var out := []
	if absf(a.four_way - b.four_way) > 0.12:
		out.append("교차로 형태")
	if absf(a.bend - b.bend) > 3.0 or absf(a.orient - b.orient) > 0.15:
		out.append("길 굽음·방향")
	if (
		maxf(a.h_mean, b.h_mean) / maxf(minf(a.h_mean, b.h_mean), 0.1) > 1.35
		or absf(a.h_p90 - b.h_p90) > 8.0
	):
		out.append("건물 높이")
	if absf(a.relief - b.relief) > 15.0:
		out.append("언덕")
	if absf(a.water - b.water) > 0.05:
		out.append("물")
	if absf(a.alley - b.alley) > 0.06 or absf(a.dead - b.dead) > 0.08:
		out.append("골목·블록")
	return out


func _difference() -> void:
	## 기준 도시(이스탄불)와 비교 도시(맨체스터)는 실루엣 축 4개 이상에서 갈린다. 지도 PNG 도 남긴다
	var ist = CityGen.new().generate(CityDefs.get_def("이스탄불"))
	var man = CityGen.new().generate(CityDefs.get_def("맨체스터"))
	var mi: Dictionary = ist.metrics()
	var mm: Dictionary = man.metrics()
	var axes := differ(mi, mm)
	print("  이스탄불 %s" % _fmt(mi))
	print("  맨체스터 %s" % _fmt(mm))
	print("  갈리는 축 %d: %s" % [axes.size(), ", ".join(axes)])
	check(axes.size() >= 4, "이스탄불 vs 맨체스터 실루엣 차이 (%d축)" % axes.size())
	check(mi.bend > mm.bend * 2.0, "이스탄불 길은 굽고 맨체스터는 거의 반듯 (%.1f / %.1f도)" % [mi.bend, mm.bend])
	check(mi.orient > mm.orient + 0.2, "이스탄불은 동네마다 길 방향이 제각각 (%.2f / %.2f)" % [mi.orient, mm.orient])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/shots"))
	ist.debug_map("res://.godot/shots/map_istanbul.png")
	man.debug_map("res://.godot/shots/map_manchester.png")
	# 손 정의 도시 전부: 길이 이어지고 랜드마크까지 가고, 서로 실루엣 3축 이상 다르다. 지도 PNG
	var gens := {"이스탄불": ist, "맨체스터": man}
	var ms := {"이스탄불": mi, "맨체스터": mm}
	for c in CityDefs.HAND:
		if gens.has(c):
			continue
		var t0 := Time.get_ticks_msec()
		var g = CityGen.new().generate(CityDefs.get_def(c))
		ms[c] = g.metrics()
		gens[c] = g
		print("  %s %s  (%d ms, 건물 %d)" % [c, _fmt(ms[c]), Time.get_ticks_msec() - t0, g.lots.size()])
		_graph(g, c)
		check(g.lots.size() > 5000, "%s 건물 충분 (%d)" % [c, g.lots.size()])
		g.debug_map("res://.godot/shots/map_%s.png" % CityDefs.HAND[c].get("map", c))
	var names: Array = ms.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var ax := differ(ms[names[i]], ms[names[j]])
			check(ax.size() >= 3, "%s vs %s 실루엣 %d축 (%s)" % [names[i], names[j], ax.size(), ", ".join(ax)])


static func _fmt(m: Dictionary) -> String:
	var parts := []
	for k in m:
		parts.append("%s %.2f" % [k, m[k]])
	return " ".join(parts)


func _transit(g) -> void:
	## 페리가 해협 양쪽을 잇고, 페리를 타면 길로만 가는 것보다 짧거나 같다
	check(g.ferries.size() >= 3, "페리 항로 %d개" % g.ferries.size())
	for f in g.ferries:
		var a: Vector2 = g.nodes[f.a]
		var b: Vector2 = g.nodes[f.b]
		check(g.is_water(a.lerp(b, 0.5)), "페리가 물을 건넘")
		var by_ferry: float = g.path_length(a, b, true)
		check(by_ferry <= g.path_length(a, b) + 0.1, "페리가 더 짧거나 같음")
	var bridges: Array = g.roads.filter(func(r): return r.bridge)
	check(bridges.size() >= 2, "다리 %d개" % bridges.size())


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
	var looks := {}  # 지형·길·스카이라인 조합
	var ms := []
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
			var idn: Dictionary = g.def.identity
			looks["%s/%s/%d" % [idn.terrain, idn.roads, roundi(idn.height_mul * 2)]] = true
			ms.append(g.metrics())
	# 자동 도시들도 서로 갈린다: 생김새 조합이 다양하고, 대부분의 쌍이 실루엣 2축 이상에서 다르다
	var pairs := 0
	var apart := 0
	for i in ms.size():
		for j in range(i + 1, ms.size()):
			pairs += 1
			if differ(ms[i], ms[j]).size() >= 2:
				apart += 1
	print(
		(
			"  all cities: %d개, %d ms, 생김새 조합 %d, 2축 이상 다른 쌍 %d%%"
			% [seen.size(), Time.get_ticks_msec() - t0, looks.size(), apart * 100 / maxi(pairs, 1)]
		)
	)
	check(looks.size() >= 12, "자동 도시 생김새 조합 %d" % looks.size())
	check(apart * 100 >= pairs * 60, "자동 도시 쌍 60%% 이상이 2축 이상 다름 (%d/%d)" % [apart, pairs])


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
	check(s.gen_ms < 2500, "생성 2.5초 이내 (%.0f)" % s.gen_ms)
	check(s.build_ms < 6000, "도시 로드 6초 이내 (%.0f)" % s.build_ms)
	check(s.chunk_ms_max < 80, "청크 하나 80ms 이내 (%.1f)" % s.chunk_ms_max)
	# 이스탄불(3km) 기준. 드로우콜은 타일 수만큼이라 인스턴스 수보다 덜 민감
	check(s.instances_far < 300000, "원경 인스턴스 상한 (%d)" % s.instances_far)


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
	# 신호: 한 교차로에서 두 위상이 동시에 초록이 아니다
	var n: int = tr.lights.keys()[0]
	for s in 60:
		tr.t = s * 0.5
		check(not (tr.light(n, 0) == 0 and tr.light(n, 1) == 0), "신호 충돌")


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
	main.player.position = Vector3(l.c.x, 1, l.c.y)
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


func _life(main: Node3D, city) -> void:
	var tr = city.traffic
	# 교차로 양보: 교차로 안에 옆 방향 차가 돌고 있으면 기다린다
	var node: int = tr.lights.keys()[0]
	var ins := []
	for l in tr.lanes.size():
		if tr.lanes[l].n1 == node:
			ins.append(l)
	var a: int = ins[0]
	var b: int = -1
	for l in ins:
		if tr.lanes[l].phase != tr.lanes[a].phase:
			b = l
	check(b >= 0, "교차로에 두 방향 차선")
	var me := {"lane": a, "next": tr.out_lanes[node][0]}
	var other := {"lane": b, "next": tr.out_lanes[node][0]}
	tr.busy[node] = [other]
	check(tr._must_yield(me, tr.lanes[a]), "옆 방향 차가 교차로 안이면 양보")
	tr.busy[node] = []
	check(not tr._must_yield(me, tr.lanes[a]), "교차로가 비면 진입")
	# 행인 횡단: 신호 있는 교차로 앞에서 건너기 시작 → 차 신호가 빨강일 때만 길 위로
	var life = city.CityLife
	var w: Dictionary = city.walkers[0]
	var road := -1
	for k in city.gen.roads.size():
		var r: Dictionary = city.gen.roads[k]
		if r.cars and not r.bridge and tr.has_light(r.n1) and r.len > 30:
			road = k
			break
	w.road = road
	w.fwd = true
	life._side(city, w, city.gen.roads[road].rh + 1.0)
	w.p = w.b
	var started := false
	for i in 40:  # 확률이라 몇 번 굴린다
		w.cross = {}
		if life._start_cross(city, w):
			started = true
			break
	check(started, "행인이 횡단보도에서 건너기 시작")
	var v: int = tr.phase_of(w.cross.node, city.gen.roads[road].dir)
	tr.t = 0.0
	while tr.light(w.cross.node, v) == 2:
		tr.t += 1.0
	w.node.visible = true
	life.step(city, 0.1, city.player_pos())
	check(not w.cross.go, "차 신호 초록이면 행인은 기다림")
	while tr.light(w.cross.node, v) != 2:
		tr.t += 1.0
	city.hour = 12.0
	main.player.position = w.p + Vector3(30, 1, 0)
	life.step(city, 0.1, city.player_pos())
	check(w.cross.is_empty() or w.cross.go, "차 신호 빨강이면 건넘")
	# 감독 알아보기: 명성이 높으면 가까이 간 행인이 멈춰서 말을 건다
	var got := []
	city.recognized.connect(func(info): got.append(info))
	city.fame = 1.0
	var w2: Dictionary = city.walkers[1]
	w2.checked = false
	w2.seen = 0.0
	w2.node.visible = true
	main.player.position = w2.p + Vector3(1.5, 1, 0)
	life._recognize(city, w2, city.player_pos(), 0.1)
	check(got.size() == 1 and w2.has("bubble"), "시민이 감독을 알아봄")
	city.fame = 0.0
	var w3: Dictionary = city.walkers[2]
	w3.checked = false
	main.player.position = w3.p + Vector3(1.5, 1, 0)
	life._recognize(city, w3, city.player_pos(), 0.1)
	check(got.size() == 1, "명성 0이면 못 알아봄")
