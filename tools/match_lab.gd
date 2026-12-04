extends SceneTree
## 대량 시뮬 실험실: 전술 A × 전술 B × 상황 × 시드 N → 지표 집계 (CSV + JSON).
## 실행: powershell -NoProfile -File tools/run_godot.ps1 --headless --path .
##       --script res://tools/match_lab.gd ++ --seeds=10 --situation=full  (구분자는 ++)
## 옵션: --presets=a,b,... (기본 전부) --seeds=N --situation=full|corner|goal_kick
##       --threads=K (기본 CPU 수) --quality=65 --out=user://match_lab (확장자 없이)
## 두 팀은 같은 선수단(거울)을 써서 전술 차이만 본다.

const METRICS := [
	"goals",
	"xg",
	"shots",
	"on_target",
	"possession",
	"passes",
	"passes_ok",
	"fwd_passes",
	"press_wins",
	"tackles",
	"fouls",
	"corners",
	"offsides",
	"shape_break_s",
]

var jobs: Array = []
var results: Array = []
var squad: Array
var situation := "full"


func _initialize() -> void:
	var opt := {
		"presets": ",".join(MatchTactics.PRESETS.keys()),
		"seeds": "6",
		"situation": "full",
		"threads": str(OS.get_processor_count()),
		"quality": "65",
		"out": "user://match_lab",
	}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	situation = opt.situation
	squad = MatchSquad.make(20261204, float(opt.quality))
	var presets: PackedStringArray = opt.presets.split(",")
	for pa in presets:
		for pb in presets:
			for s in int(opt.seeds):
				jobs.append([pa, pb, 1000 + s])
	results.resize(jobs.size())
	print("match_lab: %d경기 (%s, 스레드 %s)" % [jobs.size(), situation, opt.threads])
	var t0 := Time.get_ticks_msec()
	var gid := WorkerThreadPool.add_group_task(_job, jobs.size(), int(opt.threads))
	WorkerThreadPool.wait_for_group_task_completion(gid)
	var wall := (Time.get_ticks_msec() - t0) / 1000.0
	# 결정성: 첫 경기를 다시 돌려 같은지
	var again := _run(jobs[0])
	var same: bool = again.hash == results[0].hash
	var report := _aggregate(wall, same)
	_write(opt.out, report)
	print(_table(report))
	print(
		(
			"경기당 평균 %.2f초(스레드 1개 기준), 전체 %.1f초, 결정성 %s"
			% [report.sec_per_match, wall, "OK" if same else "FAIL"]
		)
	)
	quit(0 if same else 1)


func _job(k: int) -> void:
	results[k] = _run(jobs[k])


func _run(job: Array) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var m := MatchSim.new(
		MatchTactics.build(job[0]), MatchTactics.build(job[1]), squad, squad, job[2]
	)
	m.start_situation(situation)
	m.run_to_end()
	var r := m.result()
	r["hash"] = m.state_hash()
	r["sec"] = (Time.get_ticks_usec() - t0) / 1e6
	r["job"] = job
	return r


func _aggregate(wall: float, same: bool) -> Dictionary:
	var pairs := {}
	var hist := {}
	var anomalies := {}
	var cpu := 0.0
	for r in results:
		cpu += r.sec
		var key: String = r.job[0] + " vs " + r.job[1]
		if not pairs.has(key):
			pairs[key] = {"a": r.job[0], "b": r.job[1], "n": 0, "w": 0, "d": 0, "l": 0}
			for m in METRICS:
				pairs[key][m] = [0.0, 0.0]
		var p: Dictionary = pairs[key]
		p.n += 1
		var g: Array = r.goals
		if g[0] > g[1]:
			p.w += 1
		elif g[0] == g[1]:
			p.d += 1
		else:
			p.l += 1
		for m in METRICS:
			p[m][0] += r[m][0]
			p[m][1] += r[m][1]
		var tg: int = g[0] + g[1]
		hist[tg] = hist.get(tg, 0) + 1
		for k in r.anomalies:
			anomalies[k] = anomalies.get(k, 0) + r.anomalies[k]
	for key in pairs:
		var p: Dictionary = pairs[key]
		for m in METRICS:
			p[m] = [snappedf(p[m][0] / p.n, 0.01), snappedf(p[m][1] / p.n, 0.01)]
	var total_goals := 0
	for k in hist:
		total_goals += k * hist[k]
	# 전술별 종합 (A쪽으로 뛴 경기 기준 승점)
	var table := {}
	for key in pairs:
		var p: Dictionary = pairs[key]
		if not table.has(p.a):
			table[p.a] = {"n": 0, "pts": 0, "gf": 0.0, "ga": 0.0}
		var row: Dictionary = table[p.a]
		row.n += p.n
		row.pts += p.w * 3 + p.d
		row.gf += p.goals[0] * p.n
		row.ga += p.goals[1] * p.n
	return {
		"metrics94": _metrics94(),
		"situation": situation,
		"matches": results.size(),
		"wall_sec": snappedf(wall, 0.01),
		"sec_per_match": snappedf(cpu / results.size(), 0.001),
		"deterministic": same,
		"goals_per_match": snappedf(float(total_goals) / results.size(), 0.01),
		"goal_hist": hist,
		"anomalies": anomalies,
		"per_preset": table,
		"pairs": pairs.values(),
	}


