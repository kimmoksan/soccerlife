extends Node3D
## 도시 생성: 땅·도로·인도·횡단보도·도로변 건물·가로수·가로등·벤치·행인.
## main.PLACES 의 장소 건물과 그 앞마당(입구~큰길)은 비워 둔다.
## 반복 소품(나무·가로등·창문·차선)은 MultiMesh 로 묶어 드로우콜을 줄인다.
## 사용: CityScript.new().build(main)

const SIDEWALK := 3.0
const EDGE := 92.0  # 도로 끝
const V_ROADS := [-64.0, 0.0, 64.0]  # 세로 도로 x
const H_ROADS := [-58.0, 0.0, 56.0]  # 가로 도로 z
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
const WALLS := {
	"house": ["f6ead2", "fbf6ee", "dfe9f2", "f4d9d4", "e8f0d8", "f2dfb8"],
	"shop": ["e9dcc6", "d9c4a8", "c9d3dc", "e6cfc0", "bcc9b6", "efe5d3", "d6b9a3"],
	"downtown": ["8fb4d9", "c9ccd4", "e7d6b8", "a9c7c0", "d8a7a0", "f0efe9", "9ea8c6"],
}
const ROOFS := ["c0503a", "8a4b3a", "4f6d8f", "5e7d5a", "9a6b4f"]
const BRIGHT := ["e8505b", "f2a541", "3fa7d6", "59c3a5", "9b6cd1", "f6d55c", "ef7fb4"]
const SHIRTS := ["e86a5c", "4aa3df", "f2c14e", "7bc47f", "b58bd6", "f5f5f0", "38404f", "e99a5a"]
const HAIRS := ["2b2018", "5a3a22", "d9b25a", "1a1a1a", "8a5a3c"]
const WALKERS := 14

var main: Node3D
var rh: float  # 도로 반폭 (main.ROAD_HALF)
var front_off: float  # 도로 중심 → 건물 앞면
var rng := RandomNumberGenerator.new()
var roads: Array = []  # {v: 세로냐, c: 중심 좌표}
var lots: Array[Rect2] = []  # 지은 건물 바닥 (x, z)
var blocked: Array[Rect2] = []  # 장소 건물 + 앞마당
var paths: Array[Rect2] = []  # 장소 입구 → 큰길
var walkers: Array = []
var _body := StaticBody3D.new()
var _mats := {}
var _mm := {}


func build(m: Node3D) -> Node3D:
	main = m
	name = "City"
	rh = m.ROAD_HALF
	front_off = rh + SIDEWALK + 0.5
	rng.seed = 7
	m.add_child(self)
	add_child(_body)
	for x in V_ROADS:
		roads.append({"v": true, "c": x})
	for z in H_ROADS:
		roads.append({"v": false, "c": z})
	for p in m.PLACES:
		var s: Vector3 = p.size
		var c: Vector3 = p.pos
		blocked.append(Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z).grow(3))
		var near := c.x - signf(c.x) * s.x / 2  # 입구 쪽 면
		blocked.append(Rect2(minf(0, c.x), c.z - s.z / 2 - 3.5, absf(c.x), s.z + 7))
		paths.append(Rect2(minf(0, near), c.z - 1.5, absf(near), 3))
	_setup_groups()
	_ground()
	_roads()
	_buildings()
	_street_props()
	_scatter_trees()
	_flush_groups()
	_walkers()
	return self


func _process(delta: float) -> void:
	for w in walkers:
		var n: Node3D = w.node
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


# ---------- 도로 ----------


func _pt(r: Dictionary, t: float, o: float) -> Vector3:
	## 도로 기준 좌표(진행 t, 옆 o) → 월드
	return Vector3(r.c + o, 0, t) if r.v else Vector3(t, 0, r.c + o)


func _size(r: Dictionary, along: float, across: float, h: float) -> Vector3:
	return Vector3(across, h, along) if r.v else Vector3(along, h, across)


func _segments(r: Dictionary, trim: float) -> Array:
	## 교차로 사이 구간 [a, b] (교차로 쪽은 trim 만큼 깎음)
	var cuts: Array = [-EDGE]
	cuts.append_array(H_ROADS if r.v else V_ROADS)
	cuts.append(EDGE)
	var out := []
	for i in cuts.size() - 1:
		var a: float = cuts[i] + (trim if i > 0 else 0.0)
		var b: float = cuts[i + 1] - (trim if i < cuts.size() - 2 else 0.0)
		if b > a:
			out.append([a, b])
	return out


