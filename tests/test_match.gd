extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_match.gd
## 경기 시뮬 코어: 결정성, 오프사이드, 골, 라인 아웃, 성능 상한

## 성능 상한은 장비 부하에 덜 흔들리게 "같은 시점 보정 루프 대비 배수"로 본다.
## 경기 전·후 보정 루프(고정 GDScript 연산)를 재서 평균 → 경기 시간 / 보정 시간.
const PERF_RATIO_MAX := 70.0  # 한가할 때 약 40, 부하 2~3배일 때 48~55. 1.75배 회귀부터 잡힘
const PERF_HARD_SEC := 90.0  # 부하가 아무리 커도 이건 넘으면 이상

var failed := 0
var squad: Array


func check(cond: bool, msg: String) -> void:
	if not cond:
		failed += 1
		push_error("FAIL: " + msg)


func _sim(seed := 1, a := "balanced_442", b := "possession_433") -> MatchSim:
	return MatchSim.new(MatchTactics.build(a), MatchTactics.build(b), squad, squad, seed)


## 재개 없이 열린 플레이 상태로 (테스트 배치용)
func _open_play(m: MatchSim) -> void:
	m.restart = MatchSim.Restart.NONE
	m.owner = -1
	m.b_vel = Vector3.ZERO


func _initialize() -> void:
	squad = MatchSquad.make(42, 65.0)
	_test_determinism()
	_test_goal()
	_test_throw_in()
	_test_offside()
	_test_full_match()
	print("match tests: OK" if failed == 0 else "match tests: %d FAILED" % failed)
	quit(failed)


func _test_determinism() -> void:
	var a := _sim(7)
	var b := _sim(7)
	var c := _sim(8)
	for k in 20 * 60 * MatchSim.HZ:  # 20분
		a.step()
		b.step()
		c.step()
	check(a.state_hash() == b.state_hash(), "같은 시드 = 같은 상태")
	check(a.result().hash() == b.result().hash(), "같은 시드 = 같은 지표")
	check(a.state_hash() != c.state_hash(), "다른 시드 = 다른 상태")


func _test_goal() -> void:
	var m := _sim()
	_open_play(m)
	var d := m.dirs[0]  # 팀 0이 공격하는 골로 굴린다
	m.b_pos = Vector3(d * (MatchSim.HL - 3.0), MatchSim.BALL_R, 0.5)
	m.b_vel = Vector3(d * 15.0, 0, 0)
	m.last_touch = 9
	for i in MatchSim.N:  # 아무도 못 건드리게 멀리
		m.pos[i] = Vector2(-d * 30.0, 0)
		m.tgt[i] = m.pos[i]
	for k in 30:
		m.step()
	check(m.st.goals[0] == 1, "골 인정 (%s)" % [m.st.goals])
	check(m.restart == MatchSim.Restart.KICKOFF and m.restart_team == 1, "실점 팀 킥오프")


func _test_throw_in() -> void:
	var m := _sim()
	_open_play(m)
	m.b_pos = Vector3(0, MatchSim.BALL_R, MatchSim.HW - 1.0)
	m.b_vel = Vector3(0, 0, 10.0)
	m.last_touch = 3  # 팀 0이 마지막 터치
	for i in MatchSim.N:
		m.pos[i] = Vector2(-20.0 + i, -20.0)
		m.tgt[i] = m.pos[i]
	for k in 20:
		m.step()
	check(m.restart == MatchSim.Restart.THROW and m.restart_team == 1, "터치라인 → 상대 스로인")
	check(m.st.throws[1] == 1, "스로인 집계")


func _test_offside() -> void:
	var m := _sim()
	_open_play(m)
	var t := 0
	var passer := 6
	var rcv := 10
	# 상대 필드 선수는 u 60(패스길에서 멀리 양옆), 받는 선수는 그보다 뒤(u 66)
	for k in range(11, 22):
		var side := 1.0 if k % 2 == 0 else -1.0
		m.pos[k] = m.to_world(t, 60.0 if k != 11 else 100.0, side * (22.0 + k % 5))
	for k in range(0, 11):
		m.pos[k] = m.to_world(t, 50.0, (k - 5) * 3.0)
	m.pos[rcv] = m.to_world(t, 66.0, 0.0)
	for i in MatchSim.N:
		m.tgt[i] = m.pos[i]
		m.vel[i] = Vector2.ZERO
	m.b_pos = Vector3(m.pos[passer].x, MatchSim.BALL_R, m.pos[passer].y)
	m.poss_team = t
	m._team_brain(t)
	check(absf(m.offside_u[t] - 60.0) < 0.5, "오프사이드 라인 = 뒤에서 두 번째 (%.1f)" % m.offside_u[t])
	m._gain(passer)
	m._kick_pass(passer, rcv, m.pos[rcv], false, 0.0)
	check(m.offside_mask & (1 << rcv), "패스 순간 오프사이드 위치 표시")
	for k in 6 * MatchSim.HZ:
		m.step()
		if m.st.offsides[t] > 0:
			break
		if m.owner >= 0:
			break
	check(m.st.offsides[t] == 1, "오프사이드 판정")
	check(m.restart == MatchSim.Restart.FREE_KICK and m.restart_team == 1, "상대 간접 프리킥")


func _test_full_match() -> void:
	var m := _sim(3, "counter_442", "press_433")
	var c0 := _calib()
	var t0 := Time.get_ticks_msec()
	m.run_to_end()
	var sec := (Time.get_ticks_msec() - t0) / 1000.0
	var cal := (c0 + _calib()) / 2.0
	var r := m.result()
	var ratio := sec / cal
	print("90분 1경기 %.2f초 (보정 %.3f초, 배수 %.1f): %s" % [sec, cal, ratio, JSON.stringify(r)])
	check(ratio < PERF_RATIO_MAX, "성능 배수 상한 %.0f (실제 %.1f)" % [PERF_RATIO_MAX, ratio])
	check(sec < PERF_HARD_SEC, "절대 상한 %.0f초 (실제 %.2f초)" % [PERF_HARD_SEC, sec])
	check(m.minute() > 89.0, "90분 끝까지")
	check(r.goals[0] + r.goals[1] <= 12, "득점 폭주 없음 %s" % [r.goals])
	check(r.shots[0] + r.shots[1] >= 4, "슈팅이 나온다 %s" % [r.shots])
	check(not r.anomalies.has("nan"), "NaN 없음")
	check(not r.anomalies.has("ball_stuck"), "공 멈춤 없음")


## 보정 루프: 시뮬과 비슷한 연산(Vector2·Packed 배열·분기)을 고정 횟수. 장비 속도·부하 기준값(초)
func _calib() -> float:
	var ps := PackedVector2Array()
	ps.resize(22)
	for k in 22:
		ps[k] = Vector2(k * 3.0 - 30.0, (k % 7) * 5.0 - 15.0)
	var t0 := Time.get_ticks_usec()
	var acc := 0.0
	for n in 400000:
		var p := ps[n % 22]
		for k in 22:
			var dv := ps[k] - p
			var d2 := dv.length_squared()
			if d2 < 400.0:
				acc += dv.normalized().dot(Vector2.RIGHT)
		ps[n % 22] = p + Vector2(0.001, -0.001)
	var sec := (Time.get_ticks_usec() - t0) / 1e6
	return sec + acc * 0.0
