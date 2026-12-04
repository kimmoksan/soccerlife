extends RefCounted
## 항상 로드되는 원경: 지형(격자 메시 + 충돌, 구역별 바닥색), 물, 다리·물가 난간, 길·인도·교차로,
## 건물 몸통·지붕·랜드마크, 공원·광장, 대중교통 풍경(선착장·트램 레일·지하철 입구)과 움직이는 배·트램.
## 256m 타일마다 MultiMesh.

const CityGen := preload("res://scripts/city_gen.gd")
const CityDraw := preload("res://scripts/city_draw.gd")
const Batch := preload("res://scripts/city_batch.gd")
const TILE := 256.0
const TERRAIN_CELL := 16.0
const SINK := 0.15  # 지형을 살짝 내려 비탈에서도 길·인도 판이 땅에 안 묻히게
const PIECE := 14.0  # 비탈길은 이 길이로 잘라 땅을 따라간다
const PAVED := ["downtown", "tower", "shop", "oldtown", "industrial", "mill"]


static func terrain(c: Node3D) -> void:
	## 높이 격자 메시 + 같은 메시로 삼각형 충돌. 바닥색: 시가지는 포장, 주거지는 풀, 물 밑은 어둡게
	## Jolt 의 WorldBoundaryShape3D 는 크기 한계(기본 2km)가 있어서 쓰지 않는다
	var gen = c.gen
	var n := int((c.def.size + 800) / TERRAIN_CELL) + 1
	var off := (n - 1) / 2.0 * TERRAIN_CELL
	var paved: Color = c._c(Color("cfc8bb"))
	var grass: Color = c._c(Color(c.ident.get("ground", "9ccc7a")))
	var yard: Color = c._c(Color("a9d48a"))
	var bed: Color = c._c(Color("5f7f74"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in n:
		for x in n:
			var p := Vector2(x * TERRAIN_CELL - off, z * TERRAIN_CELL - off)
			var h: float = gen.height(p)
			var col := grass
			if h <= CityGen.SEABED:
				col = bed
			elif absf(p.x) < gen.half and absf(p.y) < gen.half:
				col = paved if gen.district(p).zone in PAVED else yard
			st.set_color(col)
			st.add_vertex(Vector3(p.x, h - SINK, p.y))
	for z in n - 1:
		for x in n - 1:
			var i := z * n + x
			for k in [i, i + 1, i + n + 1, i, i + n + 1, i + n]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = c.inst_mat(false)
	mi.name = "Terrain"
	c.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	c.add_child(body)
	if not gen.water_polys.is_empty():  # 물: 도시 전체를 덮는 판 하나 (땅은 그 위로 솟음)
		var water := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * (c.def.size + 800)
		water.mesh = pm
		water.position = Vector3(0, c.WATER_Y, 0)
		water.material_override = c.mat(Color("4f9fd6"), false)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.name = "Water"
		c.add_child(water)


static func tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


static func _batch_of(d: Dictionary, key: Vector2i) -> Batch:
	if not d.has(key):
		d[key] = Batch.new()
	return d[key]


static func build(c: Node3D) -> void:
	var gen = c.gen
	var fixed := StaticBody3D.new()  # 다리·물가 난간 (항상)
	fixed.name = "FixedBody"
	var flat := {}
	var bld := {}
	var roof := {}
	var dome := {}
	var disc := {}  # 교차로·광장·공원 원판
	var road_c: Color = c._c(Color("7a808c"))
	var alley_c: Color = c._c(Color("d9cbb0"))
	var walk_c: Color = c._c(Color("d8d4cc"))
	for poly in gen.water_polys:
		CityDraw.walls(c, poly, 0.0, bld, fixed)
	for cl in gen.narrow_water:  # 좁은 물(운하): 지형 격자보다 좁아서 물길 판을 따로 깐다
		var pts: PackedVector2Array = cl.pts
		for i in pts.size() - 1:
			var a := Vector3(pts[i].x, 0.03, pts[i].y)
			var b := Vector3(pts[i + 1].x, 0.03, pts[i + 1].y)
			_batch_of(flat, tile(pts[i])).span(a, b, cl.w, 0.02, c._c(Color("4f8fb8")))
	for br in gen.bridges:
		CityDraw.pylons(c, br, _batch_of(bld, tile((br.a + br.b) / 2)))
	for r in gen.roads:
		if r.bridge:
			CityDraw.bridge(c, r, c.BRIDGE_Y, _batch_of(bld, tile((r.p0 + r.p1) / 2)), fixed)
	c.add_child(fixed)  # 충돌 상자를 다 넣고 나서 트리에 붙인다 (붙은 몸에 넣으면 상자마다 모양을 다시 만들어 느림)
	for r in gen.roads:
		var key := tile((r.p0 + r.p1) / 2)
		var f: Batch = _batch_of(flat, key)
		if r.bridge:
			f.box(c.pt(r, r.len / 2, 0, c.BRIDGE_Y + 0.02), c.sz(r.len, r.rh * 2, 0.04), road_c, r.yaw)
			continue
		var col: Color = alley_c if r.kind == "alley" else road_c
		strip(c, f, r, 0.0, r.len, 0.0, r.rh * 2, 0.04, 0.02, col)
		if r.kind == "alley" or r.sw <= 0:
			continue
		var t0: float = _walk_cut(gen, r, r.n0)
		var t1: float = r.len - _walk_cut(gen, r, r.n1)
		if t1 > t0:
			for side in [-1.0, 1.0]:
				strip(c, f, r, t0, t1, side * (r.rh + r.sw / 2), r.sw, 0.06, 0.04, walk_c)
	for n in gen.nodes.size():  # 교차로·굽은 곳 이음 원판
		var deg: int = gen.node_edges[n].size()
		var bridge_only := true
		for e in gen.node_edges[n]:
			bridge_only = bridge_only and gen.roads[e].bridge
		if deg < 2 or bridge_only:
			continue
		var r0: float = gen.node_r[n]
		var p: Vector2 = gen.nodes[n]
		var col: Color = road_c if r0 > CityGen.ALLEY_RH else alley_c
		_batch_of(disc, tile(p)).add(Transform3D(Basis.from_scale(Vector3(r0 * 2, 0.04, r0 * 2)), c.ground(Vector3(p.x, 0, p.y)) + Vector3(0, 0.02, 0)), col)
	for pk in gen.parks:
		var p: Vector2 = pk.at
		var col: Color = c._c(Color("8cc46e" if pk.kind == "park" else "e4d6b8"))
		_batch_of(disc, tile(p)).add(Transform3D(Basis.from_scale(Vector3(pk.r * 2, 0.03, pk.r * 2)), c.ground(Vector3(p.x, 0, p.y)) + Vector3(0, 0.015, 0)), col)
	for k in gen.lots.size():
		_lot(c, k, _batch_of(bld, tile(gen.lots[k].c)), roof)
	for m in gen.landmarks:
		var key := tile(m.r.get_center())
		CityDraw.landmark(c, m, _batch_of(bld, key), _batch_of(flat, key), _batch_of(roof, key), _batch_of(dome, key))
	var tiles := {}
	for d in [flat, bld, roof, dome, disc]:
		for key in d:
			tiles[key] = true
	var bld_mm := {}
	for key in tiles:
		var node := Node3D.new()
		node.name = "Far_%d_%d" % [key.x, key.y]
		c.add_child(node)
		c.mmi(node, c.unit, flat.get(key, Batch.new()), c.inst_mat(false), 0.0, false)
		c.mmi(node, c.cyl(0.5, 0.5, 1.0), disc.get(key, Batch.new()), c.inst_mat(false), 0.0, false)
		var bm: MultiMeshInstance3D = c.mmi(node, c.unit, bld.get(key, Batch.new()), c.inst_mat(true))
		if bm:
			bld_mm[key] = bm.multimesh
		c.mmi(node, c.prism, roof.get(key, Batch.new()), c.inst_mat(true))
		c.mmi(node, c.dome, dome.get(key, Batch.new()), c.inst_mat(true, false))
	for k in c.far_ground:
		c.far_ground[k][0] = bld_mm[c.far_ground[k][0]]
	c.stats.instances_far = 0
	for d in [flat, bld, roof, dome, disc]:
		for key in d:
			c.stats.instances_far += d[key].n


static func _walk_cut(gen, r: Dictionary, n: int) -> float:
	## 인도는 교차로(세 갈래 이상)에서 모퉁이 앞까지만. 두 갈래(굽은 곳)·막다른 곳은 끝까지
	return gen.node_r[n] + r.sw if gen.node_edges[n].size() >= 3 else 0.0


static func _lot(c: Node3D, k: int, bb: Batch, roof: Dictionary) -> void:
	var l: Dictionary = c.gen.lots[k]
	var ctr: Vector2 = l.c
	var wall: Color = c._c(l.wall)
	var yaw: float = l.yaw
	var y0: float = l.base - 0.5  # 기초 (비탈 아래쪽까지)
	var top: float = l.top + l.h
	if l.enter == "seamless":  # 1층은 따로 (근처에서 실내를 열면 숨긴다)
		var gh: float = l.top + l.fh - y0
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(l.w, gh, l.d)), Vector3(ctr.x, y0 + gh / 2, ctr.y))
		c.far_ground[k] = [tile(ctr), bb.add(xf, wall), xf]
		var up: float = l.top + l.fh
		bb.box(Vector3(ctr.x, (up + top) / 2, ctr.y), Vector3(l.w, top - up, l.d), wall, yaw)
	else:
		bb.box(Vector3(ctr.x, (y0 + top) / 2, ctr.y), Vector3(l.w, top - y0, l.d), wall, yaw)
	if l.roof_type == "gable":  # 용마루는 길과 나란히 (프리즘 꼭대기 축 = 로컬 z → 90도 돌림)
		_batch_of(roof, tile(ctr)).box(Vector3(ctr.x, top + 1.0, ctr.y), Vector3(l.d + 0.6, 2.0, l.w + 0.6), c._c(l.roof), yaw + PI / 2)
	else:
		bb.box(Vector3(ctr.x, top + 0.25, ctr.y), Vector3(l.w + 0.3, 0.5, l.d + 0.3), wall.darkened(0.3), yaw)


