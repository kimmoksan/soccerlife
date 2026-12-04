extends Node3D
## NPC 교통: 길 그래프 → 차선 그래프(방향 있는 간선), 신호등, 시간대별 차량 수.
## 플레이어 근처(SIM_R)에서만 차를 굴리고, 멀어지면 회수해 다른 곳에 다시 낸다.
## 차는 차선을 따라가고, 교차로에서는 베지어 곡선으로 돈다. 앞차·빨간불·플레이어 앞에서 선다.
## 교차로 양보: 교차로 안에 이미 도는 차가 있으면, 옆 방향 차와 마주 오는 차를 가로지르는(우측통행 좌회전) 차는 기다린다.
## 횡단보도를 건너는 행인 앞에서도 선다.
## 신호 위상: 교차로마다 가장 넓은 길 방향이 축. 축과 45도 안쪽으로 들어오는 차 = 위상 0, 나머지 = 위상 1.
## shortcut: 끼어들기·차선 변경 없음

const CAR_COLORS := ["e8505b", "3fa7d6", "f5f5f0", "38404f", "9aa3ad", "59c3a5", "f2a541", "2b3a67"]
const TAXI := "f6d55c"
const MAX_CARS := 70
const SIM_R := 260.0
const CYCLE := 30.0  # 신호 주기: 위상 0 초록 12 · 노랑 3 · 위상 1 초록 12 · 노랑 3
const ACCEL := 3.0
const BRAKE := 7.0

var city: Node3D
var gen: RefCounted
var lanes: Array = []  # {n0, n1, p0, p1, dir, len, phase(n1 에 들어갈 때 위상), limit}
var out_lanes: Array = []  # 노드 → [lane id]
var lights := {}  # 신호 있는 노드 → 위상 오프셋
var axis := {}  # 신호 있는 노드 → 위상 0 방향
var chunk_lanes := {}
var cars: Array = []  # {body, lane, s, speed, len, turn, next, u, tlen, c}
var pool: Array = []
var lane_cars := {}  # lane → [car]
var busy := {}  # 교차로 노드 → 지금 그 안을 도는 차들
var left := false  # 좌측통행
var t := 0.0
var _tick := 0.0
var _heads: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()


func setup(c: Node3D) -> void:
	city = c
	gen = c.gen
	name = "Traffic"
	_rng.seed = c.def.seed + 1
	left = c.def.get("drive_left", c.CityDefs.country_of(c.def).drive_left)
	out_lanes.resize(gen.nodes.size())
	for i in out_lanes.size():
		out_lanes[i] = []
	var deg := PackedInt32Array()
	deg.resize(gen.nodes.size())
	var wide := {}  # 노드 → 가장 넓은 차도 간선
	var avenue := {}
	var main_net := _largest_car_net()  # 차가 못 빠져나오는 외딴 길(보행 구역에 갇힌 길)은 뺀다
	for k in gen.roads.size():
		var r: Dictionary = gen.roads[k]
		if not r.cars or not main_net.has(r.n0):
			continue
		for n in [r.n0, r.n1]:
			deg[n] += 1
			if not wide.has(n) or gen.roads[wide[n]].rh < r.rh:
				wide[n] = k
			if r.kind == "avenue":
				avenue[n] = true
	for n in gen.nodes.size():
		if deg[n] >= 3 and (deg[n] >= 4 or avenue.has(n)) and not _light_near(n):
			lights[n] = float(hash(n) % 30)
			axis[n] = gen.roads[wide[n]].dir
	for r in gen.roads:
		if not r.cars or not main_net.has(r.n0):
			continue
		for d in [[r.n0, r.n1], [r.n1, r.n0]]:
			var a: Vector2 = gen.nodes[d[0]]
			var b: Vector2 = gen.nodes[d[1]]
			var dir := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
			var right := Vector3(-dir.z, 0, dir.x) * (-1.0 if left else 1.0)
			var off: float = r.rh * 0.4
			var ia: float = _inset(d[0], deg)
			var ib: float = _inset(d[1], deg)
			if ia + ib > r.len * 0.8:  # 짧은 길: 비율로 줄임
				var k: float = r.len * 0.8 / (ia + ib)
				ia *= k
				ib *= k
			var p0 := Vector3(a.x, 0, a.y) + dir * ia + right * off
			var p1 := Vector3(b.x, 0, b.y) - dir * ib + right * off
			var id := lanes.size()
			lanes.append(
				{
					"n0": d[0],
					"n1": d[1],
					"p0": p0,
					"p1": p1,
					"dir": dir,
					"len": p0.distance_to(p1),
					"phase": phase_of(d[1], Vector2(dir.x, dir.z)),
					"limit": gen.speed_limit(r) / 3.6
				}
			)
			out_lanes[d[0]].append(id)
			var key: Vector2i = gen.chunk_of(Vector2((p0.x + p1.x) / 2, (p0.z + p1.z) / 2))
			if not chunk_lanes.has(key):
				chunk_lanes[key] = []
			chunk_lanes[key].append(id)
	_heads = MultiMeshInstance3D.new()
	_heads.multimesh = MultiMesh.new()
	_heads.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_heads.multimesh.use_colors = true
	_heads.multimesh.mesh = c.unit
	_heads.material_override = c.inst_mat(true)
	add_child(_heads)


