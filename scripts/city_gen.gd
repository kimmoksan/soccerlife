extends RefCounted
## 도시 배치 생성기 (노드 없음, 순수 데이터 → 헤드리스 테스트 가능). 같은 정의 → 같은 결과.
## 길 = 자유 선분 그래프 (교차로 = 노드, 길 = 간선, 방향 아무거나). 만드는 순서:
##   1. 물: 굽이치는 물길(ribbon)·바다(poly) 다각형 → 4m 물 지도
##   2. 큰길: 정의의 꺾은선을 잘게 나눠 노이즈로 굽힘(원점 근처는 곧게). 물 위는 bridge 인 큰길만 남음(다리)
##   3. 구역: 씨앗점 + 노이즈 보로노이라 경계가 네모가 아니다. 구역마다 길 패턴·방향이 다름
##      grid = 돌린 격자 / organic = 굽고 끊긴 길 + 막다른 골목 / radial = 광장 둘레 고리길 + 방사 길
##   4. 선분을 넣을 때마다 교차점에서 간선을 쪼개 평면 그래프 유지, 끊긴 끝은 가까운 길에 잇고, 떨어진 조각은 버림
##   5. 부지: 간선 양옆으로 방향 있는 상자(OBB). 길 띠·다른 부지·물·광장과 안 겹칠 때만 (분리축 검사)
## 물로 나뉜 지역은 다리(큰길, 좁은 물은 작은 길도)와 페리(대중교통 그래프의 뱃길)로 잇는다 — 해협·강·운하 공통.
## shortcut: 큰길 꺾은선은 정의에 손으로 적는다(자동 도시는 규칙으로). 도로망 자동 성장(L-system)은 필요해지면

const CityDefs := preload("res://scripts/city_defs.gd")
const AVENUE_RH := 6.0  # 큰길 반폭 (편도 2차선)
const AVENUE_SW := 3.0
const ALLEY_RH := 1.6
const CHUNK := 128.0
const SEABED := -1.5
const MAP_M := 4.0  # debug_map: 1px = 4m
const HGRID := 16.0
const WGRID := 4.0  # 물·막힘 지도 칸
const DGRID := 12.0  # 구역 지도 칸
const SNAP := 3.0  # 이 안의 노드는 같은 노드
const PIECE := 36.0  # 큰길 꺾은선을 이 길이로 나눠 굽힌다
const EHASH := 48.0  # 간선 해시 칸
const RCELL := 16.0  # 부지 검사용 길 해시 칸
const STEP := 2.5  # 부지를 못 놓으면 길 따라 이만큼 가서 다시
const LHASH := 32.0  # 부지 해시 칸
const SMALL_BRIDGE := 26.0  # 이보다 짧은 물(운하·개울)은 작은 길도 다리로 건넌다

var def: Dictionary
var half: float
var rng := RandomNumberGenerator.new()
var nodes := PackedVector2Array()
var node_h := PackedFloat32Array()  # 교차로 높이
var node_r := PackedFloat32Array()  # 교차로 반경 (닿는 길 중 가장 넓은 반폭)
var node_edges: Array = []  # 노드 → [간선 id]
## roads(간선): {n0, n1, p0, p1, dir, len, yaw, rh, sw, cars, kind(avenue|street|alley), bridge, district}
var roads: Array = []
## lots: {c, w, d, u, yaw, front, zone, h, floors, fh, base, top, wall, roof, roof_type, store, enter, seed}
var lots: Array = []
var landmarks: Array = []  # {kind, name, r, h, color, base}
var water_polys: Array = []  # [PackedVector2Array] 물 다각형 (물가 난간)
var narrow_water: Array = []  # 좁은 물(운하) 중심선 = {pts, w} (지형보다 좁아서 따로 그림)
var bridges: Array = []  # 이어진 다리 = {a, b, rh, sw, edges}
var parks: Array = []  # {at, r, kind: park|plaza}
var ferries: Array = []  # {a, b: 노드, pa, pb: 선착장 위치, len}
var avenue_lines: Array = []  # 큰길 하나 = {pts: 굽힌 꺾은선, tram}
var reserved: Array[Rect2] = []
var districts: Array = []
var astar := AStar3D.new()  # 걷기·차 (길만)
var transit := AStar3D.new()  # 대중교통 (길 + 뱃길)
var chunk_lots := {}  # Vector2i → Array[int]
var chunk_roads := {}
var chunk_marks := {}
var chunk_parks := {}
var _alive: Array = []  # 만드는 중 간선 살아 있음
var _ehash := {}  # Vector2i → [간선 id]
var _rcell := {}  # Vector2i → PackedInt32Array 간선 id (부지 배치 중에만)
var _nhash := {}  # Vector2i → [노드 id] (만드는 중)
var _adj := {}  # Vector2i(작은 id, 큰 id) → 간선 id (중복 방지)
var _lhash := {}  # Vector2i → [부지 id]
var _rmid := PackedVector2Array()  # 부지 겹침 검사용 길 띠 (사전 대신 배열 → 빠름)
var _rdir := PackedVector2Array()
var _rhalf := PackedVector2Array()  # (반길이, 반폭)
var _lc := PackedVector2Array()  # 부지 중심·축·반크기
var _lu := PackedVector2Array()
var _lh := PackedVector2Array()
var _lmax := 0.0  # 가장 큰 부지의 반대각선 (점 질의 범위)
var _wmask := PackedByteArray()  # 4m 지도: 1 = 물, 2 = 작은 길 금지(랜드마크·공원·장소)
var _wn := 0
var _dgrid := PackedByteArray()  # 12m 구역 지도
var _dn := 0
var _dbox: Array = []  # 구역마다 경계 사각형
var _hgrid := PackedFloat32Array()
var _hn := 0
var _shore := PackedFloat32Array()  # 16m 칸마다 물가까지 거리
var _plateaus: Array = []  # [Rect2, 높이] 랜드마크 밑은 평평하게
var _noise := FastNoiseLite.new()  # 큰길 굽힘·구역 경계·물길 굽이
var _noise2 := FastNoiseLite.new()  # 골목 굽힘


func generate(d: Dictionary, reserve: Array[Rect2] = []) -> RefCounted:
	assert(CityDefs.missing(d).is_empty(), "도시 정의에 identity 항목 없음: %s" % [CityDefs.missing(d)])
	def = d
	reserved = reserve
	half = d.size / 2.0
	rng.seed = d.seed
	_noise.seed = d.seed
	_noise.frequency = 1.0 / 700.0
	_noise.fractal_octaves = 2
	_noise2.seed = d.seed + 7
	_noise2.frequency = 1.0 / 90.0
	districts = d.districts
	for p in d.get("parks", []):
		parks.append({"at": p.at, "r": p.r, "kind": "park"})
	for p in d.get("plazas", []):
		parks.append({"at": p.at, "r": p.r, "kind": "plaza"})
	_water()
	_district_grid()
	_avenues()
	_landmarks()  # 큰길 다음, 작은 길 전에 자리를 잡는다 (작은 길이 피해 감)
	_mask()
	for m in landmarks:  # 랜드마크 자리는 언덕 위라도 평평하게
		_plateaus.append([m.r, 0.0])
	for pl in _plateaus:
		pl[1] = _height_raw(pl[0].get_center())
	_build_hgrid()
	for m in landmarks:
		m.base = height(m.r.get_center())
	_district_streets()
	_connect_ends()
	_finish_graph()
	_lots()
	_ferries()
	_index()
	return self


