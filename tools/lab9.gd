extends SceneTree
## 실험실 §9 (TACTICS §9.5·9.7): 시나리오 JSON을 읽어 돌리고 JSONL + 요약을 남긴다.
## 실행: powershell -NoProfile -File tools/run_godot.ps1 --headless --path .
##       --script res://tools/lab9.gd ++ --scenario=res://tests/scenarios/MATRIX_presets.json
## 옵션: --seeds=N (시나리오 값 덮어쓰기) --threads=K --out=user://lab9 --engine=<커밋 id>
## 지원 kind: matrix(보수 행렬·지배/쓸모없는 전략·내시 서포트·사이클·가설), sensitivity(단조 방향).
## drill·counter_loop은 아직 → 결과에 skipped로 남긴다.
## shortcut: 매트릭스 시드는 고정 개수(순차 정지 없음), 시드 수가 커지면 신뢰구간이 0을 벗어날 때 멈추게

## 명세 속 철학 이름 → 지금 있는 프리셋 (프리셋 20개 id가 정해지면 교체)
const ALIAS := {
	"positional_play": "possession_433",
	"low_block": "lowblock_4231",
	"direct_long": "direct_442",
	"gegenpress": "press_433",
	"counter": "counter_442",
	"zone_press_442": "balanced_442",
}
const AXIS := {"possession": 0, "press": 1, "marking": 2, "structure": 3}