func _light_near(n: int) -> bool:
	## 30m 안에 이미 신호등 교차로가 있으면 또 달지 않는다 (붙어 있는 교차로에 기둥이 몰리지 않게)
	for e in gen.node_edges[n]:
		var r: Dictionary = gen.roads[e]
		var o: int = r.n1 if r.n0 == n else r.n0
		if r.len < 30.0 and lights.has(o):
			return true
	return false


func _largest_car_net() -> Dictionary:
	## 차 다니는 길로 이어진 교차로 묶음 중 가장 큰 것 (노드 → true)
	var adj := {}
	for r in gen.roads:
		if r.cars:
			adj.get_or_add(r.n0, []).append(r.n1)
			adj.get_or_add(r.n1, []).append(r.n0)
	var best := {}
	var seen := {}
	for n in adj:
		if seen.has(n):
			continue
		var comp := {n: true}
		var stack := [n]
		seen[n] = true
		while not stack.is_empty():
			for m in adj[stack.pop_back()]:
				if not seen.has(m):
					seen[m] = true
					comp[m] = true
					stack.append(m)
		if comp.size() > best.size():
			best = comp
	return best


func _inset(n: int, deg: PackedInt32Array) -> float:
	## 교차로(세 갈래 이상)는 교차로 밖에서 차선이 끝나고 곡선으로 돈다. 두 갈래(굽은 곳)는 거의 이어짐
	return gen.node_r[n] + 1.0 if deg[n] >= 3 else 0.3


func has_light(n: int) -> bool:
	return lights.has(n)


func phase_of(n: int, dir: Vector2) -> int:
	## 교차로 n 에 dir 방향으로 들어가는 차의 신호 위상
	if not axis.has(n):
		return 0
	return 0 if absf(dir.normalized().dot(axis[n])) > 0.7071 else 1


func light(n: int, phase: int) -> int:
	## 0 초록 · 1 노랑 · 2 빨강
	if not lights.has(n):
		return 0
	var ph := fmod(t + lights[n], CYCLE)
	if phase == 1:
		ph = fmod(ph + CYCLE / 2, CYCLE)
	return 0 if ph < 12.0 else (1 if ph < 15.0 else 2)


func density() -> float:
	return city.TRAFFIC_CURVE[int(city.hour) % 24] * (1.4 if city.matchday else 1.0)


func _physics_process(delta: float) -> void:
	t += delta
	var p: Vector3 = city.player_pos()
	_tick += delta
	if _tick > 0.5:
		_tick = 0.0
		_manage(p)
		_draw_lights(p)
	var obstacles: Array = [city.car.position if city.driving else p]
	obstacles.append_array(city.CityLife.crossing_points(city))
	for car in cars:
		_drive(car, delta, obstacles)


