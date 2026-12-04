class_name MatchMetrics
extends RefCounted
## §9.4 지표 표본 + "말이 안 되는 움직임" 감지 8개 — 3Hz(팀 두뇌 틱)로 표본. 이벤트성 지표는 MatchSim 훅에서 센다.

const NONSENSE := [
	"nonsense_overlap",
	"nonsense_offrole",
	"nonsense_no_reaction",
	"nonsense_idle",
	"nonsense_jitter",
	"nonsense_line_without_pressure",
	"nonsense_rest_defense",
	"nonsense_no_reason",
]
const DT := float(MatchSim.TEAM_EVERY) / MatchSim.HZ
## 이 이유 코드로 앵커에서 멀어진 건 정상 (추격·압박·마크·수신 등)
const FAR_OK := [
	"chase",
	"receive",
	"press",
	"jockey",
	"cover",
	"mark",
	"track_runner",
	"on_ball",
	"restart",
	"run"
]


static func sample(s: MatchSim) -> void:
	if s.restart != MatchSim.Restart.NONE:
		return
	var b := s.ball2()
	for t in 2:
		_sample_team(s, t, b)
	_overlap(s, b)
	_obligations(s)


static func _sample_team(s: MatchSim, t: int, b: Vector2) -> void:
	var has := s.poss_team == t and s.owner >= 0 and s.team[s.owner] == t
	var bu := s.to_u(t, b)
	var ph := s.phase[t]
	# 공격 1/3·박스 진입
	if has:
		if bu > 70.0 and not s.in_final[t]:
			s.st.final_third_entries[t] += 1
		s.in_final[t] = bu > 65.0 if s.in_final[t] else bu > 70.0
		var in_box := bu > 105.0 - MatchSim.BOX_D and absf(s.to_v(t, b)) < MatchSim.BOX_HW
		if in_box and not s.in_box[t]:
			s.st.box_entries[t] += 1
			if s.prof_on:  # 계측: 박스 진입 직전 행동 (pass = 패스 받음, 그 밖 = 운반)
				var bk := "boxin_%d_%s" % [t, s.last_act]
				s.prof[bk] = s.prof.get(bk, 0) + 1
				var nd := 99.0
				var nin := 0
				for k in range((1 - t) * 11, (1 - t) * 11 + 11):
					nd = minf(nd, s.pos[k].distance_to(b))
					var ku := s.to_u(t, s.pos[k])
					nin += 1 if ku > 105.0 - MatchSim.BOX_D and absf(s.to_v(t, s.pos[k])) < MatchSim.BOX_HW else 0
				var dk2 := "boxin_nd_%d_%d" % [t, mini(int(nd), 6)]
				s.prof[dk2] = s.prof.get(dk2, 0) + 1
				s.prof["boxin_def_%d" % t] = s.prof.get("boxin_def_%d" % t, 0) + nin
				s.prof["boxin_v_%d" % t] = s.prof.get("boxin_v_%d" % t, 0.0) + absf(s.to_v(t, b))
		s.in_box[t] = in_box
	else:
		s.in_final[t] = false
		s.in_box[t] = false
	# 빌드업 자유인
	if has and ph == MatchSim.Phase.BUILD:
		s.st.buildup_samples[t] += 1
		for i in range(t * 11 + 1, t * 11 + 11):
			if i == s.owner or s.pos[i].distance_to(b) > 35.0:
				continue
			var k := s._nearest1(1 - t, s.pos[i])
			if s.pos[k].distance_to(s.pos[i]) > 6.0:
				s.st.free_man_samples[t] += 1
				break
	# 레스트 디펜스: 공격 중 공보다 5m 이상 뒤 필드 선수 3명 미만이 3초 이상
	if has and ph != MatchSim.Phase.TRANS_WIN:
		var behind := 0
		for i in range(t * 11 + 1, t * 11 + 11):
			if s.to_u(t, s.pos[i]) < bu - 5.0:
				behind += 1
		s.ns_rest[t] = s.ns_rest[t] + DT if behind < 3 else 0.0
		if s.ns_rest[t] >= 3.0 and s.ns_rest[t] < 3.0 + DT:
			s.nonsense("nonsense_rest_defense", t)
	else:
		s.ns_rest[t] = 0.0
	# 형태 붕괴: 수비 블록 국면에서 세로 폭 > 45m 또는 백라인 평탄도 표준편차 > 3m 가 2초 이상
	if ph == MatchSim.Phase.BLOCK or ph == MatchSim.Phase.PRESS:
		var umin := 999.0
		var umax := -999.0
		for i in range(t * 11 + 1, t * 11 + 11):
			var u := s.to_u(t, s.pos[i])
			umin = minf(umin, u)
			umax = maxf(umax, u)
		var bl: Array = s.back_line[t]
		var mean := 0.0
		for i in bl:
			mean += s.to_u(t, s.pos[i])
		mean /= maxf(bl.size(), 1)
		var vsum := 0.0
		for i in bl:
			vsum += pow(s.to_u(t, s.pos[i]) - mean, 2)
		var sd := sqrt(vsum / maxf(bl.size(), 1))
		var bad := umax - umin > 45.0 or sd > 3.0
		s.shape_bad[t] = s.shape_bad[t] + DT if bad else 0.0
		if s.shape_bad[t] >= 2.0 and s.shape_bad[t] < 2.0 + DT:
			s.st.shape_breaks[t] += 1
	# 선수별: 앵커 이탈·멈춤·목표 흔들림
	for i in range(t * 11, t * 11 + 11):
		var far: bool = s.pos[i].distance_to(s.anchor[i]) > 35.0 and not (s.why[i] in FAR_OK)
		s.ns_off[i] = s.ns_off[i] + DT if far and i % 11 != 0 else 0.0
		if s.ns_off[i] >= 5.0 and s.ns_off[i] < 5.0 + DT:
			s.nonsense("nonsense_offrole", t)
		var idle := (
			i % 11 != 0
			and s.pos[i].distance_to(b) < 25.0
			and s.vel[i].length() < 0.3
			and s.owner != i
		)
		s.ns_idle[i] = s.ns_idle[i] + DT if idle else 0.0
		if s.ns_idle[i] >= 4.0 and s.ns_idle[i] < 4.0 + DT:
			s.nonsense("nonsense_idle", t)
		var cell := _cell(s.tgt[i])
		if cell != s.jit_cell[i]:
			if cell == s.jit_prev[i]:
				s.jit_flips[i] += 1
				if s.jit_flips[i] == 1:
					s.jit_t0[i] = s.tick
			s.jit_prev[i] = s.jit_cell[i]
			s.jit_cell[i] = cell
		if s.jit_flips[i] > 0 and s.tick - s.jit_t0[i] > 3 * MatchSim.HZ:
			s.jit_flips[i] = 0
		if s.jit_flips[i] >= 4:
			s.nonsense("nonsense_jitter", t)
			s.jit_flips[i] = 0


