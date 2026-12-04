extends SceneTree
## 손 정의 도시 하나 빠르게 보기 (헤드리스): 지표·연결·지도 PNG.  ++ 도시이름
const CityDefs := preload("res://scripts/city_defs.gd")
const CityGen := preload("res://scripts/city_gen.gd")


func _initialize() -> void:
	var c: String = OS.get_cmdline_user_args()[0]
	var t0 := Time.get_ticks_msec()
	var d: Dictionary = CityDefs.get_def(c)
	var g = CityGen.new().generate(d)
	var m: Dictionary = g.metrics()
	var parts := []
	for k in m:
		parts.append("%s %.2f" % [k, m[k]])
	print("%s %d ms  lots %d roads %d nodes %d bridges %d" % [c, Time.get_ticks_msec() - t0, g.lots.size(), g.roads.size(), g.nodes.size(), g.roads.filter(func(r): return r.bridge).size()])
	print(" ".join(parts))
	for lm in g.landmarks:
		if g.path_length(Vector2(-23, 25), lm.r.get_center()) == INF:
			print("  unreachable: ", lm.name)
	print("origin node: ", g.node_at(Vector2.ZERO))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/shots"))
	g.debug_map("res://.godot/shots/map_%s.png" % d.get("map", c))
	quit(0)