func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	_add(plane, Color("9ccc7a"), Vector3.ZERO, false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func _roads() -> void:
	var flat := Basis(Vector3.UP, PI / 2)
	for r in roads:
		_box(
			_size(r, EDGE * 2, rh * 2, 0.04),
			Color("7a808c"),
			_pt(r, 0, 0) + Vector3(0, 0.02, 0),
			false
		)
		# 세로 도로 인도는 교차로 모퉁이까지 덮고, 가로 도로 인도는 그 바깥에서 시작
		for seg in _segments(r, rh if r.v else rh + SIDEWALK):
			for side in [-1.0, 1.0]:
				var l: float = seg[1] - seg[0]
				_box(
					_size(r, l, SIDEWALK, 0.06),
					Color("d8d4cc"),
					_pt(r, (seg[0] + seg[1]) / 2, side * (rh + SIDEWALK / 2)) + Vector3(0, 0.03, 0),
					false
				)
		var basis := Basis() if r.v else flat
		for seg in _segments(r, rh + SIDEWALK + 0.5):
			var t: float = seg[0] + 1.5
			while t < seg[1] - 1.5:
				_inst("dash", Transform3D(basis, _pt(r, t, 0) + Vector3(0, 0.045, 0)))
				t += 5.0
		for cross in H_ROADS if r.v else V_ROADS:
			for side in [-1.0, 1.0]:
				var t: float = cross + side * (rh + SIDEWALK / 2)
				var o := -rh + 0.7
				while o < rh - 0.5:
					_inst("stripe", Transform3D(basis, _pt(r, t, o) + Vector3(0, 0.045, 0)))
					o += 1.1


# ---------- 건물 ----------


func _zone(p: Vector3) -> String:
	if absf(p.x) < 26 and absf(p.z) < 24:
		return "downtown"  # 번화가: 중앙 교차로
	if (p.x < 0 and p.z > 0) or absf(p.x) > 66 or p.z > 58:
		return "house"  # 주거지: 집 주변 + 도시 외곽
	return "shop"  # 상업지구


func _free(rect: Rect2) -> bool:
	for r in roads:
		var c: float = r.c
		var lane := Rect2(c - front_off + 0.1, -999, (front_off - 0.1) * 2, 1998)
		if not r.v:
			lane = Rect2(-999, c - front_off + 0.1, 1998, (front_off - 0.1) * 2)
		if rect.intersects(lane):
			return false
	for b in blocked:
		if rect.intersects(b):
			return false
	for l in lots:
		if rect.intersects(l.grow(0.3)):
			return false
	return true


func _buildings() -> void:
	for r in roads:
		for seg in _segments(r, front_off + 0.5):
			for side in [-1.0, 1.0]:
				var t: float = seg[0]
				while t < seg[1] - 5:
					var zone := _zone(_pt(r, t + 4, side * (front_off + 4)))
					var w := rng.randf_range(6, 8.5) if zone == "house" else rng.randf_range(7, 11)
					w = minf(w, seg[1] - t)
					if w < 5 or not _try_lot(r, t, w, side, zone):
						t += 2.0
						continue
					t += (
						w
						+ (
							rng.randf_range(1.5, 3.5)
							if zone == "house"
							else rng.randf_range(0, 0.8)
						)
					)


func _try_lot(r: Dictionary, t: float, w: float, side: float, zone: String) -> bool:
	var want := rng.randf_range(6, 8) if zone == "house" else rng.randf_range(8, 12)
	for d in [want, 5.0]:
		var c := _pt(r, t + w / 2, side * (front_off + d / 2))
		var s := _size(r, w, d, 0)
		var rect := Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z)
		if _free(rect):
			lots.append(rect)
			var front := -_pt({"v": r.v, "c": 0.0}, 0, side).normalized()
			var along := Vector3(0, 0, 1) if r.v else Vector3(1, 0, 0)
			call("_" + zone, c, s, w, d, front, along)
			return true
	return false


func _face(c: Vector3, d: float, front: Vector3) -> Transform3D:
	## 건물 앞면 가운데 기준 좌표계 (x: 앞면 가로, y: 위, z: 바깥)
	return Transform3D(Basis(Vector3.UP, atan2(front.x, front.z)), c + front * d / 2)