# ---------- 공용 질의 ----------


func district_id(p: Vector2) -> int:
	var g := ((p + Vector2(half, half)) / DGRID).floor()
	return _dgrid[clampi(int(g.y), 0, _dn - 1) * _dn + clampi(int(g.x), 0, _dn - 1)]


func district(p: Vector2) -> Dictionary:
	return districts[district_id(p)]


func speed_limit(road: Dictionary) -> float:
	return float(def.speed.avenue if road.kind == "avenue" else def.speed.street)


func chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))


func chunk_rect(key: Vector2i) -> Rect2:
	return Rect2(Vector2(key) * CHUNK, Vector2.ONE * CHUNK)


func node_at(p: Vector2) -> int:
	var n := nearest_node(p)
	return n if n >= 0 and nodes[n].distance_to(p) < SNAP else -1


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
		h = hash([h, lots[i].c, lots[i].h])
	return h


func is_water(p: Vector2) -> bool:
	var g := ((p + Vector2(half, half)) / WGRID).floor()
	if g.x < 0 or g.y < 0 or g.x >= _wn or g.y >= _wn:
		return _water_far(p)
	var v := _wmask[int(g.y) * _wn + int(g.x)]
	return v == 1 or v == 3


func _blocked(p: Vector2) -> bool:
	## 작은 길이 못 지나는 곳: 물, 장소 앞마당, 랜드마크, 공원·광장, 도시 밖
	var g := ((p + Vector2(half, half)) / WGRID).floor()
	if g.x < 0 or g.y < 0 or g.x >= _wn or g.y >= _wn:
		return true
	var v := _wmask[int(g.y) * _wn + int(g.x)]
	return v == 1 or v == 2


func _free(p: Vector2) -> bool:
	## 건물을 놓을 수 있는 칸 (물·막힘 아님)
	var g := ((p + Vector2(half, half)) / WGRID).floor()
	return g.x >= 0 and g.y >= 0 and g.x < _wn and g.y < _wn and _wmask[int(g.y) * _wn + int(g.x)] == 0


func in_park(p: Vector2, margin := 0.0) -> Dictionary:
	for pk in parks:
		if p.distance_to(pk.at) < pk.r + margin:
			return pk
	return {}


static func obb_hit(c1: Vector2, u1: Vector2, h1: Vector2, c2: Vector2, u2: Vector2, h2: Vector2) -> bool:
	## 방향 있는 상자 두 개가 겹치는지 (분리축). u: 상자 x축 단위벡터, h: 반크기 (x, z)
	var dc := c2 - c1
	var cc := absf(u1.dot(u2))  # 두 상자 축 사이 cos, sin
	var ss := absf(u1.cross(u2))
	# 축 u1, v1, u2, v2 (v = u 를 90도 돌린 것)
	if absf(dc.dot(u1)) > h1.x + h2.x * cc + h2.y * ss:
		return false
	if absf(dc.cross(u1)) > h1.y + h2.x * ss + h2.y * cc:
		return false
	if absf(dc.dot(u2)) > h2.x + h1.x * cc + h1.y * ss:
		return false
	return absf(dc.cross(u2)) <= h2.y + h1.x * ss + h1.y * cc


func road_corridor(r: Dictionary, extra := 0.0) -> Array:
	## 길 띠(차도+인도)를 상자로: [중심, x축, 반크기]
	return [(r.p0 + r.p1) / 2, r.dir, Vector2(r.len / 2, r.rh + r.sw + extra)]


func road_near(p: Vector2, radius: float) -> Array:
	## p 근처 간선 id
	var out := {}
	for k in _ekeys(p - Vector2.ONE * radius, p + Vector2.ONE * radius):
		for id in _ehash.get(k, []):
			out[id] = true
	return out.keys()


func lot_rect(l: Dictionary) -> Rect2:
	## 부지를 감싸는 축 정렬 사각형
	var hx: float = absf(l.u.x) * l.w / 2 + absf(l.u.y) * l.d / 2
	var hz: float = absf(l.u.y) * l.w / 2 + absf(l.u.x) * l.d / 2
	return Rect2(l.c - Vector2(hx, hz), Vector2(hx, hz) * 2)


func on_lot(p: Vector2, margin := 0.0) -> bool:
	## p 가 어떤 건물 부지 안(margin 만큼 넓혀)인지. 부지 해시로 근처만 본다
	var n := ceili((_lmax + margin) / LHASH)
	var key := Vector2i((p / LHASH).floor())
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			for o in _lhash.get(key + Vector2i(dx, dz), []):
				var q: Vector2 = p - _lc[o]
				var u := _lu[o]
				var h := _lh[o]
				if absf(q.dot(u)) <= h.x + margin and absf(q.x * -u.y + q.y * u.x) <= h.y + margin:
					return true
	return false


static func lot_has(l: Dictionary, p: Vector2, margin := 0.0) -> bool:
	var q: Vector2 = p - l.c
	return absf(q.dot(l.u)) <= l.w / 2 + margin and absf(q.dot(Vector2(-l.u.y, l.u.x))) <= l.d / 2 + margin


# ---------- 높이 ----------


func height(p: Vector2) -> float:
	## 땅 높이. 물 = 바닥, 물가·원점(main.PLACES)은 0 으로 내려앉고, 랜드마크 자리는 평평.
	if is_water(p):
		return SEABED
	if _hn <= 2:
		return 0.0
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
	hh *= smoothstep(0.0, 160.0, _shore_dist(p)) * smoothstep(90.0, 200.0, p.length())
	for pl in _plateaus:
		var dd := _rect_dist(pl[0], p)
		if dd < 50.0:
			hh = lerpf(pl[1], hh, dd / 50.0)
	return hh


func _build_hgrid() -> void:
	if def.hills.is_empty():
		_hn = 2
		return
	_hn = int(def.size / HGRID) + 2
	_shore_field()
	_hgrid.resize(_hn * _hn)
	for z in _hn:
		for x in _hn:
			_hgrid[z * _hn + x] = _height_raw(Vector2(x, z) * HGRID - Vector2(half, half))


func _shore_field() -> void:
	## 16m 칸마다 물까지 거리 (두 번 훑는 거리 변환)
	_shore.resize(_hn * _hn)
	for z in _hn:
		for x in _hn:
			var p := Vector2(x, z) * HGRID - Vector2(half, half)
			_shore[z * _hn + x] = 0.0 if is_water(p) else 1e6
	var dg := HGRID * 1.414
	for z in _hn:
		for x in _hn:
			var i := z * _hn + x
			if x > 0:
				_shore[i] = minf(_shore[i], _shore[i - 1] + HGRID)
			if z > 0:
				_shore[i] = minf(_shore[i], _shore[i - _hn] + HGRID)
				if x > 0:
					_shore[i] = minf(_shore[i], _shore[i - _hn - 1] + dg)
				if x < _hn - 1:
					_shore[i] = minf(_shore[i], _shore[i - _hn + 1] + dg)
	for z in range(_hn - 1, -1, -1):
		for x in range(_hn - 1, -1, -1):
			var i := z * _hn + x
			if x < _hn - 1:
				_shore[i] = minf(_shore[i], _shore[i + 1] + HGRID)
			if z < _hn - 1:
				_shore[i] = minf(_shore[i], _shore[i + _hn] + HGRID)
				if x < _hn - 1:
					_shore[i] = minf(_shore[i], _shore[i + _hn + 1] + dg)
				if x > 0:
					_shore[i] = minf(_shore[i], _shore[i + _hn - 1] + dg)


