extends RefCounted
## 도시 배치 생성기 (노드 없음, 순수 데이터 → 헤드리스 테스트 가능). 같은 정의 → 같은 결과.
## 구조: 큰길(avenues)이 도시를 큰 블록(cell)으로 나누고, cell 마다 구역(district) 규칙대로
## 작은 길을 깐다. 길 = 그래프 간선(교차로 = 노드). 길 사이 블록 둘레에 건물 부지(lot).
## shortcut: 길은 축 정렬 직선만. 곡선·사선 길은 godot-road-generator 검토 후(OPENSOURCE.md 6장)

const CityDefs := preload("res://scripts/city_defs.gd")
const AVENUE_RH := 6.0  # 큰길 반폭 (편도 2차선)
const STREET_RH := 4.0
const CHUNK := 128.0

var def: Dictionary
var half: float
var rng := RandomNumberGenerator.new()
var lines_x: Array = []  # 큰길 x (도시 끝 포함)
var lines_z: Array = []
var cells: Array = []  # [i][j] → {rect, dist, kind: land|water|out, mx: [], mz: []}
var nodes := PackedVector2Array()
var node_ids := {}  # Vector2i → id
var node_rh := []  # id → Vector2(가로 길 최대 반폭, 세로 길 최대 반폭)
var roads: Array = []  # 간선: {v, c, a, b, rh, sw, cars, kind, n0, n1}
var blocks: Array = []  # {r: 안쪽 사각형, kind: lots|park|plaza|landmark|yard, zone}
var lots: Array = []  # {r, zone, h, floors, fh, front, wall, roof, roof_type, store, enter, seed}
var landmarks: Array = []  # {kind, name, r, h, color}
var water: Array[Rect2] = []
var reserved: Array[Rect2] = []
var astar := AStar3D.new()
var chunk_lots := {}  # Vector2i → Array[int]
var chunk_roads := {}
var chunk_blocks := {}
var chunk_marks := {}


func generate(d: Dictionary, reserve: Array[Rect2] = []) -> RefCounted:
	def = d
	reserved = reserve
	half = d.size / 2.0
	rng.seed = d.seed
	_lines()
	_cells()
	_roads()
	_blocks()
	_index()
	return self


func district(p: Vector2) -> Dictionary:
	var ds: Array = def.districts
	for dd in ds:
		if dd.has("rect") and dd.rect.has_point(p):
			return dd
	return ds[ds.size() - 1]


func speed_limit(road: Dictionary) -> float:
	return float(def.speed.avenue if road.kind == "avenue" else def.speed.street)


func chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))


func node_at(p: Vector2) -> int:
	return node_ids.get(Vector2i(roundi(p.x * 10), roundi(p.y * 10)), -1)


func nearest_node(p: Vector2) -> int:
	return astar.get_closest_point(Vector3(p.x, 0, p.y))


func path_length(a: Vector2, b: Vector2) -> float:
	## 길 따라 거리 (빠른 이동 시간·요금 계산용)
	var ids := astar.get_id_path(nearest_node(a), nearest_node(b))
	if ids.is_empty():
		return INF
	var total := a.distance_to(nodes[ids[0]]) + b.distance_to(nodes[ids[ids.size() - 1]])
	for k in ids.size() - 1:
		total += nodes[ids[k]].distance_to(nodes[ids[k + 1]])
	return total


func signature() -> int:
	## 결정성 테스트용 요약 해시
	var h := hash([nodes.size(), roads.size(), lots.size()])
	for i in range(0, lots.size(), 37):
		h = hash([h, lots[i].r, lots[i].h])
	return h


# ---------- 큰길 · cell ----------


func _lines() -> void:
	for pair in [[def.avenues_x, lines_x], [def.avenues_z, lines_z]]:
		var out: Array = pair[1]
		for v in pair[0]:
			if absf(v) < half - 50:
				out.append(float(v))
		if not out.has(0.0):
			out.append(0.0)
		out.append(-half)
		out.append(half)
		out.sort()