func _manage(p: Vector3) -> void:
	for i in range(cars.size() - 1, -1, -1):
		var car: Dictionary = cars[i]
		if car.pp.distance_to(p) > SIM_R + 40:
			_remove(i)
	var want := int(MAX_CARS * density())
	var tries := 0
	while cars.size() < want and tries < 20:
		tries += 1
		var off := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(40.0, SIM_R)
		var key: Vector2i = gen.chunk_of(Vector2(p.x, p.z) + off)
		var ls: Array = chunk_lanes.get(key, [])
		if city.matchday and _rng.randf() < 0.5:  # 경기 날: 경기장 주변 혼잡
			var st: Vector3 = _stadium()
			key = gen.chunk_of(
				(
					Vector2(st.x, st.z)
					+ Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0, 180)
				)
			)
			if Vector2(st.x, st.z).distance_to(Vector2(p.x, p.z)) < SIM_R:
				ls = chunk_lanes.get(key, ls)
		if ls.is_empty():
			continue
		var lane: int = ls[_rng.randi() % ls.size()]
		var s := _rng.randf_range(0, lanes[lane].len)
		var pos: Vector3 = lanes[lane].p0 + lanes[lane].dir * s
		if pos.distance_to(p) < (25.0 if cars.is_empty() else 50.0) or not _free(lane, s, 10.0):
			continue
		_spawn(lane, s)


func _stadium() -> Vector3:
	for pl in city.main.PLACES:
		if pl.id == "stadium":
			return pl.pos
	return Vector3.ZERO


func _free(lane: int, s: float, gap: float) -> bool:
	for c in lane_cars.get(lane, []):
		if absf(c.s - s) < gap:
			return false
	return true


func _spawn(lane: int, s: float) -> void:
	var body: AnimatableBody3D = pool.pop_back() if not pool.is_empty() else _make_car()
	var taxi := _rng.randf() < 0.12
	var col := Color(TAXI if taxi else CAR_COLORS[_rng.randi() % CAR_COLORS.size()])
	body.get_child(0).material_override = city.mat(col)
	body.get_child(1).material_override = city.mat(col.lightened(0.25))
	body.visible = true
	body.process_mode = Node.PROCESS_MODE_INHERIT
	var car := {
		"body": body,
		"lane": lane,
		"s": s,
		"speed": lanes[lane].limit * 0.6,
		"len": 4.4,
		"turn": false,
		"next": -1,
		"u": 0.0,
		"tlen": 1.0,
		"taxi": taxi,
		"pp": Vector3.ZERO,
		"dir": Vector3.FORWARD
	}
	cars.append(car)
	_lane_add(lane, car)
	_place(car)


func _make_car() -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.add_to_group("npc_car")
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.7, 4.2)
	b.mesh = bm
	b.position.y = 0.55
	body.add_child(b)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.6, 0.55, 2.2)
	cab.mesh = cm
	cab.position = Vector3(0, 1.15, 0.2)
	body.add_child(cab)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.8, 1.3, 4.2)
	cs.shape = sh
	cs.position.y = 0.75
	body.add_child(cs)
	add_child(body)
	return body


func _remove(i: int) -> void:
	var car: Dictionary = cars[i]
	_lane_del(car.lane, car)
	if car.turn:
		_lane_del(car.next, car)
		busy.get(lanes[car.lane].n1, []).erase(car)
	car.body.visible = false
	car.body.process_mode = Node.PROCESS_MODE_DISABLED
	car.body.position = Vector3(0, -50, 0)
	pool.append(car.body)
	cars.remove_at(i)


func _lane_add(l: int, car: Dictionary) -> void:
	if not lane_cars.has(l):
		lane_cars[l] = []
	lane_cars[l].append(car)


func _lane_del(l: int, car: Dictionary) -> void:
	if lane_cars.has(l):
		lane_cars[l].erase(car)