func _shore_dist(p: Vector2) -> float:
	if _shore.is_empty():
		return 1e6
	var g := ((p + Vector2(half, half)) / HGRID).round()
	return _shore[clampi(int(g.y), 0, _hn - 1) * _hn + clampi(int(g.x), 0, _hn - 1)]


func _rect_dist(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


# ---------- 물 · 구역 지도 ----------


func _water() -> void:
	## 물길(ribbon: 중심 꺾은선 + 폭, 굽이침)과 바다(poly)를 다각형으로 → 4m 지도
	var fills := PackedByteArray()  # 1 = 물, 3 = 좁은 물(작은 길도 다리로 건넘)
	for w in def.get("water", []):
		water_polys.append(_ribbon(w) if w.kind == "ribbon" else PackedVector2Array(w.pts))
		fills.append(3 if w.kind == "ribbon" and w.w < SMALL_BRIDGE else 1)
	_wn = int(def.size / WGRID) + 1
	_wmask.resize(_wn * _wn)
	_wmask.fill(0)
	for pi in water_polys.size():  # 줄마다 다각형 변과 만나는 x 를 구해 채운다
		var poly: PackedVector2Array = water_polys[pi]
		for z in _wn:
			var y := z * WGRID - half + WGRID / 2
			var xs: Array[float] = []
			for i in poly.size():
				var a: Vector2 = poly[i]
				var b: Vector2 = poly[(i + 1) % poly.size()]
				if (a.y <= y) != (b.y <= y):
					xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
			xs.sort()
			for k in range(0, xs.size() - 1, 2):
				var x0 := clampi(ceili((xs[k] + half - WGRID / 2) / WGRID), 0, _wn)
				var x1 := clampi(floori((xs[k + 1] + half - WGRID / 2) / WGRID), -1, _wn - 1)
				for x in range(x0, x1 + 1):
					if fills[pi] == 1 or _wmask[z * _wn + x] == 0:
						_wmask[z * _wn + x] = fills[pi]


func _mask() -> void:
	## 작은 길 금지 칸 표시: 랜드마크·장소 앞마당·공원·광장
	var marks: Array[Rect2] = []
	for m in landmarks:
		marks.append(m.r.grow(6))
	for r in reserved:
		marks.append(r.grow(3))
	for r in marks:
		var a := Vector2i(((r.position + Vector2(half, half)) / WGRID).floor())
		var b := Vector2i(((r.end + Vector2(half, half)) / WGRID).floor())
		for z in range(maxi(a.y, 0), mini(b.y + 1, _wn)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, _wn)):
				if _wmask[z * _wn + x] == 0:
					_wmask[z * _wn + x] = 2
	for pk in parks:
		var rr: float = pk.r + 3.0
		var a := Vector2i(((pk.at - Vector2.ONE * rr + Vector2(half, half)) / WGRID).floor())
		var b := Vector2i(((pk.at + Vector2.ONE * rr + Vector2(half, half)) / WGRID).floor())
		for z in range(maxi(a.y, 0), mini(b.y + 1, _wn)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, _wn)):
				var p := Vector2(x, z) * WGRID - Vector2(half, half) + Vector2.ONE * WGRID / 2
				if _wmask[z * _wn + x] == 0 and p.distance_to(pk.at) < rr:
					_wmask[z * _wn + x] = 2


func _ribbon(w: Dictionary) -> PackedVector2Array:
	## 중심선을 30m 로 나누고 옆으로 굽이치게 민 뒤 양옆으로 폭만큼 → 다각형
	var line := _subdivide(w.pts, 30.0)
	var mn: float = w.get("meander", 0.0)
	var pts := PackedVector2Array()
	for i in line.size():
		var f := 1.0 if i > 0 and i < line.size() - 1 else 0.0  # 양 끝(지도 밖)은 고정
		pts.append(line[i] + _normal_at(line, i) * _noise.get_noise_2d(line[i].x * 1.5 + 500.0, line[i].y * 1.5) * mn * 1.6 * f)
	if w.w < SMALL_BRIDGE:
		narrow_water.append({"pts": pts, "w": w.w})
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in pts.size():
		var nrm := _normal_at(pts, i)
		var hw: float = w.w / 2.0 * (1.0 + 0.18 * _noise2.get_noise_2d(pts[i].x * 0.15, pts[i].y * 0.15))
		left.append(pts[i] + nrm * hw)
		right.append(pts[i] - nrm * hw)
	right.reverse()
	return left + right


func _water_far(p: Vector2) -> bool:
	## 지도 밖(도시 바깥 지형용): 다각형 직접 검사
	for poly in water_polys:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


func _district_grid() -> void:
	## 노이즈 섞은 보로노이: 가장 가까운 씨앗점의 구역 (경계가 구불구불). 12m 지도로 미리 계산
	_dn = int(def.size / DGRID) + 1
	_dgrid.resize(_dn * _dn)
	var nd := districts.size()
	var at := PackedVector2Array()
	var wt := PackedFloat32Array()
	var lo := PackedVector2Array()  # 구역별 칸 범위 (끝에 _dbox 로)
	var hi := PackedVector2Array()
	for dd in districts:
		at.append(dd.at)
		wt.append(dd.get("w", 1.0))
		lo.append(Vector2.INF)
		hi.append(-Vector2.INF)
	for z in _dn:
		for x in _dn:
			var p := Vector2(x + 0.5, z + 0.5) * DGRID - Vector2(half, half)
			var wob := _noise.get_noise_2d(p.x * 2.5 + 77.0, p.y * 2.5) * 110.0
			var best := 0
			var bd := INF
			for i in nd:
				var dist: float = p.distance_to(at[i]) * wt[i] + (wob if i % 2 == 0 else -wob)
				if dist < bd:
					bd = dist
					best = i
			_dgrid[z * _dn + x] = best
			lo[best] = lo[best].min(p)
			hi[best] = hi[best].max(p)
	_dbox.clear()
	for i in nd:
		_dbox.append(Rect2(lo[i] - Vector2.ONE * DGRID / 2, hi[i] - lo[i] + Vector2.ONE * DGRID) if lo[i].x <= hi[i].x else Rect2())


static func _subdivide(pts: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := maxi(1, ceili(a.distance_to(b) / step))
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	out.append(pts[pts.size() - 1])
	return out


static func _normal_at(line: PackedVector2Array, i: int) -> Vector2:
	var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
	return Vector2(-d.y, d.x)


# ---------- 평면 그래프 만들기 ----------


func _node(p: Vector2) -> int:
	var key := Vector2i((p / SNAP).floor())
	var best := -1
	var bd := SNAP
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for n in _nhash.get(key + Vector2i(dx, dz), []):
				var dd := nodes[n].distance_to(p)
				if dd < bd:
					bd = dd
					best = n
	if best >= 0:
		return best
	nodes.append(p)
	_nhash.get_or_add(key, []).append(nodes.size() - 1)
	return nodes.size() - 1


func _ekeys(a: Vector2, b: Vector2) -> Array:
	var out := []
	var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) / EHASH).floor()
	var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) / EHASH).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for z in range(int(lo.y), int(hi.y) + 1):
			out.append(Vector2i(x, z))
	return out


