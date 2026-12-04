extends RefCounted
## 항상 로드되는 원경: 지형(휜 격자 메시 + 충돌), 물, 다리·물가 난간, 길·인도, 건물 몸통·지붕·랜드마크,
## 대중교통 풍경(선착장·트램 레일·지하철 입구)과 움직이는 배·트램. 256m 타일마다 MultiMesh.
## 좌표는 전부 설계 좌표로 넣고, city_batch 가 휜 월드로 옮긴다.

const CityGen := preload("res://scripts/city_gen.gd")
const CityDraw := preload("res://scripts/city_draw.gd")
const Batch := preload("res://scripts/city_batch.gd")
const TILE := 256.0
const TERRAIN_CELL := 16.0
const SINK := 0.15  # 지형을 살짝 내려 비탈에서도 길·인도 판이 땅에 안 묻히게
const WATER_TILE := 32.0
const PIECE := 14.0  # 비탈·휜 길은 이 길이로 잘라 땅을 따라간다


static func terrain(c: Node3D) -> void:
	## 설계 좌표 격자에 높이를 매기고 휜 자리로 옮긴 메시. 충돌은 같은 메시(삼각형)로
	## (높이맵 충돌은 월드 정사각 격자가 필요해서 휜 도시와 안 맞는다)
	## Jolt 의 WorldBoundaryShape3D 는 크기 한계(기본 2km)가 있어서 쓰지 않는다
	var gen = c.gen
	var n := int((c.def.size + 800) / TERRAIN_CELL) + 1
	var off := (n - 1) / 2.0 * TERRAIN_CELL
	var vs := PackedVector3Array()
	vs.resize(n * n)
	for z in n:
		for x in n:
			var p := Vector2(x * TERRAIN_CELL - off, z * TERRAIN_CELL - off)
			var w: Vector2 = gen.warp(p)
			vs[z * n + x] = Vector3(w.x, gen.height(p) - SINK, w.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in vs:
		st.add_vertex(v)
	for z in n - 1:
		for x in n - 1:
			var i := z * n + x
			for k in [i, i + 1, i + n + 1, i, i + n + 1, i + n]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = c.mat(Color(c.ident.get("ground", "9ccc7a")), false)
	mi.name = "Terrain"
	c.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	c.add_child(body)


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
	c.add_child(fixed)
	var flat := {}
	var bld := {}
	var roof := {}
	var dome := {}
	var road_c: Color = c._c(Color("7a808c"))
	var alley_c: Color = c._c(Color("d9cbb0"))
	var walk_c: Color = c._c(Color("d8d4cc"))
	var water_c: Color = c._c(Color("4f9fd6"))
	var cuts: Array = []  # 물가 난간을 비울 곳 (다리·길)
	for r in gen.roads:
		cuts.append(gen.road_rect(r))
	for w in gen.water:  # 물: 타일로 깔아서 휜 물가를 따라간다
		var y: float = w.position.y
		while y < w.end.y:
			var x: float = w.position.x
			var th := minf(WATER_TILE, w.end.y - y)
			while x < w.end.x:
				var tw := minf(WATER_TILE, w.end.x - x)
				var ctr := Vector2(x + tw / 2, y + th / 2)
				_batch_of(flat, tile(ctr)).box(
					Vector3(ctr.x, c.WATER_Y, ctr.y), Vector3(tw + 0.5, 0.02, th + 0.5), water_c
				)
				x += WATER_TILE
			y += WATER_TILE
		CityDraw.walls(c, w, cuts, 0.0, _batch_of(bld, tile(w.get_center())), fixed)
	for cn in gen.canals:  # 운하: 땅 위 물길 + 양옆 난간 (길이 지나는 곳은 다리)
		_batch_of(flat, tile(cn.get_center())).box(
			Vector3(cn.get_center().x, 0.04, cn.get_center().y),
			Vector3(cn.size.x, 0.02, cn.size.y),
			c._c(Color("4f8fb8"))
		)
		var roads_over := []
		for r in gen.roads:
			if gen.road_rect(r).intersects(cn):
				roads_over.append(gen.road_rect(r))
		CityDraw.walls(c, cn, roads_over, 0.0, _batch_of(bld, tile(cn.get_center())), fixed)
		_canal_floor(c, cn, roads_over, fixed)
	for r in gen.roads:
		var rr: Rect2 = gen.road_rect(r)
		var key := tile(rr.get_center())
		var f: Batch = _batch_of(flat, key)
		if r.bridge:
			CityDraw.bridge(c, r, c.BRIDGE_Y, _batch_of(bld, key), fixed)
			f.box(
				c.pt(r, (r.a + r.b) / 2.0, 0, c.BRIDGE_Y + 0.02),
				c.sz(r, r.b - r.a, r.rh * 2, 0.04),
				road_c
			)
			continue
		var col: Color = alley_c if r.kind == "alley" else road_c
		strip(c, f, r, r.a - r.rh, r.b + r.rh, 0.0, r.rh * 2, 0.04, 0.02, col)
		# 세로 길 인도는 교차로 모퉁이까지 덮고, 가로 길 인도는 그 바깥에서 시작
		var t0: float = r.a + (gen.node_rh[r.n0].x if r.v else gen.node_rh[r.n0].y + r.sw)
		var t1: float = r.b - (gen.node_rh[r.n1].x if r.v else gen.node_rh[r.n1].y + r.sw)
		if t1 > t0 and r.kind != "alley":
			for side in [-1.0, 1.0]:
				strip(c, f, r, t0, t1, side * (r.rh + r.sw / 2), r.sw, 0.06, 0.04, walk_c)
	var hilly: bool = not c.def.hills.is_empty()
	for b in gen.blocks:
		var br: Rect2 = b.r
		var col := {"lots": "cfc8bb", "park": "8cc46e", "plaza": "e4d6b8"}[b.kind] as String
		if b.kind == "lots" and b.zone in ["house", "villa", "apartment", "terrace"]:
			col = "a9d48a"
		if hilly and absf(gen.height(br.position) - gen.height(br.end)) > 0.6:
			continue  # 비탈 블록은 지형 그대로
		var y: float = gen.height(br.get_center())
		_batch_of(flat, tile(br.get_center())).box(
			Vector3(br.get_center().x, y + 0.015, br.get_center().y),
			Vector3(br.size.x, 0.03, br.size.y),
			c._c(Color(col))
		)
	for k in gen.lots.size():
		_lot(c, k, _batch_of(bld, tile(gen.lots[k].r.get_center())), roof)
	for m in gen.landmarks:
		var key := tile(m.r.get_center())
		CityDraw.landmark(
			c,
			m,
			_batch_of(bld, key),
			_batch_of(flat, key),
			_batch_of(roof, key),
			_batch_of(dome, key)
		)
	var tiles := {}
	for d in [flat, bld, roof, dome]:
		for key in d:
			tiles[key] = true
	var bld_mm := {}
	for key in tiles:
		var node := Node3D.new()
		node.name = "Far_%d_%d" % [key.x, key.y]
		c.add_child(node)
		c.mmi(node, c.unit, flat.get(key, Batch.new()), c.inst_mat(false), 0.0, false)
		var bm: MultiMeshInstance3D = c.mmi(
			node, c.unit, bld.get(key, Batch.new()), c.inst_mat(true)
		)
		if bm:
			bld_mm[key] = bm.multimesh
		c.mmi(node, c.prism, roof.get(key, Batch.new()), c.inst_mat(true))
		c.mmi(node, c.dome, dome.get(key, Batch.new()), c.inst_mat(true, false))
	for k in c.far_ground:
		c.far_ground[k][0] = bld_mm[c.far_ground[k][0]]
	c.stats.instances_far = 0
	for d in [flat, bld, roof, dome]:
		for key in d:
			c.stats.instances_far += d[key].n


static func _lot(c: Node3D, k: int, bb: Batch, roof: Dictionary) -> void:
	var l: Dictionary = c.gen.lots[k]
	var lr: Rect2 = l.r
	var ctr := lr.get_center()
	var wall: Color = c._c(l.wall)
	var y0: float = l.base - 0.5  # 기초 (비탈 아래쪽까지)
	var top: float = l.top + l.h
	if l.enter == "seamless":  # 1층은 따로 (근처에서 실내를 열면 숨긴다)
		var gh: float = l.top + l.fh - y0
		var xf := Batch.to_world(
			Transform3D(
				Basis.from_scale(Vector3(lr.size.x, gh, lr.size.y)),
				Vector3(ctr.x, y0 + gh / 2, ctr.y)
			)
		)
		c.far_ground[k] = [tile(ctr), bb.add_world(xf, wall), xf]
		var up: float = l.top + l.fh
		bb.box(Vector3(ctr.x, (up + top) / 2, ctr.y), Vector3(lr.size.x, top - up, lr.size.y), wall)
	else:
		bb.box(Vector3(ctr.x, (y0 + top) / 2, ctr.y), Vector3(lr.size.x, top - y0, lr.size.y), wall)
	if l.roof_type == "gable":
		var along_x: bool = absf(l.front.y) > 0.5  # 용마루는 길과 나란히
		var size := (
			Vector3(lr.size.y + 0.6, 2.0, lr.size.x + 0.6)
			if along_x
			else Vector3(lr.size.x + 0.6, 2.0, lr.size.y + 0.6)
		)
		_batch_of(roof, tile(ctr)).box(
			Vector3(ctr.x, top + 1.0, ctr.y), size, c._c(l.roof), PI / 2 if along_x else 0.0
		)
	else:
		bb.box(
			Vector3(ctr.x, top + 0.25, ctr.y),
			Vector3(lr.size.x + 0.3, 0.5, lr.size.y + 0.3),
			wall.darkened(0.3)
		)


static func _canal_floor(c: Node3D, cn: Rect2, roads_over: Array, body: StaticBody3D) -> void:
	## 운하 위로는 못 걷게(길이 지나는 다리만 열림): 물길 구간마다 막는 상자
	var horiz := cn.size.x > cn.size.y
	var a := cn.position.x if horiz else cn.position.y
	var gaps := []
	for rr in roads_over:
		gaps.append([rr.position.x if horiz else rr.position.y, rr.end.x if horiz else rr.end.y])
	gaps.sort_custom(func(g1, g2): return g1[0] < g2[0])
	var endv := cn.end.x if horiz else cn.end.y
	for g in gaps + [[endv, endv]]:
		if g[0] - a > 0.5:
			var mid: float = (a + g[0]) / 2.0
			var size := (
				Vector3(g[0] - a, 1.6, cn.size.y) if horiz else Vector3(cn.size.x, 1.6, g[0] - a)
			)
			c.shape(
				body,
				(
					Vector3(mid, 0.8, cn.get_center().y)
					if horiz
					else Vector3(cn.get_center().x, 0.8, mid)
				),
				size
			)
		a = maxf(a, g[1])


static func strip(
	c: Node3D,
	b: Batch,
	r: Dictionary,
	t0: float,
	t1: float,
	o: float,
	width: float,
	thick: float,
	lift: float,
	col: Color
) -> void:
	## 길·인도 띠: 비탈이거나 휜 도시면 PIECE 길이로 잘라 땅을 따라간다
	var n := 1
	if not c.def.hills.is_empty() or Batch.curved():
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
			var a: Vector2 = gen.nodes[f.a]
			var b: Vector2 = gen.nodes[f.b]
			for e in [[a, b], [b, a]]:  # 선착장: 물 쪽으로 내민 판 + 매표소
				var dir: Vector2 = (e[1] - e[0]).normalized()
				var pier: Vector2 = e[0] + dir * 14.0
				deco.box(Vector3(pier.x, 0.0, pier.y), Vector3(10, 0.5, 10), c._c(Color("a8825a")))
				deco.box(
					(
						Vector3(e[0].x + dir.x * 6, 1.4, e[0].y + dir.y * 6)
						+ Vector3(dir.y, 0, -dir.x) * 8
					),
					Vector3(3, 2.8, 3),
					c._c(Color("f2f0e8"))
				)
			c.movers.append(
				{
					"node": _vehicle(c, "boat"),
					"a": Vector3(a.x, c.WATER_Y, a.y),
					"b": Vector3(b.x, c.WATER_Y, b.y),
					"t": c.rng.randf(),
					"speed": 8.0 / maxf(f.len, 1.0),
					"boat": true
				}
			)
	if "tram" in tr:
		for line in c.def.get("trams", []):
			var r := {"v": line.v, "c": line.c}
			var t: float = line.a
			while t < line.b:  # 레일 두 줄
				var t1 := minf(t + PIECE * 2, line.b)
				for o in [-2.6, -1.2, 1.2, 2.6]:
					var p0: Vector3 = c.ground(c.pt(r, t, o))
					var p1: Vector3 = c.ground(c.pt(r, t1, o))
					if p0.y > CityGen.SEABED and p1.y > CityGen.SEABED:
						deco.span(
							p0 + Vector3(0, 0.06, 0),
							p1 + Vector3(0, 0.06, 0),
							0.12,
							0.03,
							c._c(Color("3a3d44"))
						)
				t = t1
			c.movers.append(
				{
					"node": _vehicle(c, "tram"),
					"a": c.pt(r, line.a + 10, -1.9),
					"b": c.pt(r, line.b - 10, -1.9),
					"t": c.rng.randf(),
					"speed": 9.0 / (line.b - line.a),
					"boat": false
				}
			)
	if "metro" in tr:  # 큰길 교차로 몇 곳에 지하철 입구
		for n in gen.nodes.size():
			var rh: Vector2 = gen.node_rh[n]
			if rh.x >= CityGen.AVENUE_RH and rh.y >= CityGen.AVENUE_RH and n % 3 == 0:
				var p: Vector3 = c.ground(
					Vector3(gen.nodes[n].x + rh.y + 2.0, 0, gen.nodes[n].y - rh.x - 2.0)
				)
				if p.y > CityGen.SEABED:
					deco.box(p + Vector3(0, 1.2, 0), Vector3(3.2, 2.4, 2.0), c._c(Color("2c6fd1")))
					deco.box(p + Vector3(0, 2.8, 0), Vector3(1.2, 1.2, 0.2), c._c(Color("f5f5f0")))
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
		[
			[Vector3(2.4, 2.6, 22), "e8505b", Vector3(0, 1.6, 0)],
			[Vector3(2.45, 0.9, 21), "f5f5f0", Vector3(0, 2.2, 0)]
		],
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