static func _cell(p: Vector2) -> int:
	return int((p.x + 52.5) * 0.5) + int((p.y + 34.0) * 0.5) * 64


## 같은 팀 두 선수가 2m 안에 2초 이상 (공 3m 안 경합은 제외)
static func _overlap(s: MatchSim, b: Vector2) -> void:
	var ps := s.pos
	for t in 2:
		for i in range(t * 11, t * 11 + 11):
			for k in range(i + 1, t * 11 + 11):
				var key := i * MatchSim.N + k
				var close := ps[i].distance_squared_to(ps[k]) < 4.0
				if close and ps[i].distance_squared_to(b) < 9.0:
					close = false
				if not close:
					s.ns_pair[key] = 0.0
					continue
				var v := s.ns_pair[key] + DT
				s.ns_pair[key] = v
				if v >= 2.0 and v < 2.0 + DT:
					s.nonsense("nonsense_overlap", t)


## 반응 의무(1번 배정·인계 받음) 뒤 1초 안에 목표가 안 바뀌면 실패
static func _obligations(s: MatchSim) -> void:
	var keep: Array = []
	for ob in s.obligations:
		if s.tick - ob[1] < MatchSim.HZ:
			keep.append(ob)
			continue
		var i: int = ob[0]
		var t := s.team[i]
		s.st.obligations[t] += 1
		if s.tgt[i].distance_to(ob[2]) < 1.0 and s.why[i] == ob[3]:
			s.nonsense("nonsense_no_reaction", t)
	s.obligations = keep


## 경기 결과용 §9.4 지표 (팀별)
static func report(s: MatchSim) -> Dictionary:
	var st: Dictionary = s.st
	var tot: int = st.poss_ticks[0] + st.poss_ticks[1]
	var out := {}
	for t in 2:
		var o := 1 - t
		var p := {}
		p.goals = st.goals[t]
		p.xg = snappedf(st.xg[t], 0.01)
		p.shots = st.shots[t]
		p.possession = snappedf(100.0 * st.poss_ticks[t] / maxf(tot, 1), 0.1)
		p.passes = st.passes[t]
		p.pass_acc = snappedf(100.0 * st.passes_ok[t] / maxf(st.passes[t], 1), 0.1)
		p.progressive_passes = st.fwd_passes[t]
		p.final_third_entries = st.final_third_entries[t]
		p.box_entries = st.box_entries[t]
		p.ppda = snappedf(st.ppda_pass[o] / maxf(st.def_actions[t], 1), 0.01)
		p.press_success = snappedf(st.press_wins5[t] / maxf(st.press_starts[t], 1), 0.001)
		p.counterpress_regain_5s = snappedf(st.cp_regain5[t] / maxf(st.cp_losses[t], 1), 0.001)
		p.behind_line_exposure = st.behind_line[t]
		p.shape_breaks = st.shape_breaks[t]
		p.offsides = st.offsides[t]
		p.fouls = st.fouls[t]
		p.cards = 0  # shortcut: 카드 없음, 판정 단계에서
		p.corners = st.corners[t]
		p.handover_gap = st.handover_gap[t]
		p.free_man_time = snappedf(st.free_man_samples[t] / maxf(st.buildup_samples[t], 1), 0.001)
		p.reaction_latency = snappedf(s.latency_sum[t] / maxf(s.latency_n[t], 1), 0.001)
		p.interceptions = st.interceptions[t]
		p.tackles = st.tackles[t]
		var en := 0.0
		for i in range(t * 11 + 1, t * 11 + 11):
			en += s.energy[i]
		p.stamina_end = snappedf(en / 10.0, 0.001)  # 필드 선수 평균 남은 체력
		p.long_ball_ratio = snappedf(st.long_passes[t] / maxf(st.passes[t], 1), 0.001)
		var ns := {}
		for k in NONSENSE:
			ns[k] = st.nonsense[t].get(k, 0)
		ns.no_reaction_rate = snappedf(ns.nonsense_no_reaction / maxf(st.obligations[t], 1), 0.001)
		p.nonsense = ns
		out["home" if t == 0 else "away"] = p
	return out