func _edge(n0: int, n1: int, at: Dictionary) -> int:
	if n0 == n1:
		return -1
	var key := Vector2i(mini(n0, n1), maxi(n0, n1))
	if _adj.has(key):
		return -1
	var e := at.duplicate()
	e.n0 = n0
	e.n1 = n1
	roads.append(e)
	_alive.append(true)
	var id := roads.size() - 1
	_adj[key] = id
	for k in _ekeys(nodes[n0], nodes[n1]):
		_ehash.get_or_add(k, []).append(id)
	return id


func _split(id: int, p: Vector2) -> int:
	## 간선을 p 에서 둘로 (p 가 끝점 근처면 그 끝점)
	var e: Dictionary = roads[id]
	var n := _node(p)
	if n == e.n0 or n == e.n1:
		return n
	_alive[id] = false
	_adj.erase(Vector2i(mini(e.n0, e.n1), maxi(e.n0, e.n1)))
	_edge(e.n0, n, e)
	_edge(n, e.n1, e)
	return n


func _seg(a: Vector2, b: Vector2, at: Dictionary) -> void:
	## 선분 하나를 그래프에 넣는다: 지나는 간선마다 교차점에서 쪼개 이어 붙임
	if a.distance_to(b) < 1.0:
		return
	var hits := []  # [거리, 점]
	var seen := {}
	for k in _ekeys(a, b):
		for id in _ehash.get(k, []):
			if seen.has(id) or not _alive[id]:
				continue
			seen[id] = true
			var e: Dictionary = roads[id]
			var x: Variant = Geometry2D.segment_intersects_segment(a, b, nodes[e.n0], nodes[e.n1])
			if x != null:
				hits.append([a.distance_to(x), x])
	hits.sort_custom(func(h1, h2): return h1[0] < h2[0])
	var chain := [_node(a)]
	for h in hits:
		var n := _split_at(h[1])
		if n != chain[chain.size() - 1]:
			chain.append(n)
	var nb := _node(b)
	if nb != chain[chain.size() - 1]:
		chain.append(nb)
	for i in chain.size() - 1:
		var p0 := nodes[chain[i]]
		var p1 := nodes[chain[i + 1]]
		var wet := 0.0  # 물 위 길이
		var n := maxi(2, ceili(p0.distance_to(p1) / 4.0))
		for k in n:
			if is_water(p0.lerp(p1, (k + 0.5) / n)):
				wet += p0.distance_to(p1) / n
		if wet > 0.0 and not at.get("can_bridge", false) and (wet > SMALL_BRIDGE or at.kind == "alley"):
			_land_runs(chain[i], chain[i + 1], n, at)
			continue
		_edge(chain[i], chain[i + 1], at)  # 다리 여부는 그래프가 다 된 뒤 간선마다 다시 잼


func _land_runs(n0: int, n1: int, n: int, at: Dictionary) -> void:
	## 다리를 못 놓는 물을 지나는 간선: 땅 위 구간만 남긴다 (물가에서 막다른 길)
	var p0 := nodes[n0]
	var p1 := nodes[n1]
	var start := -1.0
	for k in n + 1:
		var t := float(k) / n
		var dry := k < n and not is_water(p0.lerp(p1, (k + 0.5) / n))
		if dry and start < 0:
			start = t
		elif not dry and start >= 0:
			if (t - start) * p0.distance_to(p1) > 6.0:
				var a := n0 if start == 0.0 else _node(p0.lerp(p1, start))
				var b := n1 if k == n else _node(p0.lerp(p1, t))
				_edge(a, b, at)
			start = -1.0


func _split_at(p: Vector2) -> int:
	## p 를 지나는 살아 있는 간선을 찾아 쪼갬 (같은 선분이 이미 쪼갠 간선이면 그 조각을)
	for k in _ekeys(p, p):
		for id in _ehash.get(k, []):
			if not _alive[id]:
				continue
			var e: Dictionary = roads[id]
			if Geometry2D.get_closest_point_to_segment(p, nodes[e.n0], nodes[e.n1]).distance_to(p) < 0.05:
				return _split(id, p)
	return _node(p)


func _polyline(pts: PackedVector2Array, at: Dictionary) -> void:
	pts = _simplify(pts, 0.6)
	for i in pts.size() - 1:
		_seg(pts[i], pts[i + 1], at)


static func _simplify(pts: PackedVector2Array, tol: float) -> PackedVector2Array:
	## 거의 곧은 점은 뺀다 (곧은 길 = 간선 하나 → 노드·간선 수 줄고 부지가 길게 들어감)
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	var anchor := 0
	for i in range(2, pts.size()):
		for k in range(anchor + 1, i):
			if Geometry2D.get_closest_point_to_segment(pts[k], pts[anchor], pts[i]).distance_to(pts[k]) > tol:
				out.append(pts[i - 1])
				anchor = i - 1
				break
	out.append(pts[pts.size() - 1])
	return out


# ---------- 큰길 ----------


func _avenues() -> void:
	## 정의의 큰길 꺾은선 → 잘게 나눠 굽힘. 원점 150m 안·straight·다리는 곧게
	var mn: float = def.identity.curve
	for av in def.avenues:
		var line := _subdivide(av.pts, PIECE)
		var pts := PackedVector2Array()
		var flat: bool = av.get("straight", false) or (av.get("bridge", false) and av.pts.size() == 2)
		for i in line.size():
			var p := line[i]
			var f := 0.0 if flat else smoothstep(150.0, 400.0, p.length())
			pts.append(p + _normal_at(line, i) * _noise.get_noise_2dv(p) * mn * 1.8 * f)
		avenue_lines.append({"pts": pts, "tram": av.get("tram", false)})
		_polyline(pts, {"rh": av.get("rh", AVENUE_RH), "sw": AVENUE_SW, "cars": true, "kind": "avenue", "bridge": false, "can_bridge": av.get("bridge", false), "district": -1})


# ---------- 구역 길 ----------


func _district_streets() -> void:
	for i in districts.size():
		var dd: Dictionary = districts[i]
		var spacing: float = dd.get("street", 60.0)
		if spacing <= 0:
			continue
		var rh: float = dd.get("rh", 4.0)
		var at := {"rh": rh, "sw": 3.0 if rh >= 3.5 else 1.4, "cars": dd.get("cars", true), "kind": "street", "bridge": false, "district": i}
		match dd.get("pattern", def.identity.roads):
			"radial":
				_radial(i, dd, spacing, at)
			"organic":
				_lattice(i, dd, spacing, at, true)
			_:
				_lattice(i, dd, spacing, at, false)


func _inside(di: int, p: Vector2) -> bool:
	return absf(p.x) < half - 20 and absf(p.y) < half - 20 and district_id(p) == di and not _blocked(p)