func _pick_next(lane: int) -> int:
	var ln: Dictionary = lanes[lane]
	var opts: Array = out_lanes[ln.n1].filter(func(o): return lanes[o].n1 != ln.n0)  # 유턴 금지
	if opts.is_empty():
		opts = out_lanes[ln.n1]
	if opts.is_empty():
		return -1
	# 직진을 조금 더 자주
	for o in opts:
		if lanes[o].dir.dot(ln.dir) > 0.9 and _rng.randf() < 0.5:
			return o
	return opts[_rng.randi() % opts.size()]


func _drive(car: Dictionary, delta: float, obstacles: Array) -> void:
	var ln: Dictionary = lanes[car.lane]
	var limit: float = ln.limit
	var gap := 999.0
	if not car.turn:
		# 앞차
		for o in lane_cars.get(car.lane, []):
			if o != car and o.s > car.s:
				gap = minf(gap, o.s - car.s - o.len)
		var to_end: float = ln.len - car.s
		if car.next < 0 and to_end < 25.0:
			car.next = _pick_next(car.lane)
		# 신호: 빨강이면 정지선에서, 노랑이면 멈출 수 있을 때만
		var st := light(ln.n1, ln.phase)
		if st == 2 or (st == 1 and to_end > 8.0):
			gap = minf(gap, to_end - 0.5)
		if car.next >= 0:  # 다음 차선 입구가 막혔으면 대기
			for o in lane_cars.get(car.next, []):
				if o != car and o.s < 6.0:
					gap = minf(gap, to_end + o.s - o.len)
			if to_end < 8.0 and _must_yield(car, ln):  # 교차로 안 차에게 양보
				gap = minf(gap, to_end - 0.5)
	var pos: Vector3 = car.pp
	var fwd: Vector3 = car.dir
	for ob in obstacles:  # 플레이어(걷거나 운전 중) 앞에서 멈춤
		var d: Vector3 = ob - pos
		d.y = 0
		var ahead := d.dot(fwd)
		if ahead > 0 and ahead < 12.0 and absf(d.cross(fwd).y) < 1.8:
			gap = minf(gap, ahead - 3.5)
	var want := clampf((gap - 2.0) * 1.2, 0.0, limit)
	car.speed = move_toward(car.speed, want, (ACCEL if want > car.speed else BRAKE) * delta)
	var step: float = car.speed * delta
	if car.turn:
		car.u += step / car.tlen
		if car.u >= 1.0:
			car.turn = false
			busy.get(ln.n1, []).erase(car)
			_lane_del(car.lane, car)
			car.lane = car.next
			car.next = -1
			car.s = (car.u - 1.0) * car.tlen
	else:
		car.s += step
		if car.s >= ln.len:
			if car.next < 0:
				car.next = _pick_next(car.lane)
			if car.next < 0:
				car.s = ln.len
				car.speed = 0
			else:
				car.turn = true
				car.u = 0.0
				busy.get_or_add(ln.n1, []).append(car)
				var nx: Dictionary = lanes[car.next]
				car.tlen = maxf(ln.p1.distance_to(nx.p0) * 1.15, 1.0)
				_lane_add(car.next, car)
				car.s = -car.tlen  # 다음 차선 기준으로는 아직 입구 전
	_place(car)


