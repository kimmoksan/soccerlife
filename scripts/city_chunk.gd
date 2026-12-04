extends RefCounted
## 근처만 로드하는 청크(128m): 차선·횡단보도, 창문·간판·글씨, 거리 소품·나무, 주차 차, 충돌, 오클루더.
## 좌표는 설계 좌표 (city_batch 가 휜 월드로 옮김). 충돌 상자·글씨는 city.shape / city.label 이 옮긴다.

const CityDraw := preload("res://scripts/city_draw.gd")
const Batch := preload("res://scripts/city_batch.gd")
const Traffic := preload("res://scripts/traffic.gd")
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
const BRIGHT := ["e8505b", "f2a541", "3fa7d6", "59c3a5", "9b6cd1", "f6d55c", "ef7fb4"]


static func build(c: Node3D, key: Vector2i) -> Node3D:
	var gen = c.gen
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [key.x, key.y]
	c.add_child(node)
	var cr: Rect2 = gen.chunk_rect(key)
	var crng := RandomNumberGenerator.new()
	crng.seed = hash([c.def.seed, key])
	var flat := Batch.new()  # 차선·횡단보도
	var detail := Batch.new()  # 창문·문·간판판
	# obox: 외곽선 있는 작은 박스(차양·소품·주차 차) / trunk·crown: 나무 / pole: 가로등 기둥
	var b := {"obox": Batch.new(), "trunk": Batch.new(), "crown": Batch.new(), "pole": Batch.new()}
	var body := StaticBody3D.new()
	node.add_child(body)
	var occ_v := PackedVector3Array()
	var occ_i := PackedInt32Array()
	for k in gen.chunk_roads.get(key, []):
		_road(c, gen.roads[k], cr, flat, b, body, crng)
	for k in gen.chunk_lots.get(key, []):
		var l: Dictionary = gen.lots[k]
		_lot(c, l, node, detail, b.obox, crng)
		var lr: Rect2 = l.r
		var y0: float = l.top + l.fh if l.enter == "seamless" else l.base - 0.5
		var top: float = l.top + l.h
		c.shape(
			body,
			Vector3(lr.get_center().x, (y0 + top) / 2, lr.get_center().y),
			Vector3(lr.size.x, top - y0, lr.size.y)
		)
		if l.h > 7:
			_occluder_box(occ_v, occ_i, lr, l.base, top)
	for k in gen.chunk_blocks.get(key, []):
		_block(c, gen.blocks[k], cr, flat, b, body, crng)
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
	if not occ_v.is_empty():
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(occ_v, occ_i)
		var oi := OccluderInstance3D.new()
		oi.occluder = occ
		node.add_child(oi)
	return node