var jobs: Array = []
var results: Array = []
var squad: Array
var opt := {"seeds": "", "threads": str(OS.get_processor_count()), "out": "user://lab9"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	if not opt.has("scenario"):
		printerr("--scenario=res://tests/scenarios/....json 필요")
		quit(2)
		return
	var sc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(opt.scenario))
	squad = MatchSquad.make(20261204, 65.0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(opt.out))
	var summary: Dictionary
	match sc.kind:
		"matrix":
			summary = _matrix(sc)
		"sensitivity":
			summary = _sensitivity(sc)
		_:
			summary = {"id": sc.id, "kind": sc.kind, "skipped": "아직 구현 안 됨"}
	summary["engine"] = "git:" + opt.get("engine", "?")  # 하위 프로세스는 안 띄운다(창 방지)
	var f := FileAccess.open(opt.out + "/" + sc.id + ".summary.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(summary, "  "))
	f.close()
	print(JSON.stringify(summary.get("print", summary), "  "))
	print("저장: ", ProjectSettings.globalize_path(opt.out + "/" + sc.id), ".jsonl / .summary.json")
	quit(1 if summary.get("fail", []).size() > 0 else 0)


# ---------------------------------------------------------------- 실행


func _run_jobs(id: String) -> void:
	results.resize(jobs.size())
	var t0 := Time.get_ticks_msec()
	var gid := WorkerThreadPool.add_group_task(_job, jobs.size(), int(opt.threads))
	WorkerThreadPool.wait_for_group_task_completion(gid)
	var f := FileAccess.open(opt.out + "/" + id + ".jsonl", FileAccess.WRITE)
	for r in results:
		f.store_line(JSON.stringify(r))
	f.close()
	print("%s: %d경기 %.1f초" % [id, jobs.size(), (Time.get_ticks_msec() - t0) / 1000.0])


func _job(k: int) -> void:
	var j: Dictionary = jobs[k]
	var t0 := Time.get_ticks_usec()
	var m := MatchSim.new(
		MatchTactics.build(j.home, j.get("home_axes", [])),
		MatchTactics.build(j.away, j.get("away_axes", [])),
		squad,
		squad,
		j.seed
	)
	m.run_to_end()
	var r := m.result()
	var mt: Dictionary = r.metrics
	var flat := {}
	for side in ["home", "away"]:
		for key in mt[side]:
			if key == "nonsense":
				for n in mt[side].nonsense:
					flat[side + "." + n] = mt[side].nonsense[n]
			else:
				flat[side + "." + key] = mt[side][key]
	results[k] = {
		"job": j,
		"goals": r.goals,
		"xg": [mt.home.xg, mt.away.xg],
		"metrics": flat,
		"wall_s": snappedf((Time.get_ticks_usec() - t0) / 1e6, 0.01),
	}


func _tac(name: String) -> String:
	var n := name.trim_prefix("preset:")
	n = ALIAS.get(n, n)
	assert(MatchTactics.PRESETS.has(n), "모르는 프리셋: " + n)
	return n


func _seed_list(sc: Dictionary, key: String, fallback: int) -> Array:
	var n := fallback
	var s = sc.get("seeds", {})
	if s is Dictionary:
		n = int(s.get(key, s.get("count", fallback)))
	elif s is float:
		n = int(s)
	if opt.seeds != "":
		n = int(opt.seeds)
	return range(1000, 1000 + n)


# ---------------------------------------------------------------- 상성 매트릭스 (§9.5)


func _matrix(sc: Dictionary) -> Dictionary:
	var tacs: Array = []
	for t in sc.tactics:
		if t == "preset:*":
			tacs.append_array(MatchTactics.PRESETS.keys())
		else:
			tacs.append(_tac(t))
	var seeds := _seed_list(sc, "min", 10)
	var n := tacs.size()
	for a in n:
		for b in range(a, n):
			for s in seeds:
				jobs.append({"home": tacs[a], "away": tacs[b], "seed": s, "a": a, "b": b})
				if a != b and sc.get("home_away_swap", true):
					jobs.append({"home": tacs[b], "away": tacs[a], "seed": s, "a": b, "b": a})
	_run_jobs(sc.id)
	# 표본: d[i][j] = i 관점 xG 차 목록 (홈/원정 둘 다)
	var d := []
	var pts := []
	for i in n:
		d.append([])
		pts.append([])
		for j in n:
			d[i].append([])
			pts[i].append([])
	var home_bias := []
	for r in results:
		var a: int = r.job.a
		var b: int = r.job.b
		var x: float = r.xg[0] - r.xg[1]
		var g: Array = r.goals
		var p := 3.0 if g[0] > g[1] else (1.0 if g[0] == g[1] else 0.0)
		var q := 3.0 if g[1] > g[0] else (1.0 if g[0] == g[1] else 0.0)
		home_bias.append(x)
		d[a][b].append(x)
		pts[a][b].append(p)
		if a != b:
			d[b][a].append(-x)
			pts[b][a].append(q)
	var mean := []
	var lo := []
	var hi := []
	var ppg := []
	for i in n:
		mean.append([])
		lo.append([])
		hi.append([])
		ppg.append([])
		for j in n:
			var st := _stats(d[i][j])
			mean[i].append(snappedf(st[0], 0.001))
			lo[i].append(snappedf(st[0] - 1.96 * st[1], 0.001))
			hi[i].append(snappedf(st[0] + 1.96 * st[1], 0.001))
			ppg[i].append(snappedf(_stats(pts[i][j])[0], 0.01))
	var warn := []
	var fail := []
	# 거울전 ≈ 0 (엔진 편향 검사)
	for i in n:
		if lo[i][i] > 0.0 or hi[i][i] < 0.0:
			warn.append("mirror_not_zero:%s %.2f" % [tacs[i], mean[i][i]])
	var hb := _stats(home_bias)
	if absf(hb[0]) > 2.0 * hb[1]:
		warn.append("home_bias %.3f (±%.3f) — 홈 이점은 아직 없으니 0이어야" % [hb[0], hb[1]])
	# 지배 / 쓸모없는 전략
	var dominant := []
	for i in n:
		var all_pos := true
		for j in n:
			if j != i and lo[i][j] <= 0.0:
				all_pos = false
		if all_pos:
			dominant.append(tacs[i])
	if dominant.size() > 0:
		fail.append("dominant_strategy:" + ",".join(dominant))
	var dominated := []
	for i in n:
		for k in n:
			if k == i:
				continue
			var better := true
			for j in n:
				if j == i or j == k:
					continue
				if not (mean[k][j] > mean[i][j]):
					better = false
			if better and n > 2:
				dominated.append("%s<%s" % [tacs[i], tacs[k]])
				break
	if dominated.size() > 0:
		warn.append("dominated:" + ",".join(dominated))
	# 내시 균형 (가상 플레이) 서포트
	var nash := _fictitious_play(mean, 20000)
	var support := 0
	var nash_out := {}
	for i in n:
		nash_out[tacs[i]] = snappedf(nash[i], 0.001)
		if nash[i] > 0.02:
			support += 1
	for c in sc.get("checks", []):
		if c.begins_with("nash_support_min:") and support < int(c.split(":")[1]):
			warn.append("nash_support %d < %s" % [support, c.split(":")[1]])
	# 유의한 3-사이클
	var cycles := []
	for a in n:
		for b in n:
			for c in n:
				if a < b and a < c and b != c:
					if lo[a][b] > 0 and lo[b][c] > 0 and lo[c][a] > 0:
						cycles.append("%s>%s>%s>%s" % [tacs[a], tacs[b], tacs[c], tacs[a]])
	# 가설 (목표 사이클)
	var hyp := {}
	for h in sc.get("hypotheses", {}):
		var rows := []
		for e in sc.hypotheses[h]:
			var ia := tacs.find(_tac(e[0]))
			var ib := tacs.find(_tac(e[2]))
			if ia < 0 or ib < 0:
				rows.append({"pair": e, "status": "skipped (전술 없음)"})
				continue
			var sgn := 1.0 if e[1] == ">" else -1.0
			var ok: bool = sgn * mean[ia][ib] > 0.0
			var sig: bool = lo[ia][ib] > 0.0 if sgn > 0 else hi[ia][ib] < 0.0
			(
				rows
				. append(
					{
						"pair": "%s %s %s" % e,
						"mean": mean[ia][ib],
						"dir_ok": ok,
						"significant": sig,
					}
				)
			)
		hyp[h] = rows
	var table := {}
	for i in n:
		var row := {}
		var avg := 0.0
		for j in n:
			row[tacs[j]] = mean[i][j]
			avg += mean[i][j]
		row["_avg"] = snappedf(avg / n, 0.001)
		row["_ppg_avg"] = snappedf(_row_mean(ppg[i], i), 0.01)
		table[tacs[i]] = row
	var out := {
		"id": sc.id,
		"kind": "matrix",
		"payoff": "xg_diff_per90",
		"seeds": seeds.size(),
		"matches": results.size(),
		"tactics": tacs,
		"M": mean,
		"ci_lo": lo,
		"ci_hi": hi,
		"ppg": ppg,
		"home_bias": [snappedf(hb[0], 0.001), snappedf(hb[1], 0.001)],
		"nash": nash_out,
		"nash_support": support,
		"cycles": cycles,
		"hypotheses": hyp,
		"warn": warn,
		"fail": fail,
	}
	out["print"] = {
		"rows(i 관점 xG차/90, _avg, 승점/경기)": table,
		"nash": nash_out,
		"cycles": cycles,
		"hypotheses": hyp,
		"warn": warn,
		"fail": fail,
	}
	return out


func _row_mean(row: Array, skip: int) -> float:
	var s := 0.0
	var c := 0
	for j in row.size():
		if j != skip:
			s += row[j]
			c += 1
	return s / maxf(c, 1)


## 평균, 표준오차
func _stats(a: Array) -> Array:
	if a.is_empty():
		return [0.0, 1e9]
	var m := 0.0
	for x in a:
		m += x
	m /= a.size()
	if a.size() < 2:
		return [m, 1e9]
	var v := 0.0
	for x in a:
		v += (x - m) * (x - m)
	v /= a.size() - 1
	return [m, sqrt(v / a.size())]


## 대칭 영합 게임의 균형 근사: 가상 플레이 (Brown). 행 i의 혼합 전략 빈도
static func _fictitious_play(m: Array, iters: int) -> PackedFloat32Array:
	var n := m.size()
	var cnt := PackedFloat32Array()
	cnt.resize(n)
	var payoff := PackedFloat32Array()  # 지금까지 상대 빈도에 대한 각 전략의 누적 보수
	payoff.resize(n)
	var cur := 0
	for it in iters:
		cnt[cur] += 1.0
		for i in n:
			payoff[i] += m[i][cur]
		var best := 0
		for i in n:
			if payoff[i] > payoff[best]:
				best = i
		cur = best
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = cnt[i] / iters
	return out


# ---------------------------------------------------------------- 민감도 (§9.3)


func _sensitivity(sc: Dictionary) -> Dictionary:
	var home := _tac(sc.base.home.tactic)
	var away := _tac(sc.base.away.tactic)
	var path: PackedStringArray = sc.vary.path.split(".")  # 예: home.axes.press
	var side := path[0]
	var ax: int = AXIS[path[2]]
	var vals: Array = sc.vary.values
	var seeds := range(1000, 1000 + int(opt.seeds if opt.seeds != "" else sc.matches_per_value))
	for vi in vals.size():
		for s in seeds:
			var base: Array = (
				MatchTactics.PRESETS[home if side == "home" else away].axes.duplicate()
			)
			base[ax] = vals[vi]
			var j := {"home": home, "away": away, "seed": s, "vi": vi}
			j[side + "_axes"] = base
			jobs.append(j)
	_run_jobs(sc.id)
	var by := {}
	for r in results:
		for k in r.metrics:
			if not by.has(k):
				by[k] = []
				for v in vals:
					by[k].append([])
			by[k][r.job.vi].append(float(r.metrics[k]))
	var checks := []
	var fail := []
	for e in sc.expect:
		var series := []
		for v in vals.size():
			series.append(snappedf(_stats(by[e.metric][v])[0], 0.001))
		var ok := true
		for v in range(1, series.size()):
			if signf(series[v] - series[v - 1]) != signf(e.sign):
				ok = false
		checks.append(
			{"metric": e.metric, "sign": e.sign, "values": vals, "means": series, "ok": ok}
		)
		if not ok:
			fail.append("not_monotonic:" + e.metric)
	var out := {"id": sc.id, "kind": "sensitivity", "checks": checks, "fail": fail}
	out["print"] = {"checks": checks, "fail": fail}
	return out
