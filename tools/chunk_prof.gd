extends SceneTree
## 청크 빌드 단계별 시간 (헤드리스): run_godot.ps1 --headless --path . --script res://tools/chunk_prof.gd

const CityChunk := preload("res://scripts/city_chunk.gd")
const CityDraw := preload("res://scripts/city_draw.gd")
const Batch := preload("res://scripts/city_batch.gd")


func _initialize() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var c = main.get_node("City")
	var gen = c.gen
	var tot := {"road": 0.0, "lot": 0.0, "lotshape": 0.0, "park": 0.0, "yard": 0.0, "mmi": 0.0, "all": 0.0}
	var worst := 0.0
	var worst_key := Vector2i.ZERO
	var keys: Array = c.chunks.keys()
	for key in keys:
		var t0 := Time.get_ticks_usec()
		var n: Node3D = CityChunk.build(c, key)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		n.queue_free()
		tot.all += ms
		if ms > worst:
			worst = ms
			worst_key = key
	# 가장 느린 청크를 단계별로
	var key: Vector2i = worst_key
	var cr: Rect2 = gen.chunk_rect(key)
	var crng := RandomNumberGenerator.new()
	var node := Node3D.new()
	c.add_child(node)
	var flat := Batch.new()
	var detail := Batch.new()
	var b := {"obox": Batch.new(), "trunk": Batch.new(), "crown": Batch.new(), "pole": Batch.new()}
	var body := StaticBody3D.new()
	# body off-tree
	var t := Time.get_ticks_usec()
	var per := []
	for k in gen.chunk_roads.get(key, []):
		var tr := Time.get_ticks_usec()
		var nb: int = body.get_child_count()
		CityChunk._road(c, gen.roads[k], cr, flat, b, body, crng)
		per.append([(Time.get_ticks_usec() - tr) / 1000.0, gen.roads[k].kind, gen.roads[k].len, body.get_child_count() - nb])
	per.sort_custom(func(x, y): return x[0] > y[0])
	print("slow roads ", per.slice(0, 6))
	tot.road = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for k in gen.chunk_lots.get(key, []):
		CityChunk._lot(c, gen.lots[k], node, detail, b.obox, crng)
	tot.lot = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for k in gen.chunk_lots.get(key, []):
		var l: Dictionary = gen.lots[k]
		c.shape(body, Vector3(l.c.x, l.base + l.h / 2, l.c.y), Vector3(l.w, l.h, l.d), l.yaw)
	tot.lotshape = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for k in gen.chunk_parks.get(key, []):
		CityChunk._park(c, gen.parks[k], cr, flat, b, body, crng)
	tot.park = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	CityChunk._yard_trees(c, cr, b, body, crng)
	tot.yard = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	c.mmi(node, c.unit, flat, c.inst_mat(false), 0.0, false)
	c.mmi(node, c.unit, detail, c.inst_mat(false), 220.0, false)
	c.mmi(node, c.unit, b.obox, c.inst_mat(true), 200.0)
	tot.mmi = (Time.get_ticks_usec() - t) / 1000.0
	var labels := 0
	var shapes := body.get_child_count()
	for ch in node.get_children():
		if ch is Label3D:
			labels += 1
	print("chunks %d avg %.1f worst %.1f at %s" % [keys.size(), tot.all / keys.size(), worst, worst_key])
	print("worst phases: road %.1f lot %.1f lotshape %.1f park %.1f yard %.1f mmi %.1f" % [tot.road, tot.lot, tot.lotshape, tot.park, tot.yard, tot.mmi])
	print("roads %d lots %d labels %d shapes %d obox %d detail %d flat %d" % [gen.chunk_roads.get(key, []).size(), gen.chunk_lots.get(key, []).size(), labels, shapes, b.obox.n, detail.n, flat.n])
	var P := Vector3(cr.get_center().x, 0, cr.get_center().y)
	var bench := {}
	var t1 := Time.get_ticks_usec()
	for i in 1000: c.ground(P + Vector3(i * 0.1, 0, 0))
	bench.ground = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	for i in 1000: c.reserved_at(P, 1.5)
	bench.reserved = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	for i in 1000: gen.on_lot(Vector2(P.x + i * 0.1, P.z), 0.2)
	bench.on_lot = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	for i in 1000: c._c(Color("e8505b"))
	bench.color = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	for i in 1000: gen.district(Vector2(P.x, P.z))
	bench.district = Time.get_ticks_usec() - t1
	var bd := StaticBody3D.new()
	t1 = Time.get_ticks_usec()
	for i in 1000: c.shape(bd, P + Vector3(i, 0, 0), Vector3.ONE, 0.3)
	bench.shape_off = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	node.add_child(bd)
	bench.attach = Time.get_ticks_usec() - t1
	var bb := Batch.new()
	t1 = Time.get_ticks_usec()
	for i in 1000: bb.box(P, Vector3.ONE, Color.RED, 0.3)
	bench.box = Time.get_ticks_usec() - t1
	var bt := {"obox": Batch.new(), "trunk": Batch.new(), "crown": Batch.new(), "pole": Batch.new()}
	var bd2 := StaticBody3D.new()
	for kind in ["lamp", "bench", "bin", "tree", "simit"]:
		t1 = Time.get_ticks_usec()
		for i in 1000: CityDraw.prop(c, kind, P, 0.3, bt, bd2, crng)
		bench[kind] = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	for i in 1000: CityChunk._stall(c, bt.obox, bd2, P, 0.3, crng)
	bench.stall = Time.get_ticks_usec() - t1
	t1 = Time.get_ticks_usec()
	for i in 1000: CityChunk._t_range(gen.roads[0], cr)
	bench.trange = Time.get_ticks_usec() - t1
	print("props ", c.ident.props)
	print("us per 1000: ", bench, " reserved ", gen.reserved.size(), " lmax ", gen._lmax)
	quit(0)