func _lattice(di: int, dd: Dictionary, spacing: float, at: Dictionary, organic: bool) -> void:
	## 구역 방향으로 돌린 격자. organic 이면 간격 들쭉날쭉 + 길이 굽고 군데군데 끊기고 막다른 골목
	var ang := deg_to_rad(dd.get("angle", 0.0))
	var ux := Vector2(cos(ang), sin(ang))
	var uz := Vector2(-ux.y, ux.x)
	var box: Rect2 = _dbox[di]
	var c := box.get_center()
	var reach := box.size.length() / 2 + spacing
	var bend: float = dd.get("bend", 0.3 if organic else 0.0)  # 격자 구역도 살짝 굽힐 수 있음
	for axis in 2:
		var along: Vector2 = uz if axis == 0 else ux  # 선의 방향
		var across: Vector2 = ux if axis == 0 else uz  # 선을 늘어놓는 방향
		var s := -reach + rng.randf() * spacing
		if dd.get("align", false):  # 큰길과 맞물리게: 원점을 지나는 간격 spacing 의 선 위에
			var base := -c.dot(across)
			s = base + ceilf((-reach - base) / spacing) * spacing
		while s < reach:
			var o := c + across * s
			var run := PackedVector2Array()
			var t := -reach
			while t <= reach:
				var p := o + along * t
				if bend > 0:
					p += across * _noise2.get_noise_2dv(p * (1.0 if organic else 0.25)) * spacing * bend
				var ok := _inside(di, p)
				if ok and organic and _noise2.get_noise_2d(p.x * 0.6 + 99.0 * axis, p.y * 0.6) > 0.42:
					ok = false  # 군데군데 끊김 → 불규칙한 블록
				if ok:
					run.append(p)
				else:
					_run(run, at, organic)
					run = PackedVector2Array()
				t += 9.0
			_run(run, at, organic)
			s += spacing * (rng.randf_range(0.6, 1.4) if organic else 1.0)


func _run(run: PackedVector2Array, at: Dictionary, organic: bool) -> void:
	if run.size() < 3:
		return
	var pts := PackedVector2Array()  # 9m 점을 18m 로 솎음 (곡선은 유지)
	for i in range(0, run.size(), 2):
		pts.append(run[i])
	if pts[pts.size() - 1] != run[run.size() - 1]:
		pts.append(run[run.size() - 1])
	_polyline(pts, at)
	if organic:  # 막다른 골목 (걸어서만)
		var alley := {"rh": ALLEY_RH, "sw": 0.0, "cars": false, "kind": "alley", "bridge": false, "district": at.district}
		for i in range(1, pts.size() - 1):
			if rng.randf() < 0.2:
				var d := (pts[i + 1] - pts[i - 1]).normalized()
				var side := Vector2(-d.y, d.x) * (1.0 if rng.randf() < 0.5 else -1.0)
				var end := pts[i] + side.rotated(rng.randf_range(-0.5, 0.5)) * rng.randf_range(14.0, 26.0)
				if not _blocked(end) and not _blocked(pts[i].lerp(end, 0.5)):
					_seg(pts[i], end, alley)


func _radial(di: int, dd: Dictionary, spacing: float, at: Dictionary) -> void:
	## 광장 둘레 고리길 + 방사 길 (구역 씨앗점이 중심)
	var c: Vector2 = dd.at
	var r0: float = in_park(c).get("r", 20.0) + 10.0
	var spokes: int = dd.get("spokes", 10)
	var box: Rect2 = _dbox[di]
	var far := maxf(maxf(c.distance_to(box.position), c.distance_to(box.end)), maxf(c.distance_to(Vector2(box.position.x, box.end.y)), c.distance_to(Vector2(box.end.x, box.position.y))))
	var radii: Array = dd.get("rings", [])  # 고리길 반지름을 정해 줄 수 있다 (운하 양쪽 둑길 등)
	if radii.is_empty():
		var rr := r0
		while rr < far:
			radii.append(rr)
			rr += spacing * (1.0 + (rr - r0) / 500.0)
	for r in radii:
		var n := maxi(12, int(TAU * r / 20.0))
		var run := PackedVector2Array()
		for k in n + 1:
			var p: Vector2 = c + Vector2.from_angle(TAU * k / n) * r
			if _inside(di, p):
				run.append(p)
			else:
				_run(run, at, false)
				run = PackedVector2Array()
		_run(run, at, false)
	for k in spokes:
		var a := TAU * k / spokes + deg_to_rad(dd.get("angle", 0.0))
		var run := PackedVector2Array()
		var t := r0
		while t < far:
			var p: Vector2 = c + Vector2.from_angle(a) * t
			if _inside(di, p):
				run.append(p)
			elif run.size() > 2:
				break
			t += 9.0
		_run(run, at, false)
		if spokes >= 8 and k % 2 == 1:  # 바깥에서 갈라지는 길 (부채꼴이 너무 넓어지지 않게)
			var a2 := a + PI / spokes
			run = PackedVector2Array()
			t = r0 + spacing * 2.5
			while t < far:
				var p: Vector2 = c + Vector2.from_angle(a2) * t
				if _inside(di, p):
					run.append(p)
				elif run.size() > 2:
					break
				t += 9.0
			_run(run, at, false)
	_polyline(_circle(c, r0 - 4.0), at)  # 광장을 바로 두르는 길


static func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := maxi(12, int(TAU * r / 14.0))
	for k in n + 1:
		out.append(c + Vector2.from_angle(TAU * k / n) * r)
	return out


func _connect_ends() -> void:
	## 막다른 끝(골목 말고)을 앞쪽 32m 안의 길에 잇는다 → 구역 사이가 이어짐
	var deg := {}
	for id in roads.size():
		if _alive[id]:
			deg[roads[id].n0] = deg.get(roads[id].n0, 0) + 1
			deg[roads[id].n1] = deg.get(roads[id].n1, 0) + 1
	for id in roads.size():
		if not _alive[id] or roads[id].kind == "alley":
			continue
		var e: Dictionary = roads[id]
		for end in [[e.n0, e.n1], [e.n1, e.n0]]:
			if deg.get(end[0], 0) != 1:
				continue
			var p := nodes[end[0]]
			var d := (p - nodes[end[1]]).normalized()
			var best := 33.0
			var hit := Vector2.ZERO
			for k in _ekeys(p, p + d * 32.0):
				for o in _ehash.get(k, []):
					if o == id or not _alive[o]:
						continue
					var x: Variant = Geometry2D.segment_intersects_segment(p + d * 0.5, p + d * 32.0, nodes[roads[o].n0], nodes[roads[o].n1])
					if x != null and p.distance_to(x) < best:
						best = p.distance_to(x)
						hit = x
			if best < 33.0 and not is_water(p.lerp(hit, 0.5)):
				deg[end[0]] = 2
				_seg(p, hit, e)