func _place(car: Dictionary) -> void:
	var ln: Dictionary = lanes[car.lane]
	var pos: Vector3
	var dir: Vector3
	if car.turn:
		var nx: Dictionary = lanes[car.next]
		var a: Vector3 = ln.p1
		var b: Vector3 = nx.p0
		var ctrl := (a + b) / 2
		if absf(ln.dir.dot(nx.dir)) < 0.97:  # 꺾을 때: 두 차선 직선이 만나는 점
			var x: Variant = Geometry2D.line_intersects_line(Vector2(a.x, a.z), Vector2(ln.dir.x, ln.dir.z), Vector2(b.x, b.z), Vector2(nx.dir.x, nx.dir.z))
			if x != null and Vector2(a.x, a.z).distance_to(x) < a.distance_to(b) * 2.0 + 2.0:
				ctrl = Vector3(x.x, (a.y + b.y) / 2, x.y)
		var u: float = car.u
		pos = a.lerp(ctrl, u).lerp(ctrl.lerp(b, u), u)
		dir = (ctrl - a).lerp(b - ctrl, u)
	else:
		pos = ln.p0 + ln.dir * car.s
		dir = ln.p1 - ln.p0
	if dir.length() < 0.01:
		dir = ln.dir
	pos = city.ground(pos)  # 언덕·다리 높이
	car.pp = pos
	car.dir = Vector3(dir.x, 0, dir.z).normalized()
	# 앞뒤 높이차로 기울기
	var ahead: Vector3 = city.ground(pos + car.dir * 2.0)
	var d3 := Vector3(car.dir.x * 2.0, ahead.y - pos.y, car.dir.z * 2.0)
	car.body.global_transform = Transform3D(Basis.looking_at(d3.normalized()), pos)


func _crosses(lane: int, next: int) -> bool:
	## 마주 오는 차선을 가로지르는 회전 (우측통행 좌회전 / 좌측통행 우회전)
	if next < 0:
		return false
	var y: float = lanes[lane].dir.cross(lanes[next].dir).y
	return (y > 0.5) != left


func _must_yield(car: Dictionary, ln: Dictionary) -> bool:
	for o in busy.get(ln.n1, []):
		if o == car:
			continue
		var ol: Dictionary = lanes[o.lane]
		if ol.phase != ln.phase:  # 옆 방향에서 들어온 차
			return true
		if ol.dir.dot(ln.dir) < -0.9 and (_crosses(car.lane, car.next) or _crosses(o.lane, o.next)):
			return true  # 마주 오는 차와 길이 엇갈림
	return false


func _draw_lights(p: Vector3) -> void:
	## 근처 신호등만 (기둥 + 두 방향 등). 0.5초마다 다시 그린다
	var b = city.Batch.new()
	var cols := [city._c(Color("3fdc6a")), city._c(Color("f2c14e")), city._c(Color("e8505b"))]
	var pole_c: Color = city._c(Color("4b5260"))
	var side := -1.0 if left else 1.0
	for n in lights:
		var np: Vector2 = gen.nodes[n]
		if np.distance_to(Vector2(p.x, p.z)) > 150:
			continue
		for e in gen.node_edges[n]:  # 들어오는 길마다 그 길 오른쪽 모퉁이에 기둥 + 등
			var r: Dictionary = gen.roads[e]
			if not r.cars:
				continue
			var out: Vector2 = r.dir if r.n0 == n else -r.dir  # 교차로에서 나가는 방향
			var into := -out
			var q: Vector2 = np + out * (gen.node_r[n] + 1.0) + Vector2(-into.y, into.x) * side * (r.rh + 0.8)
			var corner: Vector3 = city.ground(Vector3(q.x, 0, q.y))
			var yaw := atan2(out.x, out.y)
			b.box(corner + Vector3(0, 1.9, 0), Vector3(0.18, 3.8, 0.18), pole_c)
			b.box(corner + Vector3(0, 3.6, 0), Vector3(0.45, 0.45, 0.3), cols[light(n, phase_of(n, into))], yaw)
	var mm := _heads.multimesh
	mm.instance_count = b.n
	if b.n > 0:
		mm.buffer = b.buf


func lane_graph_reachable() -> int:
	## 테스트용: 첫 차선에서 갈 수 있는 차선 수 (전부면 강하게 연결됨)
	if lanes.is_empty():
		return 0
	var seen := {0: true}
	var stack := [0]
	while not stack.is_empty():
		var l: int = stack.pop_back()
		for o in out_lanes[lanes[l].n1]:
			if not seen.has(o):
				seen[o] = true
				stack.append(o)
	return seen.size()