func _cells() -> void:
	for i in lines_x.size() - 1:
		var col := []
		for j in lines_z.size() - 1:
			var r := Rect2(
				lines_x[i], lines_z[j], lines_x[i + 1] - lines_x[i], lines_z[j + 1] - lines_z[j]
			)
			var c := r.get_center()
			var dd := district(c)
			var kind := "land"
			for w in def.water:
				if w.has_point(c):
					kind = "water"
			if (
				r.has_point(Vector2(1, 1))
				or r.has_point(Vector2(-1, -1))
				or r.has_point(Vector2(1, -1))
				or r.has_point(Vector2(-1, 1))
			):
				kind = "land"  # main.PLACES 가 원점 주변에 있다
			var street: float = dd.get("street", 70.0)
			for pr in def.parks:  # 공원은 통째로 (작은 길 없음). 광장은 블록 하나 크기라 길 유지
				if pr.has_point(c):
					street = 0.0
			for m in def.landmarks:  # 작은 길 간격보다 큰 랜드마크가 있으면 이 cell 은 작은 길 없음
				if r.has_point(m.pos) and maxf(m.size.x, m.size.z) > street - 14:
					street = 0.0
			col.append(
				{
					"r": r,
					"dist": dd,
					"kind": kind,
					"mx": _minor(r.position.x, r.end.x, street),
					"mz": _minor(r.position.y, r.end.y, street)
				}
			)
		cells.append(col)


func _minor(a: float, b: float, street: float) -> Array:
	if street <= 0:
		return []
	var n := maxi(1, roundi((b - a) / street))
	var out := []
	for k in range(1, n):
		out.append(a + (b - a) * k / n)
	return out


func _cell(i: int, j: int) -> Dictionary:
	if i < 0 or j < 0 or i >= cells.size() or j >= cells[0].size():
		return {"kind": "out"}
	return cells[i][j]


func _land(i: int, j: int) -> bool:
	return _cell(i, j).kind == "land"


# ---------- 길 그래프 ----------


func _roads() -> void:
	# 세로 길(v=true, x 고정) 과 가로 길을 같은 코드로: axis 0 = 세로
	for axis in 2:
		var la: Array = lines_x if axis == 0 else lines_z  # 고정 좌표 쪽 큰길
		var lb: Array = lines_z if axis == 0 else lines_x
		var bridges: Array = def.bridges.get("x" if axis == 0 else "z", [])
		for i in la.size():
			for j in lb.size() - 1:
				var c0 := _cell_ax(axis, i - 1, j)
				var c1 := _cell_ax(axis, i, j)
				var ok: bool = c0.kind == "land" or c1.kind == "land"
				if not ok and bridges.has(la[i]):
					ok = _land_beyond(axis, i, j, -1) and _land_beyond(axis, i, j, 1)
				if not ok:
					continue
				var pts := [lb[j], lb[j + 1]]
				for c in [c0, c1]:
					if c.kind == "land":
						pts.append_array(c.mz if axis == 0 else c.mx)
				_add_line(axis == 0, la[i], pts, AVENUE_RH, 3.0, true, "avenue")
		# 작은 길
		for i in cells.size():
			for j in cells[0].size():
				var c: Dictionary = cells[i][j]
				if c.kind != "land":
					continue
				var rh: float = c.dist.get("rh", STREET_RH)
				var sw := 3.0 if rh >= 3.5 else 1.4
				var r: Rect2 = c.r
				for m in c.mx if axis == 0 else c.mz:
					var pts := [r.position.y, r.end.y] if axis == 0 else [r.position.x, r.end.x]
					pts.append_array(c.mz if axis == 0 else c.mx)
					_add_line(axis == 0, m, pts, rh, sw, c.dist.get("cars", true), "street")
	for id in nodes.size():
		astar.add_point(id, Vector3(nodes[id].x, 0, nodes[id].y))
	for k in roads.size():
		astar.connect_points(roads[k].n0, roads[k].n1)


func _cell_ax(axis: int, i: int, j: int) -> Dictionary:
	return _cell(i, j) if axis == 0 else _cell(j, i)


func _land_beyond(axis: int, i: int, j: int, step: int) -> bool:
	var k := j + step
	while k >= 0 and k < (cells[0].size() if axis == 0 else cells.size()):
		if _cell_ax(axis, i - 1, k).kind == "land" or _cell_ax(axis, i, k).kind == "land":
			return true
		k += step
	return false


func _add_line(
	v: bool, c: float, pts: Array, rh: float, sw: float, cars: bool, kind: String
) -> void:
	pts.sort()
	for k in pts.size() - 1:
		if pts[k + 1] - pts[k] < 1.0:
			continue
		var n0 := _node(Vector2(c, pts[k]) if v else Vector2(pts[k], c), v, rh)
		var n1 := _node(Vector2(c, pts[k + 1]) if v else Vector2(pts[k + 1], c), v, rh)
		roads.append(
			{
				"v": v,
				"c": c,
				"a": pts[k],
				"b": pts[k + 1],
				"rh": rh,
				"sw": sw,
				"cars": cars,
				"kind": kind,
				"n0": n0,
				"n1": n1
			}
		)


