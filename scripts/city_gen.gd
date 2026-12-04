extends RefCounted
## 도시 배치 생성기 (노드 없음, 순수 데이터 → 헤드리스 테스트 가능). 같은 정의 → 같은 결과.
## 구조: 큰길(avenues)이 도시를 큰 블록(cell)으로 나누고, cell 마다 구역(district) 규칙대로
## 작은 길을 깐다. 길 = 그래프 간선(교차로 = 노드). 길 사이 블록 둘레에 건물 부지(lot).
## 정체성(identity)이 실루엣을 바꾼다: roads(organic/grid) → 길 패턴, hills → 높이, height_mul → 스카이라인.
## 물로 나뉜 지역은 다리(큰길이 물 위로 이어짐)와 페리(대중교통 그래프의 뱃길)로 잇는다 — 강·운하 도시 공통.
## 곡선: 배치는 축 정렬 '설계 좌표'에서 하고, 부드러운 휨(warp)으로 월드에 옮긴다. 길·건물·물가가 같이 휘어서
## 직선 격자가 굽은 길이 된다(identity.curve = 휨 크기 m, 격자 도시는 0). 원점(main.PLACES) 근처는 휘지 않는다.
## shortcut: 방사형 도로망은 아직 없음(휨으로 곡선만). 필요해지면 godot-road-generator 검토(OPENSOURCE.md 6장)

const CityDefs := preload("res://scripts/city_defs.gd")
const AVENUE_RH := 6.0  # 큰길 반폭 (편도 2차선)
const STREET_RH := 4.0
const CHUNK := 128.0
const SEABED := -1.5
const MAP_M := 4.0  # debug_map: 1px = 4m
const HGRID := 16.0
const WARP_FREQ := 1.0 / 700.0  # 굽이 크기
const WARP_GAIN := 2.0  # 노이즈 값 → curve 미터

var def: Dictionary
var curve := 0.0  # 휨 크기 (m)
var half: float
var rng := RandomNumberGenerator.new()
var lines_x: Array = []  # 큰길 x (도시 끝 포함)
var lines_z: Array = []
var cells: Array = []  # [i][j] → {r, dist, kind: land|water, mx: [], mz: []}
var nodes := PackedVector2Array()
var node_h := PackedFloat32Array()  # 교차로 높이
var node_ids := {}  # Vector2i → id
var node_rh := []  # id → Vector2(가로 길 최대 반폭, 세로 길 최대 반폭)
var roads: Array = []  # 간선: {v, c, a, b, rh, sw, cars, kind(avenue|street|alley), bridge, n0, n1}
var blocks: Array = []  # {r: 안쪽 사각형, kind: lots|park|plaza, zone}
## lots: {r, zone, h, floors, fh, base, top, front, wall, roof, roof_type, store, enter, seed}
var lots: Array = []
var landmarks: Array = []  # {kind, name, r, h, color, base}
var water: Array[Rect2] = []  # 물 cell (둘레 길만큼 안쪽)
var canals: Array[Rect2] = []
var ferries: Array = []  # {a, b: 노드, pa, pb: 선착장 위치, len}
var reserved: Array[Rect2] = []
var astar := AStar3D.new()  # 걷기·차 (길만)
var transit := AStar3D.new()  # 대중교통 (길 + 뱃길)
var chunk_lots := {}  # Vector2i → Array[int]
var chunk_roads := {}
var chunk_blocks := {}
var chunk_marks := {}
var _seg := {}  # 큰길 구간: Vector3i(axis, i, j) → "shore" | "bridge"
var _plateaus: Array = []  # [Rect2, 높이] 랜드마크 밑은 평평하게
var _water_of := {}  # cell → 물 사각형
var _hgrid := PackedFloat32Array()
var _hn := 0
var _nx := FastNoiseLite.new()  # 휨: x 로 미는 양
var _nz := FastNoiseLite.new()


