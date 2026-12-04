extends RefCounted
## 근처만 로드하는 청크(128m): 차선·횡단보도, 창문·간판·글씨, 거리 소품·나무, 주차 차, 충돌, 오클루더.

const CityDraw := preload("res://scripts/city_draw.gd")
const Batch := preload("res://scripts/city_batch.gd")
const Traffic := preload("res://scripts/traffic.gd")
const BRIGHT := ["e8505b", "f2a541", "3fa7d6", "59c3a5", "9b6cd1", "f6d55c", "ef7fb4"]


static func build(c: Node3D, key: Vector2i, node: Node3D, budget_ms := INF) -> void:
	## budget_ms: 한 프레임에 쓸 시간. 넘으면 다음 프레임으로 넘겨 이어 짓는다 (달리다 끊기지 않게).
	## 무한이면 한 번에 다 짓는다 (처음 로드). 짓는 도중 청크가 내려지면 그만둔다.
	var gen = c.gen
	node.name = "Chunk_%d_%d" % [key.x, key.y]
	c.add_child(node)
	var clock := [Time.get_ticks_usec()]
	var cr: Rect2 = gen.chunk_rect(key)
	var crng := RandomNumberGenerator.new()
	crng.seed = hash([c.def.seed, key])
	var flat := Batch.new()  # 차선·횡단보도
	var detail := Batch.new()  # 창문·문·간판판
	# obox: 외곽선 있는 작은 박스(차양·소품·주차 차) / trunk·crown: 나무 / pole: 가로등 기둥
	var b := {"obox": Batch.new(), "trunk": Batch.new(), "crown": Batch.new(), "pole": Batch.new()}
	var body := StaticBody3D.new()  # 상자를 다 넣고 맨 끝에 붙인다 (붙은 몸에 넣으면 상자마다 0.2ms)
	var occ_v := PackedVector3Array()
	var occ_i := PackedInt32Array()
	for k in gen.chunk_roads.get(key, []):
		_road(c, gen.roads[k], cr, flat, b, body, crng)
		if await _over(c, clock, budget_ms, node):
			body.free()
			return
	for k in gen.chunk_lots.get(key, []):
		if await _over(c, clock, budget_ms, node):
			body.free()
			return
		var l: Dictionary = gen.lots[k]
		_lot(c, l, node, detail, b.obox, crng)
		var y0: float = l.top + l.fh if l.enter == "seamless" else l.base - 0.5
		var top: float = l.top + l.h
		c.shape(body, Vector3(l.c.x, (y0 + top) / 2, l.c.y), Vector3(l.w, top - y0, l.d), l.yaw)
		if l.h > 7:
			_occluder_box(occ_v, occ_i, l, l.base, top)
	for k in gen.chunk_parks.get(key, []):
		_park(c, gen.parks[k], cr, flat, b, body, crng)
	_yard_trees(c, cr, b, body, crng)
	if await _over(c, clock, budget_ms, node):
		body.free()
		return
	for k in gen.chunk_marks.get(key, []):
		var m: Dictionary = gen.landmarks[k]
		var mr: Rect2 = m.r
		var y: float = m.base
		if m.kind == "stadium":
			for s in [-1.0, 1.0]:
				c.shape(
					body,
					Vector3(
						mr.get_center().x, y + m.h / 2, mr.get_center().y + s * (mr.size.y / 2 - 6)
					),
					Vector3(mr.size.x, m.h, 12)
				)
				c.shape(
					body,
					Vector3(
						mr.get_center().x + s * (mr.size.x / 2 - 6), y + m.h / 2, mr.get_center().y
					),
					Vector3(12, m.h, mr.size.y - 24)
				)
		else:
			c.shape(
				body,
				Vector3(mr.get_center().x, y + m.h / 2, mr.get_center().y),
				Vector3(mr.size.x, m.h, mr.size.y)
			)
		c.label(
			node,
			m.name,
			Transform3D(Basis(), Vector3(mr.get_center().x, y + m.h + 8, mr.get_center().y)),
			Color.WHITE,
			0.08,
			0.0,
			true
		)
	c.mmi(node, c.unit, flat, c.inst_mat(false), 0.0, false)
	c.mmi(node, c.unit, detail, c.inst_mat(false), 220.0, false)
	c.mmi(node, c.unit, b.obox, c.inst_mat(true), 200.0)
	c.mmi(node, c.cyl(0.18, 0.26, 2.4), b.trunk, c.inst_mat(true, false), 260.0)
	c.mmi(node, c.sphere(1.4, 2.6), b.crown, c.inst_mat(true, false), 300.0)
	c.mmi(node, c.cyl(0.07, 0.09, 4.4), b.pole, c.inst_mat(true, false), 160.0, false)
	node.add_child(body)
	if not occ_v.is_empty():
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(occ_v, occ_i)
		var oi := OccluderInstance3D.new()
		oi.occluder = occ
		node.add_child(oi)
	if budget_ms < INF:
		c.note_slice(clock[0])