func _node(p: Vector2, v: bool, rh: float) -> int:
	var key := Vector2i(roundi(p.x * 10), roundi(p.y * 10))
	if not node_ids.has(key):
		node_ids[key] = nodes.size()
		nodes.append(p)
		node_rh.append(Vector2.ZERO)
	var id: int = node_ids[key]
	if v:
		node_rh[id].y = maxf(node_rh[id].y, rh)
	else:
		node_rh[id].x = maxf(node_rh[id].x, rh)
	return id


func road_rect(r: Dictionary) -> Rect2:
	var w: float = r.rh + r.sw
	if r.v:
		return Rect2(r.c - w, r.a, w * 2, r.b - r.a)
	return Rect2(r.a, r.c - w, r.b - r.a, w * 2)


# ---------- 블록 · 부지 ----------


func _blocks() -> void:
	for m in def.landmarks:
		var r := Rect2(m.pos - Vector2(m.size.x, m.size.z) / 2, Vector2(m.size.x, m.size.z))
		var ci := _cell_index(m.pos)
		if ci.x < 0 or not _land(ci.x, ci.y) or _hits_reserved(r.grow(6)):
			continue
		landmarks.append(
			{"kind": m.kind, "name": m.name, "r": r, "h": m.size.y, "color": Color(m.color)}
		)
	for i in cells.size():
		for j in cells[0].size():
			var c: Dictionary = cells[i][j]
			if c.kind == "water":
				water.append(_water_rect(i, j))
				continue
			var xs: Array = [c.r.position.x] + c.mx + [c.r.end.x]
			var zs: Array = [c.r.position.y] + c.mz + [c.r.end.y]
			var rh: float = c.dist.get("rh", STREET_RH)
			var sw := 3.0 if rh >= 3.5 else 1.4
			for a in xs.size() - 1:
				for b in zs.size() - 1:
					var x0: float = xs[a] + (AVENUE_RH + 3.0 if a == 0 else rh + sw)
					var x1: float = xs[a + 1] - (AVENUE_RH + 3.0 if a == xs.size() - 2 else rh + sw)
					var z0: float = zs[b] + (AVENUE_RH + 3.0 if b == 0 else rh + sw)
					var z1: float = zs[b + 1] - (AVENUE_RH + 3.0 if b == zs.size() - 2 else rh + sw)
					if x1 - x0 < 6 or z1 - z0 < 6:
						continue
					_block(Rect2(x0, z0, x1 - x0, z1 - z0), c.dist.zone)


func _water_rect(i: int, j: int) -> Rect2:
	## 물 cell: 둘레 큰길이 있는 쪽만 인도만큼 안으로
	var r: Rect2 = cells[i][j].r
	var inset := AVENUE_RH + 3.0
	var l := inset if _land(i - 1, j) else 0.0
	var rr := inset if _land(i + 1, j) else 0.0
	var t := inset if _land(i, j - 1) else 0.0
	var bb := inset if _land(i, j + 1) else 0.0
	return Rect2(r.position.x + l, r.position.y + t, r.size.x - l - rr, r.size.y - t - bb)


func _cell_index(p: Vector2) -> Vector2i:
	for i in lines_x.size() - 1:
		if p.x >= lines_x[i] and p.x < lines_x[i + 1]:
			for j in lines_z.size() - 1:
				if p.y >= lines_z[j] and p.y < lines_z[j + 1]:
					return Vector2i(i, j)
	return Vector2i(-1, -1)


func _hits_reserved(r: Rect2) -> bool:
	for x in reserved:
		if r.intersects(x):
			return true
	return false