func generate(d: Dictionary, reserve: Array[Rect2] = []) -> RefCounted:
	assert(CityDefs.missing(d).is_empty(), "도시 정의에 identity 항목 없음: %s" % [CityDefs.missing(d)])
	def = d
	reserved = reserve
	half = d.size / 2.0
	rng.seed = d.seed
	curve = float(d.identity.get("curve", 0.0))
	for k in 2:
		var nz: FastNoiseLite = [_nx, _nz][k]
		nz.seed = d.seed * 2 + k
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = WARP_FREQ
		nz.fractal_octaves = 2
		nz.fractal_lacunarity = 2.6  # 둘째 겹: 270m 짜리 작은 굽이 (거리에서 보이는 곡선)
		nz.fractal_gain = 0.45
	for c in d.get("canals", []):
		canals.append(_canal_rect(c))
	_lines()
	_cells()
	for m in d.landmarks:  # 랜드마크 자리는 언덕 위라도 평평하게
		var r := Rect2(m.pos - Vector2(m.size.x, m.size.z) / 2, Vector2(m.size.x, m.size.z))
		_plateaus.append([r, _height_raw(m.pos)])
	_build_hgrid()
	_roads()
	_water_rects()
	_blocks()
	_ferries()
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


func path_length(a: Vector2, b: Vector2, by_transit := false) -> float:
	## 길 따라 거리 (by_transit: 페리 포함). 빠른 이동 시간·요금 계산용
	var g := transit if by_transit else astar
	var ids := g.get_id_path(nearest_node(a), nearest_node(b))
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


# ---------- 휨 (설계 좌표 ↔ 월드) ----------


func warp(p: Vector2) -> Vector2:
	## 설계 좌표 → 월드. 노이즈 두 장(x·z 밀기)이라 굽이가 곳마다 다르다. 원점 120m 안은 0 → 450m 에서 최대
	if curve <= 0.0:
		return p
	var f := smoothstep(120.0, 450.0, p.length())
	return p + Vector2(_nx.get_noise_2dv(p), _nz.get_noise_2dv(p)) * (curve * WARP_GAIN * f)


func unwarp(q: Vector2) -> Vector2:
	## 월드 → 설계 좌표
	if curve <= 0.0:
		return q
	var p := q
	for i in 4:  # 뉴턴법: 기울기로 나눠서 빨리 수렴
		var xf := warp_xf(p)
		var e := Vector2(xf.origin.x, xf.origin.z) - q
		if e.length_squared() < 0.0001:
			break
		var j := Transform2D(
			Vector2(xf.basis.x.x, xf.basis.x.z), Vector2(xf.basis.z.x, xf.basis.z.z), Vector2.ZERO
		)
		p -= j.affine_inverse().basis_xform(e)
	return p


func warp_xf(p: Vector2) -> Transform3D:
	## 그 자리의 휨: origin = 월드 위치(y=0), basis = 기울기(야코비안, 수치 미분).
	## 상자를 같이 기울이고 늘려서 이웃 이음매가 맞게
	var w := warp(p)
	if curve <= 0.0:
		return Transform3D(Basis(), Vector3(p.x, 0, p.y))
	var ex := (warp(p + Vector2(2, 0)) - w) / 2.0
	var ez := (warp(p + Vector2(0, 2)) - w) / 2.0
	return Transform3D(
		Basis(Vector3(ex.x, 0, ex.y), Vector3.UP, Vector3(ez.x, 0, ez.y)), Vector3(w.x, 0, w.y)
	)


func warp_yaw(p: Vector2) -> float:
	## 휨이 그 자리를 돌리는 각도 (충돌 상자·노드는 기울일 수 없어서 회전만)
	if curve <= 0.0:
		return 0.0
	var ex := warp_xf(p).basis.x
	return atan2(-ex.z, ex.x)


# ---------- 높이 ----------


func height(p: Vector2) -> float:
	## 땅 높이. 물 = 바닥, 물가·원점(main.PLACES)은 0 으로 내려앉고, 랜드마크 자리는 평평.
	## 언덕 부분은 16m 격자에 미리 계산해 두고 보간 (부지·소품·행인이 매번 부르므로)
	var ci := _cell_index(p)
	if _water_of.has(ci) and _water_of[ci].has_point(p):
		return SEABED
	if _hgrid.is_empty():
		return _height_raw(p)
	var g := (p + Vector2(half, half)) / HGRID
	var x := clampi(int(g.x), 0, _hn - 2)
	var z := clampi(int(g.y), 0, _hn - 2)
	var fx := clampf(g.x - x, 0, 1)
	var fz := clampf(g.y - z, 0, 1)
	var a := lerpf(_hgrid[z * _hn + x], _hgrid[z * _hn + x + 1], fx)
	var b := lerpf(_hgrid[(z + 1) * _hn + x], _hgrid[(z + 1) * _hn + x + 1], fx)
	return lerpf(a, b, fz)


