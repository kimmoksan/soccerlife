extends SceneTree
## 전력(OVR) 1점이 경기에서 얼마인지: 실제 구단(player_db) 두 팀, 같은 전술로 붙여 xG 차를 전력 차에 회귀.
## 전술 가치를 "OVR 몇 점어치"로 읽는 기준 (사용자 기준: 보통 5~6, 최고 7~10).
## 실행: tools/run_godot.ps1 --headless --path . -s tools/ovr_lab.gd ++ --pairs=40 --tactic=balanced_442
## 결과: user://ovr_lab.json

const WorldDB := preload("res://scripts/world_db.gd")

var jobs: Array = []
var results: Array = []
var db
var tac: Dictionary


func _initialize() -> void:
	var opt := {"pairs": "40", "tactic": "balanced_442", "threads": str(OS.get_processor_count())}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var world: Dictionary = WorldDB.generate(rng)
	db = world.players
	tac = MatchTactics.build(opt.tactic)
	var n_clubs: int = world.clubs.size()
	for k in int(opt.pairs):
		var a := rng.randi() % n_clubs
		var b := rng.randi() % n_clubs
		if a == b:
			b = (b + 1) % n_clubs
		jobs.append([a, b, 500 + k])
	results.resize(jobs.size())
	var gid := WorkerThreadPool.add_group_task(_job, jobs.size(), int(opt.threads))
	WorkerThreadPool.wait_for_group_task_completion(gid)
	# 최소제곱: xG차 = k · 전력차 (원점 통과, 홈·원정은 대칭 가정)
	var sxy := 0.0
	var sxx := 0.0
	var gxy := 0.0
	for r in results:
		sxy += r.ds * r.dxg
		sxx += r.ds * r.ds
		gxy += r.ds * r.dg
	var k_xg := sxy / maxf(sxx, 1e-9)
	var k_g := gxy / maxf(sxx, 1e-9)
	var rep := {"pairs": results, "xg_per_ovr": k_xg, "goals_per_ovr": k_g, "tactic": opt.tactic}
	var f := FileAccess.open("user://ovr_lab.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "  "))
	f.close()
	print("경기 %d, 전력 1점당 xG차 %.3f, 득점차 %.3f" % [results.size(), k_xg, k_g])
	quit()


func _job(k: int) -> void:
	var j: Array = jobs[k]
	var m := MatchSim.new(
		tac, tac, MatchSquad.from_db(db, j[0], tac), MatchSquad.from_db(db, j[1], tac), j[2]
	)
	m.run_to_end()
	var r := m.result()
	results[k] = {
		"a": j[0],
		"b": j[1],
		"ds": db.club_strength[j[0]] - db.club_strength[j[1]],
		"dxg": r.xg[0] - r.xg[1],
		"dg": r.goals[0] - r.goals[1],
	}