func _house(c: Vector3, s: Vector3, w: float, d: float, front: Vector3, along: Vector3) -> void:
	var h := rng.randf_range(4.6, 6.6)
	_body_box(c, Vector3(s.x, h, s.z), Color(WALLS.house[rng.randi() % WALLS.house.size()]))
	var roof := PrismMesh.new()
	roof.size = Vector3(d + 0.8, 2.0, w + 0.6)
	var mi := _add(roof, Color(ROOFS[rng.randi() % ROOFS.size()]), c + Vector3(0, h + 1.0, 0))
	mi.rotation.y = atan2(along.x, along.z)
	var f := _face(c, d, front)
	var door_x := rng.randf_range(-w / 4, w / 4)
	_box(Vector3(1.1, 2.0, 0.16), Color("8a5a3c"), f * Vector3(door_x, 1.0, 0.04), true, f.basis)
	for y in [1.7, 4.2] if h > 5.6 else [1.7]:
		var x := -w / 2 + 1.3
		while x < w / 2 - 0.9:
			if y > 2 or absf(x - door_x) > 1.3:
				_window(f, x, y, Vector3(1.0, 1.1, 1))
			x += 2.1


func _shop(c: Vector3, s: Vector3, w: float, d: float, front: Vector3, _along: Vector3) -> void:
	var floors := rng.randi_range(2, 4)
	var h := floors * 3.2 + 0.4
	var wall := Color(WALLS.shop[rng.randi() % WALLS.shop.size()])
	_body_box(c, Vector3(s.x, h, s.z), wall)
	_box(Vector3(s.x + 0.3, 0.5, s.z + 0.3), wall.darkened(0.3), c + Vector3(0, h + 0.25, 0))
	var f := _face(c, d, front)
	_storefront(f, w)
	for fl in range(1, floors):
		var x := -w / 2 + 1.4
		while x < w / 2 - 1.0:
			_window(f, x, fl * 3.2 + 1.6, Vector3(1.1, 1.3, 1))
			x += 2.3


func _downtown(c: Vector3, s: Vector3, w: float, d: float, front: Vector3, _along: Vector3) -> void:
	var floors := rng.randi_range(4, 8)
	var h := floors * 3.2 + 0.6
	var wall := Color(WALLS.downtown[rng.randi() % WALLS.downtown.size()])
	_body_box(c, Vector3(s.x, h, s.z), wall)
	_box(Vector3(s.x + 0.3, 0.6, s.z + 0.3), wall.darkened(0.35), c + Vector3(0, h + 0.3, 0))
	var f := _face(c, d, front)
	_storefront(f, w)
	for fl in range(1, floors):  # 통유리 띠창
		_inst(
			"glass",
			(
				f
				* Transform3D(
					Basis.from_scale(Vector3(w - 1.2, 1.5, 0.1)), Vector3(0, fl * 3.2 + 1.7, 0.03)
				)
			)
		)
	# 세로 돌출 간판
	var color := Color(BRIGHT[rng.randi() % BRIGHT.size()])
	var sx := (w / 2 - 0.8) * (1 if rng.randf() < 0.5 else -1)
	_box(Vector3(0.3, 4.4, 1.1), color, f * Vector3(sx, 6.6, 0.7), true, f.basis)
	var txt: String = SHOPS[rng.randi() % SHOPS.size()]
	for side in [1.0, -1.0]:  # 돌출 간판 양면에 세로 글씨
		var lf := (
			f * Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(sx + side * 0.17, 6.6, 0.7))
		)
		_label("\n".join(_chars(txt)), lf, Color.WHITE, 0.011)
	if floors >= 6 and rng.randf() < 0.6:  # 옥상 광고판
		var bc := Color(BRIGHT[rng.randi() % BRIGHT.size()])
		var bf := f * Transform3D(Basis(), Vector3(0, h + 2.0, -1.0))
		_box(Vector3(w * 0.7, 2.4, 0.3), bc, bf.origin, true, f.basis)
		_label(
			SHOPS[rng.randi() % SHOPS.size()],
			bf * Transform3D(Basis(), Vector3(0, 0, 0.17)),
			Color.WHITE,
			0.03
		)


func _chars(s: String) -> PackedStringArray:
	var out := PackedStringArray()
	for ch in s:
		out.append(ch)
	return out