func _finish_graph() -> void:
	## 죽은 간선·노드를 걷어내고, 원점 덩어리에 안 이어진 조각은 버린다. 간선 모양 값 계산
	var adj := {}
	for id in roads.size():
		if _alive[id]:
			adj.get_or_add(roads[id].n0, []).append(id)
			adj.get_or_add(roads[id].n1, []).append(id)
	var start := -1
	var bd := INF
	for n in adj:
		if nodes[n].length() < bd:
			bd = nodes[n].length()
			start = n
	var keep := {start: true}
	var stack := [start]
	while not stack.is_empty():
		for id in adj[stack.pop_back()]:
			for m in [roads[id].n0, roads[id].n1]:
				if not keep.has(m):
					keep[m] = true
					stack.append(m)
	var remap := {}
	var new_nodes := PackedVector2Array()
	for n in nodes.size():
		if keep.has(n):
			remap[n] = new_nodes.size()
			new_nodes.append(nodes[n])
	var new_roads := []
	for id in roads.size():
		var e: Dictionary = roads[id]
		if _alive[id] and keep.has(e.n0):
			e.n0 = remap[e.n0]
			e.n1 = remap[e.n1]
			e.erase("can_bridge")
			new_roads.append(e)
	nodes = new_nodes
	roads = new_roads
	_alive.clear()
	_ehash.clear()
	_nhash.clear()
	_adj.clear()
	node_edges.resize(nodes.size())
	for n in nodes.size():
		node_edges[n] = []
	node_r.resize(nodes.size())
	node_r.fill(0.0)
	node_h.resize(nodes.size())
	for id in roads.size():
		var e: Dictionary = roads[id]
		e.p0 = nodes[e.n0]
		e.p1 = nodes[e.n1]
		e.len = e.p0.distance_to(e.p1)
		e.dir = (e.p1 - e.p0) / maxf(e.len, 0.001)
		e.yaw = atan2(e.dir.x, e.dir.y)
		e.bridge = false
		var ns := maxi(2, ceili(e.len / 4.0))
		for k in ns:
			if is_water(e.p0.lerp(e.p1, (k + 0.5) / ns)):
				e.bridge = true
				break
		node_edges[e.n0].append(id)
		node_edges[e.n1].append(id)
		node_r[e.n0] = maxf(node_r[e.n0], e.rh)
		node_r[e.n1] = maxf(node_r[e.n1], e.rh)
		for k in _ekeys(e.p0, e.p1):
			_ehash.get_or_add(k, []).append(id)
		_rmid.append((e.p0 + e.p1) * 0.5)
		_rdir.append(e.dir)
		_rhalf.append(Vector2(e.len * 0.5, e.rh + e.sw))
	for n in nodes.size():
		node_h[n] = height(nodes[n])
		astar.add_point(n, Vector3(nodes[n].x, 0, nodes[n].y))
		transit.add_point(n, Vector3(nodes[n].x, 0, nodes[n].y))
	for e in roads:
		astar.connect_points(e.n0, e.n1)
		transit.connect_points(e.n0, e.n1)
	_bridge_chains()


func _bridge_chains() -> void:
	## 이어진 다리 간선을 한 줄로 (주탑·난간을 한 다리로 그리게)
	var used := {}
	for id in roads.size():
		if not roads[id].bridge or used.has(id):
			continue
		var chain := [id]
		used[id] = true
		for dirn in 2:  # 양쪽으로 늘림
			var cur: int = id
			var n: int = roads[id].n1 if dirn == 0 else roads[id].n0
			while true:
				var nxt := -1
				for o in node_edges[n]:
					if o != cur and roads[o].bridge and not used.has(o):
						nxt = o
				if nxt < 0:
					break
				used[nxt] = true
				chain.append(nxt)
				n = roads[nxt].n1 if roads[nxt].n0 == n else roads[nxt].n0
				cur = nxt
		var pts := []
		for k in chain:
			pts.append(roads[k].p0)
			pts.append(roads[k].p1)
		var b: Vector2 = pts[0]
		for p in pts:  # 가장 먼 두 끝
			if p.distance_to(pts[0]) > b.distance_to(pts[0]):
				b = p
		var a: Vector2 = b
		for p in pts:
			if p.distance_to(b) > a.distance_to(b):
				a = p
		bridges.append({"a": a, "b": b, "rh": roads[id].rh, "sw": roads[id].sw, "edges": chain})


# ---------- 랜드마크 · 부지 ----------


func _mark_rect(m: Dictionary) -> Rect2:
	return Rect2(m.pos - Vector2(m.size.x, m.size.z) / 2, Vector2(m.size.x, m.size.z))


func _landmarks() -> void:
	## 길 띠와 겹치지 않는 자리 (조금씩 옮겨 봄)
	for m in def.landmarks:
		var base := _mark_rect(m)
		for off in [Vector2.ZERO, Vector2(25, 0), Vector2(-25, 0), Vector2(0, 25), Vector2(0, -25), Vector2(50, 50), Vector2(-50, -50), Vector2(50, -50), Vector2(-50, 50)]:
			var r := Rect2(base.position + off, base.size)
			if is_water(r.get_center()) or is_water(r.position) or is_water(r.end) or _rect_blocked(r):
				continue
			landmarks.append({"kind": m.kind, "name": m.name, "r": r, "h": m.size.y, "color": Color(m.color), "base": 0.0})
			break


func _rect_blocked(r: Rect2) -> bool:
	## 큰길 띠(만드는 중 그래프)와 장소 앞마당에 걸리는지
	for k in road_near(r.get_center(), r.size.length() / 2 + 12):
		if not _alive[k]:
			continue
		var p0 := nodes[roads[k].n0]
		var p1 := nodes[roads[k].n1]
		var hw: float = roads[k].rh + roads[k].sw + 2.0
		if obb_hit(r.get_center(), Vector2.RIGHT, r.size / 2, (p0 + p1) / 2, (p1 - p0).normalized(), Vector2(p0.distance_to(p1) / 2, hw)):
			return true
	for rr in reserved:
		if rr.intersects(r):
			return true
	return false


func _ways() -> Array:
	## 두 갈래 노드를 지나 이어지는 간선 줄 (굽은 길 하나 = 간선 여러 개). 종류가 바뀌면 끊음
	var used := {}
	var out := []
	for pass_i in 2:  # 1: 교차로·끝에서 시작 / 2: 남은 고리(광장 둘레)
		for n in nodes.size():
			if pass_i == 0 and node_edges[n].size() == 2 and _same(node_edges[n][0], node_edges[n][1]):
				continue
			for id in node_edges[n]:
				if used.has(id):
					continue
				var way := {"nodes": [n], "edges": []}
				var cur: int = id
				var at := n
				while cur >= 0 and not used.has(cur):
					used[cur] = true
					way.edges.append(cur)
					at = roads[cur].n1 if roads[cur].n0 == at else roads[cur].n0
					way.nodes.append(at)
					var nxt := -1
					if node_edges[at].size() == 2:
						var o: int = node_edges[at][0] if node_edges[at][1] == cur else node_edges[at][1]
						if _same(o, cur):
							nxt = o
					cur = nxt
				out.append(way)
	return out


func _same(a: int, b: int) -> bool:
	return roads[a].kind == roads[b].kind and roads[a].bridge == roads[b].bridge and roads[a].rh == roads[b].rh