static func strip(c: Node3D, b: Batch, r: Dictionary, t0: float, t1: float, o: float, width: float, thick: float, lift: float, col: Color) -> void:
	## 길·인도 띠: 비탈이면 PIECE 길이로 잘라 땅을 따라간다
	var n := 1
	if not c.def.hills.is_empty():
		n = maxi(1, ceili((t1 - t0) / PIECE))
	var prev: Vector3 = c.ground(c.pt(r, t0, o))
	prev.y += lift
	for i in n:
		var q: Vector3 = c.ground(c.pt(r, t0 + (t1 - t0) * (i + 1) / n, o))
		q.y += lift
		b.span(prev, q, width, thick, col)
		prev = q


# ---------- 대중교통 풍경 ----------


static func transit(c: Node3D) -> void:
	var gen = c.gen
	var tr: Array = c.ident.transit
	var deco := Batch.new()
	if "ferry" in tr:
		for f in gen.ferries:
			var a: Vector2 = f.pa
			var b: Vector2 = f.pb
			var land := []  # 물가 쪽 선착장 끝
			for e in [[a, b], [b, a]]:  # 선착장: 물 쪽으로 내민 판 + 매표소
				var dir: Vector2 = (e[1] - e[0]).normalized()
				var t := 0.0
				while t < 200.0 and not gen.is_water(e[0] + dir * t):
					t += 4.0
				var pier: Vector2 = e[0] + dir * (t + 4.0)
				land.append(pier + dir * 8.0)
				deco.box(Vector3(pier.x, 0.0, pier.y), Vector3(10, 0.5, 14), c._c(Color("a8825a")), atan2(dir.x, dir.y))
				var kiosk: Vector2 = e[0] + dir * maxf(t - 6.0, 2.0) + Vector2(dir.y, -dir.x) * 8.0
				deco.box(c.ground(Vector3(kiosk.x, 0, kiosk.y)) + Vector3(0, 1.4, 0), Vector3(3, 2.8, 3), c._c(Color("f2f0e8")))
			c.movers.append(
				{
					"node": _vehicle(c, "boat"),
					"a": Vector3(land[0].x, c.WATER_Y, land[0].y),
					"b": Vector3(land[1].x, c.WATER_Y, land[1].y),
					"t": c.rng.randf(),
					"speed": 8.0 / maxf(f.len, 1.0),
					"boat": true
				}
			)
	if "tram" in tr:
		for line in gen.avenue_lines:
			if not line.tram:
				continue
			var pts: PackedVector2Array = line.pts
			var land := PackedVector2Array()  # 물 위는 안 다님 (다리 앞에서 끝)
			for p in pts:
				if gen.is_water(p):
					break
				land.append(p)
			if land.size() < 2:
				continue
			for i in land.size() - 1:  # 레일 두 줄
				var d: Vector2 = (land[i + 1] - land[i]).normalized()
				var nrm := Vector2(d.y, -d.x)
				for o in [-2.6, -1.2, 1.2, 2.6]:
					var p0: Vector3 = c.ground(Vector3(land[i].x + nrm.x * o, 0, land[i].y + nrm.y * o))
					var p1: Vector3 = c.ground(Vector3(land[i + 1].x + nrm.x * o, 0, land[i + 1].y + nrm.y * o))
					deco.span(p0 + Vector3(0, 0.06, 0), p1 + Vector3(0, 0.06, 0), 0.12, 0.03, c._c(Color("3a3d44")))
			var a: Vector2 = land[0]
			var b: Vector2 = land[land.size() - 1]
			var dd := (b - a).normalized()
			var off := Vector2(dd.y, -dd.x) * -1.9
			c.movers.append(
				{
					"node": _vehicle(c, "tram"),
					"a": Vector3(a.x + off.x, 0, a.y + off.y),
					"b": Vector3(b.x + off.x, 0, b.y + off.y),
					"path": land,
					"t": c.rng.randf(),
					"speed": 9.0 / maxf(a.distance_to(b), 1.0),
					"boat": false
				}
			)
	if "metro" in tr:  # 큰길 교차로 몇 곳에 지하철 입구
		for n in gen.nodes.size():
			var avenues := 0
			for e in gen.node_edges[n]:
				if gen.roads[e].kind == "avenue":
					avenues += 1
			if avenues >= 3 and n % 3 == 0:
				var e0: Dictionary = gen.roads[gen.node_edges[n][0]]
				var t: float = gen.node_r[n] + 4.0 if e0.n0 == n else e0.len - gen.node_r[n] - 4.0
				var p: Vector3 = c.ground(c.pt(e0, t, e0.rh + e0.sw * 0.5))
				if p.y > CityGen.SEABED:
					deco.box(p + Vector3(0, 1.2, 0), Vector3(2.0, 2.4, 3.2), c._c(Color("2c6fd1")), e0.yaw)
					deco.box(p + Vector3(0, 2.8, 0), Vector3(0.2, 1.2, 1.2), c._c(Color("f5f5f0")), e0.yaw)
	c.mmi(c, c.unit, deco, c.inst_mat(true))


static func _vehicle(c: Node3D, kind: String) -> Node3D:
	var parts := {
		"boat":
		[
			[Vector3(5, 1.6, 16), "f2f0e8", Vector3(0, 0.8, 0)],
			[Vector3(4.2, 1.6, 9), "2c6fd1", Vector3(0, 2.4, 0)],
			[Vector3(1, 2, 1), "e8505b", Vector3(0, 4.0, 1)]
		],
		"tram":
		[[Vector3(2.4, 2.6, 22), "e8505b", Vector3(0, 1.6, 0)], [Vector3(2.45, 0.9, 21), "f5f5f0", Vector3(0, 2.2, 0)]],
	}
	var n := Node3D.new()
	c.add_child(n)
	for part in parts[kind]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		mi.position = part[2]
		mi.material_override = c.mat(Color(part[1]))
		n.add_child(mi)
	return n