func _storefront(f: Transform3D, w: float) -> void:
	## 1층 가게: 쇼윈도 + 차양 + 간판
	_inst(
		"glass",
		f * Transform3D(Basis.from_scale(Vector3(w * 0.8, 2.0, 0.1)), Vector3(0, 1.25, 0.03))
	)
	var awning := Color(BRIGHT[rng.randi() % BRIGHT.size()])
	_box(Vector3(w * 0.9, 0.28, 1.3), awning, f * Vector3(0, 2.75, 0.65), true, f.basis)
	_box(Vector3(w * 0.75, 0.85, 0.16), Color("fbf7ec"), f * Vector3(0, 3.55, 0.08), true, f.basis)
	_label(
		SHOPS[rng.randi() % SHOPS.size()],
		f * Transform3D(Basis(), Vector3(0, 3.55, 0.18)),
		awning.darkened(0.25),
		0.011
	)


func _window(f: Transform3D, x: float, y: float, scale: Vector3) -> void:
	var key := "win_lit" if rng.randf() < 0.25 else "win"
	_inst(key, f * Transform3D(Basis.from_scale(scale), Vector3(x, y, 0.03)))


func _body_box(c: Vector3, s: Vector3, color: Color) -> void:
	_box(s, color, c + Vector3(0, s.y / 2, 0))
	_collide(c + Vector3(0, s.y / 2, 0), s)