func _height_raw(p: Vector2) -> float:
	var hh := 0.0
	for hl in def.hills:
		var d2: float = p.distance_squared_to(hl.pos) / (hl.r * hl.r)
		if d2 < 4.0:
			hh += hl.h * exp(-d2)
	if hh < 0.01:
		return 0.0
	var shore := 9999.0
	for w in def.water:  # 정의의 물 영역(몇 개 안 됨)으로 물가 거리
		shore = minf(shore, _rect_dist(w, p))
	hh *= smoothstep(0.0, 160.0, shore) * smoothstep(90.0, 200.0, p.length())
	for pl in _plateaus:
		var dd := _rect_dist(pl[0], p)
		if dd < 50.0:
			hh = lerpf(pl[1], hh, dd / 50.0)
	return hh


func _build_hgrid() -> void:
	if def.hills.is_empty():
		_hn = 2
		_hgrid.resize(4)
		_hgrid.fill(0.0)
		return
	_hn = int(def.size / HGRID) + 2
	_hgrid.resize(_hn * _hn)
	for z in _hn:
		for x in _hn:
			_hgrid[z * _hn + x] = _height_raw(Vector2(x, z) * HGRID - Vector2(half, half))


func _rect_dist(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return sqrt(dx * dx + dz * dz)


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
			for q in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
				if r.has_point(q):
					kind = "land"  # main.PLACES 가 원점 주변에 있다
			var street: float = dd.get("street", 70.0)
			for pr in def.parks:  # 공원은 통째로 (작은 길 없음)
				if pr.has_point(c):
					street = 0.0
			var pattern: String = dd.get("roads", def.identity.roads)
			col.append(
				{
					"r": r,
					"dist": dd,
					"kind": kind,
					"pattern": pattern,
					"mx": _minor(r, true, street, pattern),
					"mz": _minor(r, false, street, pattern)
				}
			)
		cells.append(col)


func _minor(r: Rect2, vertical: bool, street: float, pattern: String) -> Array:
	## 작은 길 위치. grid: 도시 전체 같은 격자(길이 큰길을 넘어 일직선) / organic: cell 마다 들쭉날쭉
	if street <= 0:
		return []
	var a := r.position.x if vertical else r.position.y
	var b := r.end.x if vertical else r.end.y
	var out := []
	if pattern == "grid":
		var p := ceilf((a + street * 0.5) / street) * street
		while p < b - street * 0.5:
			out.append(p)
			p += street
	else:
		var p := a + street * rng.randf_range(0.6, 1.4)
		while p < b - street * 0.55:
			out.append(p)
			p += street * rng.randf_range(0.55, 1.45)
	# main.PLACES 건물·앞마당을 지나는 길은 빼기
	return out.filter(func(v): return not _line_hits_reserved(vertical, v, r))


func _line_hits_reserved(vertical: bool, v: float, r: Rect2) -> bool:
	var line := (
		Rect2(v - 5, r.position.y, 10, r.size.y)
		if vertical
		else Rect2(r.position.x, v - 5, r.size.x, 10)
	)
	if _hits_reserved(line):
		return true
	for m in def.landmarks:  # 랜드마크를 가로지르는 작은 길만 뺀다 (cell 전체를 비우면 속 빈 큰 블록이 됨)
		var mr := Rect2(m.pos - Vector2(m.size.x, m.size.z) / 2, Vector2(m.size.x, m.size.z))
		if mr.grow(8).intersects(line):
			return true
	return false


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
				var bridge := false
				if not ok and bridges.has(la[i]):
					ok = _land_beyond(axis, i, j, -1) and _land_beyond(axis, i, j, 1)
					bridge = ok
				if not ok:
					continue
				_seg[Vector3i(axis, i, j)] = "bridge" if bridge else "shore"
				var pts := [lb[j], lb[j + 1]]
				for c in [c0, c1]:
					if c.kind == "land":
						pts.append_array(c.mz if axis == 0 else c.mx)
				_add_line(axis == 0, la[i], pts, AVENUE_RH, 3.0, true, "avenue", bridge)
		# 작은 길 (organic: 일부는 차 못 다니는 계단길·골목)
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
					_add_line(
						axis == 0,
						m,
						pts,
						rh,
						sw,
						c.dist.get("cars", true),
						"street",
						false,
						c.pattern == "organic"
					)
	for id in nodes.size():
		astar.add_point(id, Vector3(nodes[id].x, 0, nodes[id].y))
		transit.add_point(id, Vector3(nodes[id].x, 0, nodes[id].y))
	for k in roads.size():
		astar.connect_points(roads[k].n0, roads[k].n1)
		transit.connect_points(roads[k].n0, roads[k].n1)


func _water_rects() -> void:
	for i in cells.size():
		for j in cells[0].size():
			if cells[i][j].kind == "water":
				_water_of[Vector2i(i, j)] = _water_rect(i, j)
				water.append(_water_of[Vector2i(i, j)])
	node_h.resize(nodes.size())
	for id in nodes.size():
		node_h[id] = height(nodes[id])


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
	v: bool,
	c: float,
	pts: Array,
	rh: float,
	sw: float,
	cars: bool,
	kind: String,
	bridge := false,
	organic := false
) -> void:
	pts.sort()
	for k in pts.size() - 1:
		if pts[k + 1] - pts[k] < 1.0:
			continue
		var n0 := _node(Vector2(c, pts[k]) if v else Vector2(pts[k], c), v, rh)
		var n1 := _node(Vector2(c, pts[k + 1]) if v else Vector2(pts[k + 1], c), v, rh)
		var kd := kind
		var cr := cars
		if organic and rng.randf() < 0.22:
			kd = "alley"  # 계단길·골목: 걸어서만
			cr = false
		roads.append(
			{
				"v": v,
				"c": c,
				"a": pts[k],
				"b": pts[k + 1],
				"rh": rh,
				"sw": sw,
				"cars": cr,
				"kind": kd,
				"bridge": bridge,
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


func _ferries() -> void:
	## 뱃길: 선착장 = 정의 위치에서 가장 가까운 교차로. 대중교통 그래프에 간선 추가
	for f in def.get("ferries", []):
		var a := nearest_node(f[0])
		var b := nearest_node(f[1])
		if a == b:
			continue
		ferries.append(
			{"a": a, "b": b, "pa": f[0], "pb": f[1], "len": nodes[a].distance_to(nodes[b])}
		)
		transit.connect_points(a, b)


# ---------- 블록 · 부지 ----------


func _blocks() -> void:
	for m in def.landmarks:
		var r := Rect2(m.pos - Vector2(m.size.x, m.size.z) / 2, Vector2(m.size.x, m.size.z))
		var ci := _cell_index(m.pos)
		if ci.x < 0 or not _land(ci.x, ci.y) or _hits_reserved(r.grow(6)):
			continue
		landmarks.append(
			{
				"kind": m.kind,
				"name": m.name,
				"r": r,
				"h": m.size.y,
				"color": Color(m.color),
				"base": height(m.pos)
			}
		)
	for i in cells.size():
		for j in cells[0].size():
			var c: Dictionary = cells[i][j]
			if c.kind == "water":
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
	## 물 cell: 둘레에 길(물가 길·다리)이 있는 쪽만 인도만큼 안으로
	var r: Rect2 = cells[i][j].r
	var inset := AVENUE_RH + 3.0
	# 다리 밑은 물 그대로 (다리는 물 위에 놓인다)
	var l := inset if _seg.get(Vector3i(0, i, j), "") == "shore" else 0.0
	var rr := inset if _seg.get(Vector3i(0, i + 1, j), "") == "shore" else 0.0
	var t := inset if _seg.get(Vector3i(1, j, i), "") == "shore" else 0.0
	var bb := inset if _seg.get(Vector3i(1, j + 1, i), "") == "shore" else 0.0
	return Rect2(r.position.x + l, r.position.y + t, r.size.x - l - rr, r.size.y - t - bb)


func _canal_rect(c: Dictionary) -> Rect2:
	if c.v:
		return Rect2(c.c - c.w / 2, c.a, c.w, c.b - c.a)
	return Rect2(c.a, c.c - c.w / 2, c.b - c.a, c.w)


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
	var z: Dictionary = CityDefs.zone(def, zone)
	var depth := minf(rng.randf_range(z.d[0], z.d[1]), r.size.y / 2 - 0.5)
	var depth_x := minf(depth, r.size.x / 2 - 0.5)
	blocks.append({"r": r, "kind": "lots", "zone": zone})
	if depth < 4 or depth_x < 4:
		return
	# 위·아래 변은 끝까지, 좌·우 변은 위아래 부지 깊이만큼 줄여서 모서리 겹침 없음
	_frontage(r.position, Vector2(1, 0), r.size.x, depth, Vector2(0, -1), zone, z)
	_frontage(
		Vector2(r.position.x, r.end.y), Vector2(1, 0), r.size.x, depth, Vector2(0, 1), zone, z
	)
	_frontage(
		Vector2(r.position.x, r.position.y + depth + 0.3),
		Vector2(0, 1),
		r.size.y - 2 * depth - 0.6,
		depth_x,
		Vector2(-1, 0),
		zone,
		z
	)
	_frontage(
		Vector2(r.end.x, r.position.y + depth + 0.3),
		Vector2(0, 1),
		r.size.y - 2 * depth - 0.6,
		depth_x,
		Vector2(1, 0),
		zone,
		z
	)
	if zone in ["industrial", "mill"] and r.size.x > 4 * depth and r.size.y > 4 * depth:
		var inner := r.grow(-depth - 8)  # 큰 공장 블록 안쪽 창고 줄
		var y := inner.position.y
		while y + depth < inner.end.y:
			_frontage(
				Vector2(inner.position.x, y + depth),
				Vector2(1, 0),
				inner.size.x,
				depth,
				Vector2(0, 1),
				zone,
				z
			)
			y += depth + 10


func _frontage(
	start: Vector2,
	along: Vector2,
	length: float,
	depth: float,
	front: Vector2,
	zone: String,
	z: Dictionary
) -> void:
	## 한 변을 따라 부지를 채운다. front = 길 쪽(바깥) 방향
	var t := rng.randf_range(0, z.gap[1])
	while t < length - 4:
		var w := minf(rng.randf_range(z.w[0], z.w[1]), length - t)
		if w < 4:
			break
		# 앞면이 블록 가장자리(start 선)에 붙고 안쪽으로 depth 만큼
		var p := start + along * t
		var corner := p - front * depth if front.x + front.y > 0 else p
		var rect := Rect2(corner, along * w + front.abs() * depth)
		if not _hits_reserved(rect) and not _hits_landmark(rect) and not _hits_canal(rect):
			_lot(rect, zone, front, z)
		t += w + rng.randf_range(z.gap[0], z.gap[1])


func _hits_landmark(r: Rect2) -> bool:
	for m in landmarks:
		if r.intersects(m.r.grow(10)):
			return true
	return false


func _hits_canal(r: Rect2) -> bool:
	for c in canals:
		if r.intersects(c.grow(2.0)):
			return true
	return false


func _lot(r: Rect2, zone: String, front: Vector2, z: Dictionary) -> void:
	var floors := maxi(
		1, roundi(rng.randi_range(z.floors[0], z.floors[1]) * def.identity.height_mul)
	)
	var roofs: Array = def.identity.roofs
	var store: bool = rng.randf() < z.store
	# 비탈: 몸통은 가장 낮은 모서리부터(기초), 1층 바닥은 가장 높은 모서리
	var hs := [
		height(r.position),
		height(Vector2(r.end.x, r.position.y)),
		height(r.end),
		height(Vector2(r.position.x, r.end.y))
	]
	var base: float = hs.min()
	var top: float = hs.max()
	var enter := "fade"
	if store and top - base < 0.4 and rng.randf() < 0.35 and r.size.x > 5.5 and r.size.y > 5.5:
		enter = "seamless"
	(
		lots
		. append(
			{
				"r": r,
				"zone": zone,
				"floors": floors,
				"fh": z.fh,
				"h": floors * z.fh + 0.4,
				"base": base,
				"top": top,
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


# ---------- 비교 지표 · 지도 ----------


func metrics() -> Dictionary:
	## 도시 생김새 요약 (두 도시가 충분히 다른지 테스트에 씀)
	## four_way: 교차로 중 네 갈래 비율(격자일수록 1) / block_cv: 블록 크기 들쭉날쭉함
	## h_mean, h_p90: 건물 높이 / relief: 높낮이 차 / water: 물 면적 비율 / alley: 걸어서만 다니는 길 비율
	var deg := PackedInt32Array()
	deg.resize(nodes.size())
	var alleys := 0
	for r in roads:
		deg[r.n0] += 1
		deg[r.n1] += 1
		if r.kind == "alley":
			alleys += 1
	var x3 := 0
	var x4 := 0
	for d in deg:
		if d >= 3:
			x3 += 1
		if d >= 4:
			x4 += 1
	var areas := []
	for b in blocks:
		areas.append(b.r.get_area())
	var hs := []
	for l in lots:
		hs.append(float(l.h))
	hs.sort()
	var water_area := 0.0
	for w in water:
		water_area += w.get_area()
	var hmax := 0.0
	for h in node_h:
		hmax = maxf(hmax, h)
	var bend := 0.0  # 큰길이 직선에서 벗어나는 정도 (가운데 휜 거리 / 길이)
	var nb := 0
	for r in roads:
		if r.kind == "avenue" and r.b - r.a > 80:
			var a: Vector2 = warp(nodes[r.n0])
			var b: Vector2 = warp(nodes[r.n1])
			var mid: Vector2 = warp((nodes[r.n0] + nodes[r.n1]) / 2.0)
			bend += mid.distance_to((a + b) / 2.0) / a.distance_to(b)
			nb += 1
	return {
		"bend": bend / maxf(nb, 1) * 100.0,
		"four_way": float(x4) / maxf(x3, 1),
		"block_cv": _cv(areas),
		"h_mean": _mean(hs),
		"h_p90": hs[int(hs.size() * 0.9)] if not hs.is_empty() else 0.0,
		"relief": hmax,
		"water": water_area / (def.size * def.size),
		"alley": float(alleys) / maxf(roads.size(), 1),
	}


func _mean(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)


func _cv(a: Array) -> float:
	var m := _mean(a)
	var s := 0.0
	for v in a:
		s += (v - m) * (v - m)
	return sqrt(s / maxf(a.size(), 1)) / maxf(m, 0.001)


func debug_map(path: String) -> void:
	## 위에서 본 지도 PNG (창 없이 도시 비교용). 높이는 땅 밝기, 건물은 높을수록 진하게
	var n := int(def.size / MAP_M)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in range(0, n, 2):
		for x in range(0, n, 2):
			var p := unwarp(Vector2(x, y) * MAP_M - Vector2(half, half))
			var h := height(p)
			var col := (
				Color("3d7fc0")
				if h <= SEABED
				else Color("b9d39a").lerp(Color("8a6a40"), clampf(h / 60.0, 0, 1))
			)
			img.fill_rect(Rect2i(x, y, 2, 2), col)
	for c in canals:
		_map_rect(img, c, Color("3d7fc0"))
	for r in roads:
		var rc := Color("555a66")
		if r.kind == "alley":
			rc = Color("f4f1ea")
		elif r.bridge:
			rc = Color("e0b040")
		_map_rect(img, road_rect(r).grow(-r.sw), rc)
	for l in lots:
		var t := clampf(l.h / 80.0, 0, 1)
		_map_rect(img, l.r, Color(l.wall).darkened(0.15 + t * 0.6))
	for m in landmarks:
		_map_rect(img, m.r, Color("d03030"))
	for f in ferries:
		for k in 40:
			var p: Vector2 = warp(nodes[f.a]).lerp(warp(nodes[f.b]), k / 40.0)
			var q := ((p + Vector2(half, half)) / MAP_M).floor()
			img.fill_rect(Rect2i(Vector2i(q) - Vector2i.ONE, Vector2i(2, 2)), Color.WHITE)
	img.save_png(path)


func _map_rect(img: Image, r: Rect2, col: Color) -> void:
	## 설계 사각형을 휜 자리에 칠한다 (MAP_M 간격 점)
	var y := r.position.y + MAP_M / 2
	while y < r.end.y + MAP_M / 2:
		var x := r.position.x + MAP_M / 2
		while x < r.end.x + MAP_M / 2:
			var q := (
				((warp(Vector2(minf(x, r.end.x), minf(y, r.end.y))) + Vector2(half, half)) / MAP_M)
				. floor()
			)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
				img.set_pixel(int(q.x), int(q.y), col)
			x += MAP_M
		y += MAP_M
