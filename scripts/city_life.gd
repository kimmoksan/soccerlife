extends RefCounted
## 도시의 움직이는 것들: 행인(시간대별 수, 횡단보도 건너기, 감독 알아보기), 페리·트램 왕복.

const HAIRS := ["2b2018", "5a3a22", "d9b25a", "1a1a1a", "8a5a3c"]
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
const MAX_WALKERS := 60
const WALKER_VIEW := 80.0
const BUSY := ["oldtown", "shop", "downtown"]  # 사람이 몰리는 구역 (행인을 여기 더 많이 둔다)
const CROSS_P := 0.5  # 길 끝에서 건너편으로 건널 확률
const RECOGNIZE_R := 5.0
const SHOUTS := ["감독님!", "어제 경기 봤어요!", "사인해 주세요!", "이번 시즌 기대해요!", "힘내세요 감독님!"]


static func init(c: Node3D) -> void:
	var clothes: Array = c.ident.clothing
	for i in MAX_WALKERS:
		var node: Node3D = c.main._make_chibi(
			c, Vector3.ZERO, Color(clothes[i % clothes.size()]), Color(HAIRS[i % HAIRS.size()])
		)
		for g in node.find_children("*", "GeometryInstance3D", true, false):
			g.visibility_range_end = WALKER_VIEW  # 멀리 있는 행인은 안 그린다 (한 명이 메시 7개라 드로우콜이 큼)
		var w := {
			"node": node,
			"p": Vector3.ZERO,
			"a": Vector3.ZERO,
			"b": Vector3.ZERO,
			"fwd": true,
			"speed": c.rng.randf_range(1.0, 1.6),
			"phase": c.rng.randf() * TAU,
			"down": 0.0,
			"road": -1,
			"o": 0.0,
			"cross": {},
			"seen": 0.0
		}
		c.walkers.append(w)
		_place(c, w, c.player_pos(), 0.0)


static func _place(c: Node3D, w: Dictionary, p: Vector3, min_d: float) -> void:
	## 근처 인도 아무 곳에 다시 배치 (멀어진 행인 재활용)
	var gen = c.gen
	for tries in 12:
		var off: Vector2 = Vector2.from_angle(c.rng.randf() * TAU) * c.rng.randf_range(min_d, 90.0)
		var rs: Array = gen.chunk_roads.get(gen.chunk_of(Vector2(p.x, p.z) + off), [])
		if rs.is_empty():
			continue
		var k: int = rs[c.rng.randi() % rs.size()]
		var r: Dictionary = gen.roads[k]
		if r.len < 14 or r.bridge:
			continue
		if not gen.district((r.p0 + r.p1) / 2).zone in BUSY and c.rng.randf() < 0.6:
			continue  # 주택가·공장가는 한산하게
		var o: float = (r.rh + r.sw * 0.6) * (1 if c.rng.randf() < 0.5 else -1)
		if r.kind == "alley":
			o *= 0.3
		var start: Vector3 = c.pt(r, c.rng.randf_range(_cut(c, r, r.n0), r.len - _cut(c, r, r.n1)), o)
		if start.distance_to(p) < min_d or c.reserved_at(start, 0.5):
			continue
		w.road = k
		_side(c, w, o)
		w.p = c.ground(start)
		w.cross = {}
		w.checked = false
		_show(c, w)
		return


static func _side(c: Node3D, w: Dictionary, o: float) -> void:
	## 길 한쪽 인도 끝에서 끝까지
	var r: Dictionary = c.gen.roads[w.road]
	w.o = o
	w.a = c.pt(r, _cut(c, r, r.n0), o)
	w.b = c.pt(r, r.len - _cut(c, r, r.n1), o)


static func _cut(c: Node3D, r: Dictionary, n: int) -> float:
	## 인도 끝 (교차로 모퉁이 앞). 길이 짧으면 가운데 근처까지
	return minf(c.gen.node_r[n] + r.sw + 1.0, r.len * 0.4)


static func _show(c: Node3D, w: Dictionary) -> void:
	var n: Node3D = w.node
	n.position = w.p


static func step(c: Node3D, delta: float, p: Vector3) -> void:
	## p: 플레이어
	var want := int(MAX_WALKERS * WALK_CURVE[int(c.hour) % 24])
	for i in c.walkers.size():
		var w: Dictionary = c.walkers[i]
		var n: Node3D = w.node
		n.visible = i < want and c.interior == null
		if not n.visible:
			continue
		if w.down > 0:  # 차에 치여 넘어진 상태
			w.down -= delta
			if w.down <= 0:
				n.rotation.x = 0
			continue
		var wp: Vector3 = w.p
		if Vector2(wp.x, wp.z).distance_to(Vector2(p.x, p.z)) > 140:
			_place(c, w, p, 70.0)
			continue
		if _recognize(c, w, p, delta):
			continue
		var to: Vector3 = w.b if w.fwd else w.a
		if not w.cross.is_empty():
			if not w.cross.go:  # 차 신호가 빨강일 때만 건넌다
				if c.traffic.light(w.cross.node, c.traffic.phase_of(w.cross.node, c.gen.roads[w.road].dir)) != 2:
					continue
				w.cross.go = true
			to = w.cross.to
		var d := to - wp
		d.y = 0
		if d.length() < 0.2:
			if not w.cross.is_empty():  # 건너편 도착 → 반대쪽 인도로 되돌아 걷기
				_side(c, w, w.cross.o)
				w.fwd = not w.fwd
				w.cross = {}
			elif not _start_cross(c, w):
				w.fwd = not w.fwd
			continue
		var np: Vector3 = wp + d.normalized() * w.speed * delta
		w.phase += delta * w.speed * 6.0
		np.y = c.surface_y(Vector2(np.x, np.z))
		w.p = np
		n.position = np + Vector3(0, absf(sin(w.phase)) * 0.07, 0)  # 통통 걷기
		n.rotation.y = atan2(-d.x, -d.z)