static func _road(
	c: Node3D,
	r: Dictionary,
	cr: Rect2,
	flat: Batch,
	b: Dictionary,
	body: StaticBody3D,
	crng: RandomNumberGenerator
) -> void:
	var gen = c.gen
	var white: Color = c._c(Color("f4f1ea"))
	var yaw := 0.0 if r.v else PI / 2
	var in0: float = (gen.node_rh[r.n0].x if r.v else gen.node_rh[r.n0].y) + r.sw + 0.5
	var in1: float = (gen.node_rh[r.n1].x if r.v else gen.node_rh[r.n1].y) + r.sw + 0.5
	var a: float = r.a + in0
	var e: float = r.b - in1
	if r.cars:
		var t := a + 1.5
		while t < e - 1.5:  # 중앙선 점선
			var p: Vector3 = c.pt(r, t, 0)
			if cr.has_point(Vector2(p.x, p.z)):
				flat.span(
					c.ground(c.pt(r, t - 1.1, 0)) + Vector3(0, 0.07, 0),
					c.ground(c.pt(r, t + 1.1, 0)) + Vector3(0, 0.07, 0),
					0.22,
					0.01,
					white
				)
			t += 5.0
		for end in [[r.a, r.n0, 1.0], [r.b, r.n1, -1.0]]:  # 교차로 앞 횡단보도
			var cross_rh: float = gen.node_rh[end[1]].x if r.v else gen.node_rh[end[1]].y
			if cross_rh <= 0 or r.bridge:
				continue
			var tt: float = end[0] + end[2] * (cross_rh + 1.6)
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
	for side in [-1.0, 1.0]:
		var t := a + 2.0
		var k := 0
		while t < e - 1.0:
			var p: Vector3 = c.ground(c.pt(r, t, side * (r.rh + 0.9)))
			if cr.has_point(Vector2(p.x, p.z)) and not c.reserved_at(p, 1.5):
				if narrow:
					if k % 2 == 0:
						b.obox.box(
							c.ground(c.pt(r, t, side * (r.rh + r.sw - 0.3))) + Vector3(0, 3.9, 0),
							Vector3(0.4, 0.3, 0.4),
							c._c(Color("fff0b3"))
						)
					elif "cat" in props and crng.randf() < 0.15:
						CityDraw.prop(c, "cat", p, yaw, b, body, crng)
				elif r.kind == "avenue" and k % 4 == 3 and crng.randf() < 0.5:  # 주차된 차
					_parked_car(
						c, b.obox, body, c.ground(c.pt(r, t, side * (r.rh - 1.1))), yaw, crng
					)
				else:
					var kind: String = props[k % props.size()]
					var lp: Vector3 = (
						c.ground(c.pt(r, t, side * (r.rh + 0.5))) if kind == "lamp" else p
					)
					CityDraw.prop(
						c, kind, lp, atan2(-side, 0) if r.v else atan2(0, -side), b, body, crng
					)
			k += 1
			t += 6.0 if not narrow else 9.0


static func _parked_car(
	c: Node3D, obox: Batch, body: StaticBody3D, p: Vector3, yaw: float, crng: RandomNumberGenerator
) -> void:
	var col: Color = c._c(Color(Traffic.CAR_COLORS[crng.randi() % Traffic.CAR_COLORS.size()]))
	obox.box(p + Vector3(0, 0.55, 0), Vector3(1.8, 0.7, 4.2), col, yaw)
	obox.box(p + Vector3(0, 1.15, 0), Vector3(1.6, 0.55, 2.2), col.lightened(0.2), yaw)
	c.shape(body, p + Vector3(0, 0.7, 0), Vector3(1.8, 1.4, 4.2), yaw)