static func _over(c: Node3D, clock: Array, budget_ms: float, node: Node3D) -> bool:
	## 이번 프레임 몫을 다 썼으면 다음 프레임까지 쉰다. 그 사이 청크가 내려졌으면 true (그만 짓기)
	if (Time.get_ticks_usec() - clock[0]) / 1000.0 < budget_ms:
		return false
	c.note_slice(clock[0])
	await c.get_tree().process_frame
	clock[0] = Time.get_ticks_usec()
	return not is_instance_valid(node) or node.is_queued_for_deletion()


static func _road(c: Node3D, r: Dictionary, cr: Rect2, flat: Batch, b: Dictionary, body: StaticBody3D, crng: RandomNumberGenerator) -> void:
	var gen = c.gen
	var white: Color = c._c(Color("f4f1ea"))
	var yaw: float = r.yaw
	var nrm := Vector2(r.dir.y, -r.dir.x)
	var cross0: bool = gen.node_edges[r.n0].size() >= 3
	var cross1: bool = gen.node_edges[r.n1].size() >= 3
	var a: float = (gen.node_r[r.n0] + r.sw + 0.5) if cross0 else 0.0
	var e: float = r.len - ((gen.node_r[r.n1] + r.sw + 0.5) if cross1 else 0.0)
	var span := _t_range(r, cr.grow(r.rh + r.sw + 3.0))  # 이 청크에 걸친 구간만 돈다 (긴 큰길을 청크마다 끝까지 걷지 않게)
	if span.x > span.y:
		return
	if r.cars:
		var t := a + 1.5
		if span.x > t:
			t += ceilf((span.x - t) / 5.0) * 5.0
		while t < minf(e - 1.5, span.y):  # 중앙선 점선
			var p: Vector3 = c.pt(r, t, 0)
			if cr.has_point(Vector2(p.x, p.z)):
				flat.span(c.ground(c.pt(r, t - 1.1, 0)) + Vector3(0, 0.07, 0), c.ground(c.pt(r, t + 1.1, 0)) + Vector3(0, 0.07, 0), 0.22, 0.01, white)
			t += 5.0
		for end in [[0.0, r.n0, 1.0, cross0], [r.len, r.n1, -1.0, cross1]]:  # 교차로 앞 횡단보도
			if not end[3] or r.bridge:
				continue
			var tt: float = end[0] + end[2] * (gen.node_r[end[1]] + 1.6)
			if tt < 0 or tt > r.len:
				continue
			var o: float = -r.rh + 0.7
			while o < r.rh - 0.5:
				var p: Vector3 = c.ground(c.pt(r, tt, o)) + Vector3(0, 0.07, 0)
				if cr.has_point(Vector2(p.x, p.z)):
					flat.box(p, Vector3(0.6, 0.01, 2.6), white, yaw)
				o += 1.1
	if r.bridge:
		return
	# 인도 소품: 이 도시의 소품 목록을 돌아가며 (좁은 골목은 벽등)
	var props: Array = c.ident.props
	var narrow: bool = r.sw < 2 or r.kind == "alley"
	var busy: bool = gen.district((r.p0 + r.p1) / 2).zone in ["oldtown", "shop"]
	for side in [-1.0, 1.0]:
		var face_yaw := atan2(-side * nrm.x, -side * nrm.y)  # 길 쪽을 본다
		var step := 6.0 if not narrow else 4.5  # 좁은 길은 촘촘히
		var t := a + 2.0
		var k := 0
		if span.x > t:  # 청크 밖 구간은 건너뛰되 간격·순번은 그대로 (청크 경계에서 소품 위치가 같게)
			k = ceili((span.x - t) / step)
			t += k * step
		while t < minf(e - 1.0, span.y):
			var p2: Vector2 = r.p0 + r.dir * t + nrm * (side * (r.rh + 0.9))
			if not cr.has_point(p2):
				k += 1
				t += step
				continue
			var p: Vector3 = c.ground(c.pt(r, t, side * (r.rh + 0.9)))
			if cr.has_point(Vector2(p.x, p.z)) and not c.reserved_at(p, 1.5) and not _on_lot(c, Vector2(p.x, p.z), 0.2):
				if narrow:
					var wall: Vector3 = c.pt(r, t, side * (r.rh + r.sw + 1.0))
					if k % 2 == 0 and _on_lot(c, Vector2(wall.x, wall.z), 0.0):  # 벽등은 건물 벽이 있을 때만
						b.obox.box(c.ground(c.pt(r, t, side * (r.rh + r.sw - 0.3))) + Vector3(0, 3.9, 0), Vector3(0.4, 0.3, 0.4), c._c(Color("fff0b3")))
					elif busy and crng.randf() < 0.45:  # 구시가지·상가 골목: 노점과 내놓은 물건
						_stall(c, b.obox, body, c.ground(c.pt(r, t, side * (r.rh + 0.6))), yaw, crng)
					elif crng.randf() < 0.5:
						var clutter: Array = ["9a6a3a", "c8703a", "5f8f5a", "d9cbb0"]
						var q: Vector3 = c.ground(c.pt(r, t, side * (r.rh + r.sw - 0.5)))
						b.obox.box(q + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6), c._c(Color(clutter[crng.randi() % clutter.size()])), yaw + crng.randf())
					elif "cat" in props and crng.randf() < 0.3:
						CityDraw.prop(c, "cat", p, yaw, b, body, crng)
				elif r.kind == "avenue" and k % 4 == 3 and crng.randf() < 0.5:  # 주차된 차
					_parked_car(c, b.obox, body, c.ground(c.pt(r, t, side * (r.rh - 1.1))), yaw, crng)
				else:
					var kind: String = props[k % props.size()]
					var lp: Vector3 = c.ground(c.pt(r, t, side * (r.rh + 0.5))) if kind == "lamp" else p
					CityDraw.prop(c, kind, lp, face_yaw, b, body, crng)
			k += 1
			t += step