func _lots() -> void:
	## 길(간선 줄) 양옆으로 부지를 줄지어 놓는다 (길 띠·다른 부지·물·공원·랜드마크와 안 겹칠 때만)
	_build_rcell()
	var zcache := {}  # 구역 양식 (길마다 새로 합치지 않게)
	for way in _ways():
		var e0: Dictionary = roads[way.edges[0]]
		if e0.bridge:
			continue
		var pts := PackedVector2Array()
		for n in way.nodes:
			pts.append(nodes[n])
		var acc := PackedFloat32Array([0.0])
		for i in pts.size() - 1:
			acc.append(acc[i] + pts[i].distance_to(pts[i + 1]))
		var total: float = acc[acc.size() - 1]
		var n_first: int = way.nodes[0]
		var n_last: int = way.nodes[way.nodes.size() - 1]
		var t0: float = (node_r[n_first] + 3.5) if n_first != n_last else 0.0
		var t1: float = total - ((node_r[n_last] + 3.5) if n_first != n_last else 0.0)
		for side in [-1.0, 1.0]:
			var mid_i := pts.size() / 2
			var md := (pts[mini(mid_i, pts.size() - 1)] - pts[maxi(mid_i - 1, 0)]).normalized()
			var dz: String = district(pts[mid_i] + Vector2(md.y, -md.x) * side * (e0.rh + e0.sw + 6)).zone
			if not zcache.has(dz):
				zcache[dz] = CityDefs.zone(def, dz)
			var z: Dictionary = zcache[dz]
			var depth := rng.randf_range(z.d[0], z.d[1])
			var off: float = e0.rh + e0.sw + 0.3 + depth / 2
			var t := t0
			var k := 0  # 지금 간선 번호
			while t < t1:
				var w := rng.randf_range(z.w[0], z.w[1])
				if t + w > t1:
					w = t1 - t  # 끝은 남은 만큼 (너무 좁으면 그만)
					if w < z.w[0] * 0.7:
						break
				var tc := t + w / 2
				while k < pts.size() - 2 and acc[k + 1] < tc:
					k += 1
				var dir := (pts[k + 1] - pts[k]) / maxf(acc[k + 1] - acc[k], 0.001)
				var nrm: Vector2 = Vector2(dir.y, -dir.x) * side  # 길에서 부지 쪽
				var c: Vector2 = pts[k] + dir * (tc - acc[k]) + nrm * off
				var skip := _lot_ok(c, dir, Vector2(w, depth) / 2, way.edges[k])
				if skip == 0.0:
					_lot(c, w, depth, -nrm, dir, dz, z)
					t += w + rng.randf_range(z.gap[0], z.gap[1])
				else:
					t += skip
	_rcell.clear()


func _build_rcell() -> void:
	## 부지 검사용 촘촘한 길 해시: 길 띠(차도+인도 폭 포함)가 지나는 RCELL 칸마다 간선 id
	_rcell.clear()
	for id in roads.size():
		var e: Dictionary = roads[id]
		var wd: float = e.rh + e.sw
		var seen := {}
		var n := maxi(1, ceili(e.len / (RCELL * 0.5)))
		for i in n + 1:
			var p: Vector2 = e.p0.lerp(e.p1, float(i) / n)
			var lo := Vector2i(((p - Vector2.ONE * wd) / RCELL).floor())
			var hi := Vector2i(((p + Vector2.ONE * wd) / RCELL).floor())
			for x in range(lo.x, hi.x + 1):
				for z in range(lo.y, hi.y + 1):
					var k := Vector2i(x, z)
					if not seen.has(k):
						seen[k] = true
						_rcell.get_or_add(k, PackedInt32Array()).append(id)