static func _block(
	c: Node3D,
	blk: Dictionary,
	cr: Rect2,
	flat: Batch,
	b: Dictionary,
	body: StaticBody3D,
	crng: RandomNumberGenerator
) -> void:
	var r: Rect2 = blk.r.intersection(cr)
	if r.size.x < 2 or r.size.y < 2:
		return
	var bc: Vector2 = blk.r.get_center()
	match blk.kind:
		"park":  # 나무 많이 + 산책길
			for i in int(r.get_area() / 90.0):
				var p := Vector3(
					crng.randf_range(r.position.x, r.end.x),
					0,
					crng.randf_range(r.position.y, r.end.y)
				)
				if absf(p.x - bc.x) > 2.5 and absf(p.z - bc.y) > 2.5:
					c.tree(c.ground(p), crng.randf_range(0.9, 1.5), b.trunk, b.crown, body, crng)
			if cr.has_point(bc):
				var y: float = c.surface_y(bc)
				flat.box(
					Vector3(bc.x, y + 0.035, bc.y),
					Vector3(blk.r.size.x, 0.02, 3),
					c._c(Color("e4d6b8"))
				)
				flat.box(
					Vector3(bc.x, y + 0.035, bc.y),
					Vector3(3, 0.02, blk.r.size.y),
					c._c(Color("e4d6b8"))
				)
		"plaza":  # 분수 + 벤치 + 가로등·노점 + 가장자리 나무
			var y: float = c.surface_y(bc)
			if cr.has_point(bc):
				b.obox.box(
					Vector3(bc.x, y + 0.4, bc.y), Vector3(10, 0.8, 10), c._c(Color("cfc6b4"))
				)
				flat.box(Vector3(bc.x, y + 0.82, bc.y), Vector3(9, 0.02, 9), c._c(Color("6fb8e8")))
				b.obox.box(
					Vector3(bc.x, y + 2.0, bc.y), Vector3(1.2, 2.4, 1.2), c._c(Color("e8dcc0"))
				)
				c.shape(body, Vector3(bc.x, y + 0.5, bc.y), Vector3(10, 1, 10))
				for i in 8:
					var a := i * TAU / 8
					CityDraw.prop(
						c,
						"bench",
						Vector3(bc.x, y, bc.y) + Vector3(sin(a), 0, cos(a)) * 9.0,
						a,
						b,
						body,
						crng
					)
			var gx := snappedf(r.position.x, 24.0) + 12.0
			while gx < r.end.x:
				var gz := snappedf(r.position.y, 24.0) + 12.0
				while gz < r.end.y:
					var gp: Vector3 = c.ground(Vector3(gx, 0, gz))
					if (
						blk.r.grow(-3).has_point(Vector2(gx, gz))
						and Vector2(gx, gz).distance_to(bc) > 14
					):
						if crng.randf() < 0.25:
							b.obox.box(
								gp + Vector3(0, 0.5, 0),
								Vector3(2.4, 1.0, 1.4),
								c._c(Color("e9dcc6"))
							)
							b.obox.box(
								gp + Vector3(0, 2.3, 0),
								Vector3(2.8, 0.2, 1.8),
								c._c(Color(BRIGHT[crng.randi() % BRIGHT.size()]))
							)
							c.shape(body, gp + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.4))
						else:
							CityDraw.prop(c, "lamp", gp, 0.0, b, body, crng)
					gz += 24.0
				gx += 24.0
			var t := r.position.x + 4
			while t < r.end.x - 2:
				for z in [blk.r.position.y + 2.5, blk.r.end.y - 2.5]:
					if r.has_point(Vector2(t, z)):
						c.tree(c.ground(Vector3(t, 0, z)), 1.0, b.trunk, b.crown, body, crng)
				t += 12.0
		"lots":  # 블록 안마당 나무 몇 그루
			for i in int(r.get_area() / 700.0):
				var p := Vector2(
					crng.randf_range(r.position.x, r.end.x), crng.randf_range(r.position.y, r.end.y)
				)
				if not _on_lot(c, p, 2.5):
					c.tree(
						c.ground(Vector3(p.x, 0, p.y)),
						crng.randf_range(0.9, 1.3),
						b.trunk,
						b.crown,
						body,
						crng
					)


static func _on_lot(c: Node3D, p: Vector2, margin: float) -> bool:
	for k in c.gen.chunk_lots.get(c.gen.chunk_of(p), []):
		if c.gen.lots[k].r.grow(margin).has_point(p):
			return true
	return false


static func _lot(
	c: Node3D, l: Dictionary, node: Node3D, detail: Batch, obox: Batch, crng: RandomNumberGenerator
) -> void:
	var f: Transform3D = c.face(l)
	var w: float = c.lot_width(l)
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
			SHOPS[l.seed % SHOPS.size()],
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
		var lc: Vector2 = l.r.get_center()
		obox.box(Vector3(lc.x, l.top + l.h + 6, lc.y), Vector3(2.2, 12, 2.2), c._c(Color("8a3b2a")))


static func _occluder_box(
	v: PackedVector3Array, idx: PackedInt32Array, r: Rect2, y0: float, y1: float
) -> void:
	var b := v.size()
	var rr := r.grow(-0.3)  # 살짝 안쪽 (자기 면을 가리지 않게)
	for y in [y0, y1 - 0.3]:
		for p in [
			rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)
		]:
			var w: Vector3 = Batch.to_world(Transform3D(Basis(), Vector3(p.x, y, p.y))).origin
			v.append(w)
	for q in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]:
		idx.append_array([b + q[0], b + q[1], b + q[2], b + q[0], b + q[2], b + q[3]])