static func _start_cross(c: Node3D, w: Dictionary) -> bool:
	## 인도 끝(교차로 앞)에서 가끔 횡단보도로 길을 건넌다. 신호 있는 교차로만
	var r: Dictionary = c.gen.roads[w.road]
	var node: int = r.n1 if w.fwd else r.n0
	if not r.cars or not c.traffic.has_light(node) or c.rng.randf() > CROSS_P:
		return false
	var wp: Vector3 = w.p
	var t: float = (Vector2(wp.x, wp.z) - r.p0).dot(r.dir)
	w.cross = {"node": node, "o": -w.o, "to": c.ground(c.pt(r, t, -w.o)), "go": false}
	return true


static func crossing_points(c: Node3D) -> Array:
	## 지금 길 위를 건너는 행인 → 차가 앞에서 멈춘다
	var out := []
	for w in c.walkers:
		if w.node.visible and not w.cross.is_empty() and w.cross.go:
			out.append(w.p)
	return out


static func _recognize(c: Node3D, w: Dictionary, p: Vector3, delta: float) -> bool:
	## 감독을 알아본 행인: 멈춰서 쳐다보고 한마디 (명성이 높을수록 자주). recognized 신호 → 평판·이벤트 훅
	if w.seen > 0:
		w.seen -= delta
		var d: Vector3 = p - w.node.position
		w.node.rotation.y = atan2(-d.x, -d.z)
		if w.seen <= 0 and w.has("bubble"):
			w.bubble.queue_free()
			w.erase("bubble")
		return w.seen > 2.0  # 처음 2초만 멈춰 선다
	if c.driving or Vector2(w.p.x, w.p.z).distance_to(Vector2(p.x, p.z)) > RECOGNIZE_R:
		return false
	if w.get("checked", false):
		return false
	w.checked = true  # 한 번 지나칠 때 한 번만 굴린다 (다시 배치되면 초기화)
	if c.rng.randf() > fame(c):
		return false
	w.seen = 5.0
	var shout: String = SHOUTS[c.rng.randi() % SHOUTS.size()]
	var l := Label3D.new()
	l.text = shout
	l.font = c.main.font
	l.font_size = 48
	l.pixel_size = 0.006
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.3, 0)
	w.node.add_child(l)
	w.bubble = l
	c.recognized.emit({"text": shout})
	return true


static func fame(c: Node3D) -> float:
	## 알아볼 확률. city.fame(0~1)을 커리어가 넣어 주면 그걸 쓴다.
	## shortcut: 커리어에 명성 값이 아직 없어서, 안 넣으면 고용 중 0.35 · 무직 0.05
	if c.fame >= 0.0:
		return c.fame
	if c.main.get("career") and c.main.career.employed():
		return 0.35
	return 0.05


static func transit_step(c: Node3D, delta: float) -> void:
	## 페리·트램 왕복 (끝에서 잠깐 서고 돌아온다)
	for mv in c.movers:
		mv.t += mv.speed * delta
		var u: float = fmod(mv.t, 2.2)
		var k := clampf(u if u < 1.1 else 2.2 - u, 0.0, 1.0)
		var a: Vector3 = mv.a
		var b: Vector3 = mv.b
		var p: Vector3 = a.lerp(b, k)
		var dir := b - a
		if mv.has("path"):  # 트램: 굽은 큰길을 따라
			var q := _along(mv.path, k)
			p = Vector3(q[0].x, 0, q[0].y)
			dir = Vector3(q[1].x, 0, q[1].y)
		var n: Node3D = mv.node
		n.position = p if mv.boat else c.ground(p)
		dir *= 1.0 if u < 1.1 else -1.0
		n.rotation.y = atan2(-dir.x, -dir.z)


static func _along(path: PackedVector2Array, k: float) -> Array:
	## 꺾은선 위 비율 k 의 [점, 방향]
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var want := total * k
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if want <= seg or i == path.size() - 2:
			var d := (path[i + 1] - path[i]) / maxf(seg, 0.001)
			return [path[i] + d * minf(want, seg), d]
		want -= seg
	return [path[0], Vector2.UP]