## §9.4 지표: 팀-경기 단위 평균·최소·최대 (전체 + 전술별 평균)
func _metrics94() -> Dictionary:
	var all := {}
	var per := {}
	for r in results:
		for side in 2:
			var md: Dictionary = r.metrics["home" if side == 0 else "away"]
			var flat := md.duplicate()
			flat.erase("nonsense")
			for k in md.nonsense:
				flat[k.trim_prefix("nonsense_")] = md.nonsense[k]
			var pre: String = r.job[side]
			if not per.has(pre):
				per[pre] = {}
			for k in flat:
				var v := float(flat[k])
				if not all.has(k):
					all[k] = [0.0, 1e18, -1e18, 0]
				var a: Array = all[k]
				a[0] += v
				a[1] = minf(a[1], v)
				a[2] = maxf(a[2], v)
				a[3] += 1
				per[pre][k] = per[pre].get(k, 0.0) + v
				per[pre]["_n_" + k] = per[pre].get("_n_" + k, 0) + 1
	var out := {"all": {}, "per_preset": {}}
	for k in all:
		var a: Array = all[k]
		out.all[k] = [snappedf(a[0] / a[3], 0.001), snappedf(a[1], 0.001), snappedf(a[2], 0.001)]
	for pre in per:
		var row := {}
		for k in per[pre]:
			if not k.begins_with("_n_"):
				row[k] = snappedf(per[pre][k] / per[pre]["_n_" + k], 0.001)
		out.per_preset[pre] = row
	return out


func _write(base: String, rep: Dictionary) -> void:
	var f := FileAccess.open(base + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "  "))
	f.close()
	var c := FileAccess.open(base + ".csv", FileAccess.WRITE)
	var head := ["a", "b", "n", "w", "d", "l"]
	for m in METRICS:
		head.append(m + "_a")
		head.append(m + "_b")
	c.store_line(",".join(head))
	for p in rep.pairs:
		var row := [p.a, p.b, p.n, p.w, p.d, p.l]
		for m in METRICS:
			row.append(p[m][0])
			row.append(p[m][1])
		c.store_line(",".join(row.map(func(x): return str(x))))
	c.close()
	print("저장: ", ProjectSettings.globalize_path(base + ".json"), " / .csv")


func _table(rep: Dictionary) -> String:
	var s := "\n전술(A쪽) | 경기 | 승점/경기 | 득 | 실\n"
	var keys: Array = rep.per_preset.keys()
	keys.sort_custom(
		func(x, y):
			return (
				rep.per_preset[x].pts / float(rep.per_preset[x].n)
				> rep.per_preset[y].pts / float(rep.per_preset[y].n)
			)
	)
	for k in keys:
		var r: Dictionary = rep.per_preset[k]
		s += (
			"%s | %d | %.2f | %.2f | %.2f\n" % [k, r.n, r.pts / float(r.n), r.gf / r.n, r.ga / r.n]
		)
	s += "§9.4 지표 (평균 / 최소 / 최대, 팀-경기 단위)\n"
	for k in rep.metrics94.all:
		s += "  %-24s %s\n" % [k, rep.metrics94.all[k]]
	s += "경기당 득점 %.2f, 분포 %s\n이상 움직임 %s" % [rep.goals_per_match, rep.goal_hist, rep.anomalies]
	return s
