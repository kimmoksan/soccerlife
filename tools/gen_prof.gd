extends SceneTree
## 도시 생성 단계별 시간 (헤드리스): run_godot.ps1 --headless --path . --script res://tools/gen_prof.gd ++ 도시이름

const CityDefs := preload("res://scripts/city_defs.gd")
const CityGen := preload("res://scripts/city_gen.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var name: String = args[0] if args.size() > 0 else "이스탄불"
	var d: Dictionary = CityDefs.get_def(name)
	for rep in 1:
		var g = CityGen.new()
		var T := {}
		var t := Time.get_ticks_usec()
		var mark := func(k: String) -> void:
			T[k] = (Time.get_ticks_usec() - t) / 1000.0
			t = Time.get_ticks_usec()
		g.def = d
		g.half = d.size / 2.0
		g.rng.seed = d.seed
		g._noise.seed = d.seed
		g._noise.frequency = 1.0 / 700.0
		g._noise.fractal_octaves = 2
		g._noise2.seed = d.seed + 7
		g._noise2.frequency = 1.0 / 90.0
		g.districts = d.districts
		for p in d.get("parks", []):
			g.parks.append({"at": p.at, "r": p.r, "kind": "park"})
		for p in d.get("plazas", []):
			g.parks.append({"at": p.at, "r": p.r, "kind": "plaza"})
		t = Time.get_ticks_usec()
		g._water(); mark.call("water")
		g._district_grid(); mark.call("dgrid")
		g._avenues(); mark.call("avenues")
		g._landmarks(); mark.call("landmarks")
		g._mask(); mark.call("mask")
		for m in g.landmarks:
			g._plateaus.append([m.r, 0.0])
		for pl in g._plateaus:
			pl[1] = g._height_raw(pl[0].get_center())
		g._build_hgrid(); mark.call("hgrid")
		for m in g.landmarks:
			m.base = g.height(m.r.get_center())
		g._district_streets(); mark.call("streets")
		g._connect_ends(); mark.call("connect")
		g._finish_graph(); mark.call("finish")
		var w: Array = g._ways(); mark.call("ways")
		g._lots(); mark.call("lots")
		g._ferries(); mark.call("ferries")
		g._index(); mark.call("index")
		var sum := 0.0
		for k in T: sum += T[k]
		print("%s total %.0f  %s  lots %d ways %d sig %d" % [name, sum, T, g.lots.size(), w.size(), g.signature()])

	quit(0)