func _lot_ok(c: Vector2, u: Vector2, h: Vector2, own: int) -> float:
	## 0 = 놓을 수 있음. 아니면 길 따라 얼마나 더 가서 다시 볼지 (다른 부지에 걸리면 그 부지를 지나서)
	var v := Vector2(-u.y, u.x)
	var a := u * h.x
	var b := v * h.y
	if not (_free(c) and _free(c + a + b) and _free(c - a + b) and _free(c + a - b) and _free(c - a - b)):
		return STEP
	var hr := h.length()
	# 다른 부지 먼저 (칸이 적고 자주 걸림 → 길 검사를 덜 한다)
	var key := Vector2i((c / LHASH).floor())
	for dx in range(-1, 2):
		for dzz in range(-1, 2):
			for o in _lhash.get(key + Vector2i(dx, dzz), []):
				var lh := _lh[o]
				if c.distance_squared_to(_lc[o]) > (hr + lh.x + lh.y) ** 2:
					continue
				if obb_hit(c, u, h, _lc[o], _lu[o], lh):
					var lu := _lu[o]
					var far := (_lc[o] - c).dot(u) + absf(lu.dot(u)) * lh.x + absf(lu.x * -u.y + lu.y * u.x) * lh.y
					return maxf(STEP, h.x + far)  # 막은 부지의 길 방향 끝까지 건너뛴다
	var lo := Vector2i(((c - Vector2.ONE * hr) / RCELL).floor())
	var hi := Vector2i(((c + Vector2.ONE * hr) / RCELL).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			for k in _rcell.get(Vector2i(x, z), PackedInt32Array()):
				if k == own:
					continue
				var rh2 := _rhalf[k]
				if c.distance_squared_to(_rmid[k]) > (hr + rh2.x + rh2.y) ** 2:
					continue
				if obb_hit(c, u, h, _rmid[k], _rdir[k], rh2):
					var rd := _rdir[k]
					if absf(rd.dot(u)) > 0.5:
						return STEP  # 나란한 길(뒤쪽 길 등)은 조금씩 지나간다
					var far := (_rmid[k] - c).dot(u) + absf(rd.dot(u)) * rh2.x + absf(rd.x * -u.y + rd.y * u.x) * rh2.y
					return clampf(h.x + far, STEP, 30.0)  # 가로지르는 길은 건너편까지
	for m in landmarks:
		var mr: Rect2 = m.r.grow(3)
		if c.distance_to(mr.get_center()) < hr + mr.size.length() / 2 and obb_hit(c, u, h, mr.get_center(), Vector2.RIGHT, mr.size / 2):
			return STEP
	return 0.0


func _lot(c: Vector2, w: float, depth: float, front: Vector2, u: Vector2, zone: String, z: Dictionary) -> void:
	var floors := maxi(1, roundi(rng.randi_range(z.floors[0], z.floors[1]) * def.identity.height_mul))
	var roofs: Array = def.identity.roofs
	var store: bool = rng.randf() < z.store
	var v := Vector2(-u.y, u.x)
	var hs: Array[float] = []  # 비탈: 몸통은 가장 낮은 모서리부터(기초), 1층 바닥은 가장 높은 모서리
	for q in [c + u * w / 2 + v * depth / 2, c - u * w / 2 + v * depth / 2, c + u * w / 2 - v * depth / 2, c - u * w / 2 - v * depth / 2]:
		hs.append(height(q))
	var base: float = hs.min()
	var top: float = hs.max()
	var enter := "fade"
	if store and top - base < 0.4 and rng.randf() < 0.35 and w > 5.5 and depth > 5.5:
		enter = "seamless"
	lots.append(
		{
			"c": c,
			"w": w,
			"d": depth,
			"u": u,
			"front": front,
			"yaw": atan2(front.x, front.y),
			"zone": zone,
			"floors": floors,
			"fh": z.fh,
			"h": floors * z.fh + 0.4,
			"base": base,
			"top": top,
			"wall": Color(z.walls[rng.randi() % z.walls.size()]),
			"roof": Color(roofs[rng.randi() % roofs.size()]),
			"roof_type": z.roof,
			"store": store,
			"enter": enter,
			"seed": rng.randi(),
		}
	)
	_lhash.get_or_add(Vector2i((c / LHASH).floor()), []).append(lots.size() - 1)
	_lc.append(c)
	_lu.append(u)
	_lh.append(Vector2(w, depth) * 0.5)
	_lmax = maxf(_lmax, Vector2(w, depth).length() * 0.5)


func _ferries() -> void:
	## 뱃길: 선착장 = 정의 위치에서 가장 가까운 교차로. 대중교통 그래프에 간선 추가
	for f in def.get("ferries", []):
		var a := nearest_node(f[0])
		var b := nearest_node(f[1])
		if a == b:
			continue
		ferries.append({"a": a, "b": b, "pa": nodes[a], "pb": nodes[b], "len": nodes[a].distance_to(nodes[b])})
		transit.connect_points(a, b)


func _index() -> void:
	for k in lots.size():
		_put(chunk_lots, chunk_of(lots[k].c), k)
	for k in roads.size():
		var e: Dictionary = roads[k]
		var n := maxi(1, ceili(e.len / (CHUNK / 2)))
		for i in n + 1:
			_put(chunk_roads, chunk_of(e.p0.lerp(e.p1, float(i) / n)), k, true)
	for k in landmarks.size():
		_put(chunk_marks, chunk_of(landmarks[k].r.get_center()), k)
	for k in parks.size():
		var pk: Dictionary = parks[k]
		var a := chunk_of(pk.at - Vector2.ONE * pk.r)
		var b := chunk_of(pk.at + Vector2.ONE * pk.r)
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				_put(chunk_parks, Vector2i(x, z), k)


func _put(dict: Dictionary, key: Vector2i, v: int, unique := false) -> void:
	var arr: Array = dict.get_or_add(key, [])
	if not unique or arr.is_empty() or arr[arr.size() - 1] != v:
		arr.append(v)


# ---------- 비교 지표 · 지도 ----------


func metrics() -> Dictionary:
	## 도시 생김새 요약 (두 도시가 충분히 다른지 테스트에 씀)
	## orient: 길 방향 엔트로피(한 방향 격자 0 ~ 제각각 1) / bend: 두 갈래 노드에서 꺾이는 평균 각(도)
	## four_way: 교차로 중 네 갈래 이상 비율 / dead: 막다른 끝 비율
	## h_mean, h_p90: 건물 높이 / relief: 높낮이 차 / water: 물 면적 비율 / alley: 걸어서만 다니는 길 비율
	var deg := PackedInt32Array()
	deg.resize(nodes.size())
	var alleys := 0
	var bins := PackedFloat32Array()
	bins.resize(18)
	var total := 0.0
	for r in roads:
		deg[r.n0] += 1
		deg[r.n1] += 1
		if r.kind == "alley":
			alleys += 1
		var a := fposmod(atan2(r.dir.y, r.dir.x), PI / 2)  # 90도로 접음 (격자는 한 칸에 몰림)
		bins[mini(int(a / (PI / 2) * 18), 17)] += r.len
		total += r.len
	var ent := 0.0
	for b in bins:
		if b > 0:
			ent -= b / total * log(b / total)
	var x3 := 0
	var x4 := 0
	var dead := 0
	var bend := 0.0
	var n2 := 0
	for n in nodes.size():
		if deg[n] >= 3:
			x3 += 1
		if deg[n] >= 4:
			x4 += 1
		if deg[n] == 1:
			dead += 1
		if deg[n] == 2:
			var e0: Dictionary = roads[node_edges[n][0]]
			var e1: Dictionary = roads[node_edges[n][1]]
			var d0: Vector2 = e0.dir if e0.n1 == n else -e0.dir
			var d1: Vector2 = e1.dir if e1.n0 == n else -e1.dir
			bend += rad_to_deg(absf(d0.angle_to(d1)))
			n2 += 1
	var hs: Array[float] = []
	for l in lots:
		hs.append(float(l.h))
	hs.sort()
	var wc := 0
	for v in _wmask:
		if v == 1 or v == 3:
			wc += 1
	var hmax := 0.0
	for h in node_h:
		hmax = maxf(hmax, h)
	return {
		"orient": ent / log(18.0),
		"bend": bend / maxf(n2, 1),
		"four_way": float(x4) / maxf(x3, 1),
		"dead": float(dead) / maxf(nodes.size(), 1),
		"h_mean": _mean(hs),
		"h_p90": hs[int(hs.size() * 0.9)] if not hs.is_empty() else 0.0,
		"relief": hmax,
		"water": float(wc) / maxf(_wmask.size(), 1),
		"alley": float(alleys) / maxf(roads.size(), 1),
	}


func _mean(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)


func debug_map(path: String) -> void:
	## 위에서 본 지도 PNG (창 없이 도시 비교용). 높이는 땅 밝기, 건물은 높을수록 진하게
	var n := int(def.size / MAP_M)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in range(0, n, 2):
		for x in range(0, n, 2):
			var p := Vector2(x, y) * MAP_M - Vector2(half, half)
			var h := height(p)
			var col := Color("3d7fc0") if h <= SEABED else Color("b9d39a").lerp(Color("8a6a40"), clampf(h / 60.0, 0, 1))
			img.fill_rect(Rect2i(x, y, 2, 2), col)
	for pk in parks:
		_map_disc(img, pk.at, pk.r, Color("8cc46e") if pk.kind == "park" else Color("e4d6b8"))
	for r in roads:
		var rc := Color("555a66")
		if r.kind == "alley":
			rc = Color("f4f1ea")
		elif r.bridge:
			rc = Color("e0b040")
		_map_line(img, r.p0, r.p1, r.rh, rc)
	for l in lots:
		_map_obb(img, l, Color(l.wall).darkened(0.15 + clampf(l.h / 80.0, 0, 1) * 0.6))
	for m in landmarks:
		var mr: Rect2 = m.r
		img.fill_rect(Rect2i(_px(mr.position), Vector2i((mr.size / MAP_M).ceil())).intersection(Rect2i(0, 0, n, n)), Color("d03030"))
	for f in ferries:
		_map_line(img, f.pa, f.pb, 1.0, Color.WHITE, 6.0)
	img.save_png(path)


func _px(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2(half, half)) / MAP_M).floor())


func _map_line(img: Image, a: Vector2, b: Vector2, hw: float, col: Color, dash := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / (MAP_M * 0.5)))
	var r := maxi(0, int(hw / MAP_M))
	var bounds := Rect2i(0, 0, img.get_width(), img.get_height())
	for i in n + 1:
		if dash > 0 and int(i * MAP_M * 0.5 / dash) % 2 == 1:
			continue
		var q := _px(a.lerp(b, float(i) / n))
		img.fill_rect(Rect2i(q - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)).intersection(bounds), col)


func _map_obb(img: Image, l: Dictionary, col: Color) -> void:
	var v := Vector2(-l.u.y, l.u.x)
	var su: float = -l.w / 2.0
	while su <= l.w / 2.0:
		var sv: float = -l.d / 2.0
		while sv <= l.d / 2.0:
			var q := _px(l.c + l.u * su + v * sv)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
				img.set_pixelv(q, col)
			sv += MAP_M * 0.7
		su += MAP_M * 0.7


func _map_disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	var q := _px(c)
	var rp := int(r / MAP_M)
	for dy in range(-rp, rp + 1):
		for dx in range(-rp, rp + 1):
			var p := q + Vector2i(dx, dy)
			if dx * dx + dy * dy <= rp * rp and p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
				img.set_pixelv(p, col)
