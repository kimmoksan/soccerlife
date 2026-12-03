extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_city.gd
## 도시 생성이 장소 건물·입구 길·시작 위치를 막지 않는지 확인

var failed := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


func _initialize() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame  # main._ready 가 돌고 나서
	var city = main.get_node("City")
	check(city.lots.size() > 80, "도로변 건물 충분 (%d)" % city.lots.size())
	check(city.walkers.size() >= 10, "행인 %d명" % city.walkers.size())
	for p in main.PLACES:
		var s: Vector3 = p.size
		var c: Vector3 = p.pos
		var body := Rect2(c.x - s.x / 2, c.z - s.z / 2, s.x, s.z)
		var path := Rect2(minf(0, c.x), c.z - 2, absf(c.x), 4)  # 큰길 ~ 입구
		for l in city.lots:
			check(not l.intersects(body), "%s 건물과 겹침" % p.id)
			check(not l.intersects(path), "%s 입구 길 막힘" % p.id)
	for l in city.lots:
		check(not l.has_point(Vector2(-23, 25)), "시작 위치 막힘")
	print("city tests: OK" if failed == 0 else "city tests: %d FAILED" % failed)
	quit(failed)