static func _t_range(r: Dictionary, box: Rect2) -> Vector2:
	## 길 중심선 p0→p1 중 box 안에 드는 진행 거리 구간 (Liang–Barsky). 안 걸치면 x > y
	var lo := 0.0
	var hi: float = r.len
	var p0: Vector2 = r.p0
	var d: Vector2 = r.dir
	for ax in 2:
		var o: float = p0[ax]
		var v: float = d[ax]
		var mn: float = box.position[ax]
		var mx: float = box.end[ax]
		if absf(v) < 1e-6:
			if o < mn or o > mx:
				return Vector2(1, 0)
			continue
		var t1 := (mn - o) / v
		var t2 := (mx - o) / v
		lo = maxf(lo, minf(t1, t2))
		hi = minf(hi, maxf(t1, t2))
	return Vector2(lo, hi)


static func _stall(c: Node3D, obox: Batch, body: StaticBody3D, p: Vector3, yaw: float, crng: RandomNumberGenerator) -> void:
	## 골목 노점: 좌판 + 물건 + 색 차양
	var goods: Array = ["e8505b", "f2a541", "6cbf5e", "f6d55c", "b58bd6"]
	obox.box(p + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 1.8), c._c(Color("a8825a")), yaw)
	obox.box(p + Vector3(0, 0.98, 0), Vector3(0.8, 0.16, 1.6), c._c(Color(goods[crng.randi() % goods.size()])), yaw)
	obox.box(p + Vector3(0, 2.2, 0), Vector3(1.4, 0.1, 2.2), c._c(Color(BRIGHT[crng.randi() % BRIGHT.size()])), yaw)
	for k in [-1.0, 1.0]:  # 차양 기둥
		obox.box(p + Vector3(0, 1.1, 0) + Vector3(0, 0, k * 1.0).rotated(Vector3.UP, yaw), Vector3(0.08, 2.2, 0.08), c._c(Color("6a5040")), yaw)
	c.shape(body, p + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 1.8), yaw)