func _label(text: String, xf: Transform3D, color: Color, px: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = main.font
	l.font_size = 64
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 0
	l.line_spacing = -18
	l.transform = xf
	add_child(l)


# ---------- 소품 ----------


func _street_props() -> void:
	## 연석 쪽 한 줄: 나무 · 가로등 · 나무 · 벤치(상가) 반복
	for r in roads:
		var along := Vector3(0, 0, 1) if r.v else Vector3(1, 0, 0)
		var bench_yaw := atan2(-along.z, along.x)
		for seg in _segments(r, front_off + 1.0):
			for side in [-1.0, 1.0]:
				var t: float = seg[0] + 2.0
				var k := 0
				while t < seg[1] - 1.0:
					var p := _pt(r, t, side * (rh + 0.9))
					if _clear(p, 1.5):
						match k % 4:
							1:
								_lamp(_pt(r, t, side * (rh + 0.5)))
							3 when _zone(p) != "house":
								_bench(p, bench_yaw, -_pt({"v": r.v, "c": 0.0}, 0, side))  # 등받이는 차도 쪽
							_:
								_tree(p, 0.9)
					k += 1
					t += 6.0


func _scatter_trees() -> void:
	## 블록 안쪽 공원·도시 외곽 숲
	for i in 420:
		var p := Vector3(rng.randf_range(-140, 140), 0, rng.randf_range(-140, 140))
		if _free(Rect2(p.x - 2, p.z - 2, 4, 4)):
			_tree(p, rng.randf_range(0.9, 1.4))


func _clear(p: Vector3, margin: float) -> bool:
	for r in paths:
		if r.grow(margin).has_point(Vector2(p.x, p.z)):
			return false
	return true


func _tree(p: Vector3, scale: float) -> void:
	var s := scale * rng.randf_range(0.85, 1.15)
	_inst(
		"trunk", Transform3D(Basis.from_scale(Vector3.ONE * scale), p + Vector3(0, 1.2 * scale, 0))
	)
	_inst(
		"crown%d" % (rng.randi() % 3),
		Transform3D(Basis.from_scale(Vector3.ONE * s), p + Vector3(0, 2.4 * scale + 1.1 * s, 0))
	)
	_collide(p + Vector3(0, 1, 0), Vector3(0.6, 2, 0.6))


func _lamp(p: Vector3) -> void:
	_inst("pole", Transform3D(Basis(), p + Vector3(0, 2.2, 0)))
	_inst("lamp", Transform3D(Basis(), p + Vector3(0, 4.45, 0)))
	_collide(p + Vector3(0, 1.5, 0), Vector3(0.3, 3, 0.3))


func _bench(p: Vector3, yaw: float, back: Vector3) -> void:
	var b := Basis(Vector3.UP, yaw)
	_inst("seat", Transform3D(b, p + Vector3(0, 0.45, 0)))
	_inst("bench_back", Transform3D(b, p + back * 0.22 + Vector3(0, 0.78, 0)))
	_inst("bench_leg", Transform3D(b, p + Vector3(0, 0.2, 0)))
	_collide(p + Vector3(0, 0.4, 0), Vector3(0.6, 0.8, 0.6))


func _walkers() -> void:
	## 인도 위를 왕복하는 행인. 번화가·큰길 위주.
	var tries := 0
	while walkers.size() < WALKERS and tries < 300:
		tries += 1
		var r: Dictionary = _pick_road()
		var segs := _segments(r, front_off + 1.0)
		var seg: Array = segs[rng.randi() % segs.size()]
		if seg[1] - seg[0] < 12:
			continue
		var o := (rh + 2.0) * (1 if rng.randf() < 0.5 else -1)
		var a := _pt(r, seg[0] + 1, o)
		var b := _pt(r, seg[1] - 1, o)
		var start := a.lerp(b, rng.randf())
		var shirt := Color(SHIRTS[rng.randi() % SHIRTS.size()])
		var hair := Color(HAIRS[rng.randi() % HAIRS.size()])
		walkers.append(
			{
				"node": main._make_chibi(self, start, shirt, hair),
				"a": a,
				"b": b,
				"fwd": rng.randf() < 0.5,
				"speed": rng.randf_range(1.0, 1.6),
				"phase": rng.randf() * TAU
			}
		)


func _pick_road() -> Dictionary:
	var main_roads := roads.filter(func(r): return r.c == 0.0)
	return (
		main_roads[rng.randi() % main_roads.size()]
		if rng.randf() < 0.75
		else roads[rng.randi() % roads.size()]
	)


# ---------- 그리기 유틸 ----------


func _mat(color: Color, outline: bool) -> Material:
	var key := "%s%s" % [color.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = main._toon(color, outline)
	return _mats[key]


func _add(mesh: Mesh, color: Color, pos: Vector3, outline := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, outline)
	mi.position = pos
	add_child(mi)
	return mi


func _box(
	size: Vector3, color: Color, pos: Vector3, outline := true, basis := Basis()
) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := _add(b, color, pos, outline)
	mi.basis = basis
	return mi


func _collide(center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = center
	_body.add_child(cs)


func _group(key: String, mesh: Mesh, color: String, outline: bool) -> void:
	_mm[key] = {"mesh": mesh, "color": Color(color), "outline": outline, "xf": []}


func _setup_groups() -> void:
	# 외곽선은 원점 기준으로 부풀리므로, 외곽선 있는 그룹은 균일 배율만 쓴다
	var dash := BoxMesh.new()
	dash.size = Vector3(0.22, 0.01, 2.2)
	_group("dash", dash, "f4f1ea", false)
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.6, 0.01, 2.6)
	_group("stripe", stripe, "f4f1ea", false)
	var unit := BoxMesh.new()
	_group("win", unit, "4a6a92", false)
	_group("win_lit", unit, "bfe0f2", false)
	_group("glass", unit, "34506e", false)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.26
	trunk.height = 2.4
	_group("trunk", trunk, "8a5a3c", true)
	var crown := SphereMesh.new()
	crown.radius = 1.4
	crown.height = 2.6
	for i in 3:
		_group("crown%d" % i, crown, ["6cbf5e", "559f4f", "7fcf6a"][i], true)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.09
	pole.height = 4.4
	_group("pole", pole, "4b5260", true)
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.5, 0.22, 0.5)
	_group("lamp", lamp, "fff0b3", true)
	var seat := BoxMesh.new()
	seat.size = Vector3(1.6, 0.12, 0.5)
	_group("seat", seat, "b07a4a", true)
	var back := BoxMesh.new()
	back.size = Vector3(1.6, 0.4, 0.1)
	_group("bench_back", back, "b07a4a", true)
	var leg := BoxMesh.new()
	leg.size = Vector3(1.3, 0.4, 0.35)
	_group("bench_leg", leg, "4b5260", false)


func _inst(key: String, xf: Transform3D) -> void:
	_mm[key].xf.append(xf)


func _flush_groups() -> void:
	for key in _mm:
		var g: Dictionary = _mm[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g.mesh
		mm.instance_count = g.xf.size()
		for i in g.xf.size():
			mm.set_instance_transform(i, g.xf[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat(g.color, g.outline)
		add_child(mmi)