func _block(r: Rect2, zone: String) -> void:
	var c := r.get_center()
	for p in def.parks:
		if p.has_point(c):
			blocks.append({"r": r, "kind": "park", "zone": zone})
			return
	for p in def.plazas:
		if p.has_point(c):
			blocks.append({"r": r, "kind": "plaza", "zone": zone})
			return
	var z: Dictionary = CityDefs.ZONES[zone]
	var depth := minf(rng.randf_range(z.d[0], z.d[1]), r.size.y / 2 - 0.5)
	var depth_x := minf(depth, r.size.x / 2 - 0.5)
	blocks.append({"r": r, "kind": "lots", "zone": zone})
	if depth < 4 or depth_x < 4:
		return
	# 위·아래 변은 끝까지, 좌·우 변은 위아래 부지 깊이만큼 줄여서 모서리 겹침 없음
	_frontage(r.position, Vector2(1, 0), r.size.x, depth, Vector2(0, -1), zone)
	_frontage(Vector2(r.position.x, r.end.y), Vector2(1, 0), r.size.x, depth, Vector2(0, 1), zone)
	_frontage(
		Vector2(r.position.x, r.position.y + depth + 0.3),
		Vector2(0, 1),
		r.size.y - 2 * depth - 0.6,
		depth_x,
		Vector2(-1, 0),
		zone
	)
	_frontage(
		Vector2(r.end.x, r.position.y + depth + 0.3),
		Vector2(0, 1),
		r.size.y - 2 * depth - 0.6,
		depth_x,
		Vector2(1, 0),
		zone
	)
	if zone == "industrial" and r.size.x > 4 * depth and r.size.y > 4 * depth:
		var inner := r.grow(-depth - 8)  # 큰 공장 블록 안쪽 창고 줄
		var y := inner.position.y
		while y + depth < inner.end.y:
			_frontage(
				Vector2(inner.position.x, y + depth),
				Vector2(1, 0),
				inner.size.x,
				depth,
				Vector2(0, 1),
				zone
			)
			y += depth + 10


func _frontage(
	start: Vector2, along: Vector2, length: float, depth: float, front: Vector2, zone: String
) -> void:
	## 한 변을 따라 부지를 채운다. front = 길 쪽(바깥) 방향
	var z: Dictionary = CityDefs.ZONES[zone]
	var t := rng.randf_range(0, z.gap[1])
	while t < length - 4:
		var w := minf(rng.randf_range(z.w[0], z.w[1]), length - t)
		if w < 4:
			break
		# 앞면이 블록 가장자리(start 선)에 붙고 안쪽으로 depth 만큼
		var p := start + along * t
		var corner := p - front * depth if front.x + front.y > 0 else p
		var rect := Rect2(corner, along * w + front.abs() * depth)
		if not _hits_reserved(rect) and not _hits_landmark(rect):
			_lot(rect, zone, front)
		t += w + rng.randf_range(z.gap[0], z.gap[1])


func _hits_landmark(r: Rect2) -> bool:
	for m in landmarks:
		if r.intersects(m.r.grow(10)):
			return true
	return false


func _lot(r: Rect2, zone: String, front: Vector2) -> void:
	var z: Dictionary = CityDefs.ZONES[zone]
	var floors := rng.randi_range(z.floors[0], z.floors[1])
	var roofs: Array = CityDefs.country_of(def).roofs
	var store: bool = rng.randf() < z.store
	var enter := "fade"
	if store:
		enter = "seamless" if rng.randf() < 0.35 and r.size.x > 5.5 and r.size.y > 5.5 else "fade"
	(
		lots
		. append(
			{
				"r": r,
				"zone": zone,
				"floors": floors,
				"fh": z.fh,
				"h": floors * z.fh + 0.4,
				"front": front,
				"wall": Color(z.walls[rng.randi() % z.walls.size()]),
				"roof": Color(roofs[rng.randi() % roofs.size()]),
				"roof_type": z.roof,
				"store": store,
				"enter": enter,
				"seed": rng.randi(),
			}
		)
	)


# ---------- 청크 색인 ----------


func _index() -> void:
	for k in lots.size():
		_put(chunk_lots, chunk_of(lots[k].r.get_center()), k)
	for k in roads.size():
		_put_rect(chunk_roads, road_rect(roads[k]), k)
	for k in blocks.size():
		_put_rect(chunk_blocks, blocks[k].r, k)
	for k in landmarks.size():
		_put(chunk_marks, chunk_of(landmarks[k].r.get_center()), k)


func _put(dict: Dictionary, key: Vector2i, v: int) -> void:
	if not dict.has(key):
		dict[key] = []
	dict[key].append(v)


func _put_rect(dict: Dictionary, r: Rect2, v: int) -> void:
	var a := chunk_of(r.position)
	var b := chunk_of(r.end)
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			_put(dict, Vector2i(x, z), v)


func chunk_rect(key: Vector2i) -> Rect2:
	return Rect2(Vector2(key) * CHUNK, Vector2.ONE * CHUNK)