static func _parked_car(
	c: Node3D, obox: Batch, body: StaticBody3D, p: Vector3, yaw: float, crng: RandomNumberGenerator
) -> void:
	var col: Color = c._c(Color(Traffic.CAR_COLORS[crng.randi() % Traffic.CAR_COLORS.size()]))
	obox.box(p + Vector3(0, 0.55, 0), Vector3(1.8, 0.7, 4.2), col, yaw)
	obox.box(p + Vector3(0, 1.15, 0), Vector3(1.6, 0.55, 2.2), col.lightened(0.2), yaw)
	c.shape(body, p + Vector3(0, 0.7, 0), Vector3(1.8, 1.4, 4.2), yaw)


static func _park(c: Node3D, pk: Dictionary, cr: Rect2, flat: Batch, b: Dictionary, body: StaticBody3D, crng: RandomNumberGenerator) -> void:
	var at: Vector2 = pk.at
	var r: float = pk.r
	var box := Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2).intersection(cr)
	if box.size.x < 2 or box.size.y < 2:
		return
	var y: float = c.surface_y(at)
	match pk.kind:
		"park":  # 나무 많이 + 십자 산책길
			for i in int(box.get_area() / 90.0):
				var p := Vector2(crng.randf_range(box.position.x, box.end.x), crng.randf_range(box.position.y, box.end.y))
				if p.distance_to(at) < r - 3 and absf(p.x - at.x) > 2.5 and absf(p.y - at.y) > 2.5:
					c.tree(c.ground(Vector3(p.x, 0, p.y)), crng.randf_range(0.9, 1.5), b.trunk, b.crown, body, crng)
			if cr.has_point(at):
				flat.box(Vector3(at.x, y + 0.035, at.y), Vector3(r * 2 - 4, 0.02, 3), c._c(Color("e4d6b8")))
				flat.box(Vector3(at.x, y + 0.035, at.y), Vector3(3, 0.02, r * 2 - 4), c._c(Color("e4d6b8")))
		"plaza":  # 분수 + 벤치 + 가장자리 가로등·노점·나무
			if cr.has_point(at):
				b.obox.box(Vector3(at.x, y + 0.4, at.y), Vector3(10, 0.8, 10), c._c(Color("cfc6b4")))
				flat.box(Vector3(at.x, y + 0.82, at.y), Vector3(9, 0.02, 9), c._c(Color("6fb8e8")))
				b.obox.box(Vector3(at.x, y + 2.0, at.y), Vector3(1.2, 2.4, 1.2), c._c(Color("e8dcc0")))
				c.shape(body, Vector3(at.x, y + 0.5, at.y), Vector3(10, 1, 10))
				for i in 8:
					var a := i * TAU / 8
					CityDraw.prop(c, "bench", Vector3(at.x, y, at.y) + Vector3(sin(a), 0, cos(a)) * 9.0, a, b, body, crng)
			var n := int(TAU * (r - 4) / 12.0)
			for i in n:  # 둘레: 나무와 노점·가로등이 번갈아
				var a := TAU * i / n
				var p := at + Vector2.from_angle(a) * (r - 4)
				if not cr.has_point(p):
					continue
				var gp: Vector3 = c.ground(Vector3(p.x, 0, p.y))
				if i % 3 == 0:
					c.tree(gp, 1.0, b.trunk, b.crown, body, crng)
				elif crng.randf() < 0.4:
					b.obox.box(gp + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.4), c._c(Color("e9dcc6")), -a)
					b.obox.box(gp + Vector3(0, 2.3, 0), Vector3(2.8, 0.2, 1.8), c._c(Color(BRIGHT[crng.randi() % BRIGHT.size()])), -a)
					c.shape(body, gp + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.4), -a)
				else:
					CityDraw.prop(c, "lamp", gp, 0.0, b, body, crng)


static func _yard_trees(c: Node3D, cr: Rect2, b: Dictionary, body: StaticBody3D, crng: RandomNumberGenerator) -> void:
	## 건물 사이 빈 땅(블록 안마당)에 나무 몇 그루: 부지·길·물·광장이 아닌 곳만
	var gen = c.gen
	for i in int(cr.get_area() / 600.0):
		var p := Vector2(crng.randf_range(cr.position.x, cr.end.x), crng.randf_range(cr.position.y, cr.end.y))
		if not gen._free(p) or _on_lot(c, p, 2.0) or _near_road(gen, p, 2.0):
			continue
		c.tree(c.ground(Vector3(p.x, 0, p.y)), crng.randf_range(0.9, 1.3), b.trunk, b.crown, body, crng)


