extends SceneTree
## 경기 1판 구간별 시간 (헤드리스). godot --headless --path . -s tools/match_prof.gd


func _initialize() -> void:
	var ua := OS.get_cmdline_user_args()  # ++ 홈 원정 시드
	var sq := MatchSquad.make(20261204, 65.0, 8.0)
	var s := MatchSim.new(
		MatchTactics.build(ua[0] if ua.size() > 1 else "counter_442"),
		MatchTactics.build(ua[1] if ua.size() > 1 else "press_433"),
		sq,
		sq,
		int(ua[2]) if ua.size() > 2 else 3
	)
	s.prof_on = true
	s.record_events = true
	var t0 := Time.get_ticks_usec()
	s.run_to_end()
	var tot := Time.get_ticks_usec() - t0
	print("total %.2fs  ticks %d  %.4f ms/tick" % [tot / 1e6, s.tick, tot / 1000.0 / s.tick])
	var keys: Array = s.prof.keys()
	keys.sort_custom(func(a, b): return s.prof[a] > s.prof[b])
	for k in keys:
		if k.begins_with("dec_") or k.begins_with("pdu_") or k.begins_with("cal_") or k.begins_with("x") or k.begins_with("loss_") or k.begins_with("boxin_"):
			print("  %s %s" % [k, s.prof[k]])
			continue
		print("  %-12s %7.2fs  %5.1f%%" % [k, s.prof[k] / 1e6, 100.0 * s.prof[k] / tot])
	for t in 2:
		var ld := 0.0
		for i in range(t * 11 + 1, t * 11 + 11):
			ld += s.hi_load[i]
		print(
			(
				"팀%d 고강도 부하 평균 %.0f, 남은 체력 %.3f"
				% [t, ld / 10.0, s.result().metrics["home" if t == 0 else "away"].stamina_end]
			)
		)
	# 슈팅 분석: 슈팅 직전 사건(소유 획득 후 몇 초), 거리, xG
	var last_win := [-99999, -99999]
	var shots := []
	for ev in s.events:
		if ev.type == "win" or ev.type == "restart":
			last_win[ev.team] = ev.tick
		elif ev.type == "shot":
			shots.append([ev.team, (ev.tick - last_win[ev.team]) / 60.0, ev.dist, ev.xg, ev.out])
	var buckets := {}
	for sh in shots:
		var b := "fast<10s" if sh[1] < 10.0 else "slow"
		var d: Array = buckets.get(b, [0, 0.0, 0.0])
		d[0] += 1
		d[1] += sh[3]
		d[2] += sh[2]
		buckets[b] = d
	for b in buckets:
		var d: Array = buckets[b]
		print("슈팅 %s: %d개 xG합 %.2f 평균거리 %.1f" % [b, d[0], d[1], d[2] / d[0]])
	print("st: ", JSON.stringify(s.st))
	print("실제 플레이 시간 %.1f분" % (s.live_ticks / 3600.0))
	quit()