static func _near_road(gen, p: Vector2, margin: float) -> bool:
	for k in gen.road_near(p, 14.0):
		var r: Dictionary = gen.roads[k]
		if Geometry2D.get_closest_point_to_segment(p, r.p0, r.p1).distance_to(p) < r.rh + r.sw + margin:
			return true
	return false


static func _on_lot(c: Node3D, p: Vector2, margin: float) -> bool:
	return c.gen.on_lot(p, margin)


static func _lot(
	c: Node3D, l: Dictionary, node: Node3D, detail: Batch, obox: Batch, crng: RandomNumberGenerator
) -> void:
	var f: Transform3D = c.face(l)
	var w: float = l.w
	var fh: float = l.fh
	var yaw := f.basis.get_euler().y
	var lit: Color = c._c(Color("bfe0f2"))
	var win: Color = c._c(Color("4a6a92"))
	var glass: Color = c._c(Color("34506e"))
	var start := 1
	if l.store:
		if l.enter != "seamless":  # 열리는 가게는 실내(interiors.gd)가 쇼윈도를 만든다
			detail.add(
				(
					f
					* Transform3D(
						Basis.from_scale(Vector3(w * 0.8, 2.0, 0.1)), Vector3(0, 1.25, 0.03)
					)
				),
				glass
			)
		var awning := Color(BRIGHT[crng.randi() % BRIGHT.size()])
		obox.box(f * Vector3(0, 2.75, 0.65), Vector3(w * 0.9, 0.28, 1.3), c._c(awning), yaw)
		detail.box(
			f * Vector3(0, 3.55, 0.08), Vector3(w * 0.75, 0.85, 0.16), c._c(Color("fbf7ec")), yaw
		)
		c.label(
			node,
			c.shop_name(l),
			f * Transform3D(Basis(), Vector3(0, 3.55, 0.18)),
			awning.darkened(0.25),
			0.011,
			60.0
		)
	else:
		start = 0
		detail.box(f * Vector3(0, 1.0, 0.04), Vector3(1.1, 2.0, 0.16), c._c(Color("8a5a3c")), yaw)
	var ribbon: bool = l.zone in ["downtown", "tower"]
	for fl in range(start, l.floors):
		var y: float = fl * fh + fh * 0.5
		if ribbon and fl > 0:  # 통유리 띠창
			detail.add(
				(
					f
					* Transform3D(
						Basis.from_scale(Vector3(w - 1.2, fh * 0.5, 0.1)), Vector3(0, y + 0.1, 0.03)
					)
				),
				glass
			)
			continue
		var x := -w / 2 + 1.3
		while x < w / 2 - 0.9:
			if fl > 0 or absf(x) > 1.3:
				detail.add(
					f * Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 0.1)), Vector3(x, y, 0.03)),
					lit if crng.randf() < 0.25 else win
				)
			x += 2.1 if l.zone != "mill" else 2.6
	if l.zone == "downtown" and l.floors >= 6 and crng.randf() < 0.5:  # 세로 돌출 간판
		var sx := (w / 2 - 0.8) * (1 if crng.randf() < 0.5 else -1)
		obox.box(
			f * Vector3(sx, 6.6, 0.7),
			Vector3(0.3, 4.4, 1.1),
			c._c(Color(BRIGHT[crng.randi() % BRIGHT.size()])),
			yaw
		)
	if l.zone == "mill" and crng.randf() < 0.3:  # 벽돌 공장 굴뚝
		var lc: Vector2 = l.c
		obox.box(Vector3(lc.x, l.top + l.h + 6, lc.y), Vector3(2.2, 12, 2.2), c._c(Color("8a3b2a")))


static func _occluder_box(v: PackedVector3Array, idx: PackedInt32Array, l: Dictionary, y0: float, y1: float) -> void:
	var b := v.size()
	var u: Vector2 = l.u * (l.w / 2 - 0.3)  # 살짝 안쪽 (자기 면을 가리지 않게)
	var w: Vector2 = Vector2(-l.u.y, l.u.x) * (l.d / 2 - 0.3)
	for y in [y0, y1 - 0.3]:
		for p in [l.c - u - w, l.c + u - w, l.c + u + w, l.c - u + w]:
			v.append(Vector3(p.x, y, p.y))
	for q in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]:
		idx.append_array([b + q[0], b + q[1], b + q[2], b + q[0], b + q[2], b + q[3]])
