class_name MatchDefense
extends RefCounted
## 수비 조직 자동 반응 (TACTICS §8.3) — 팀 두뇌(3Hz)에서 호출. 상태는 MatchSim 배열에 둔다(순환 참조 없음).
## A 라인 리더 상태기계 / B 책임표·인계 / C 1-2-3 배정·한 칸 슬라이드 / D 추적 vs 자리.
## 계산은 진짜 위치(팀 두뇌 = 코칭 공유 이해), 각 선수의 반응은 인지 위치·지연을 거친다(§8.1).

enum Line { HOLD, DROP, STEP_UP, TRAP, DEPTH }
enum D1 { PRESS, JOCKEY }

const STEP_UP_M := 5.0
const TRAP_M := 2.0
const DROP_M := 6.0
const PRESS_R := 4.0  # 공 소유자에게 이 안 + 골문 쪽이면 "압박 있음"


## 팀 t 수비 국면: 라인 목표 u를 정하고(상태기계), 책임표·1-2-3을 갱신한다. 반환 = 라인 목표 u.
static func update(s: MatchSim, t: int, base_line: float, bu: float) -> float:
	var o := 1 - t
	var carrier := s.owner if s.owner >= 0 and s.team[s.owner] == o else -1
	var pressured := carrier >= 0 and _pressured(s, t, carrier)
	if pressured and not s.pressured[t]:
		s.st.press_starts[t] += 1  # 압박 시작 → 5초 안 탈취면 press_success
		s.press_t0[t] = s.tick
		s.emit("press_jump", t, -1)
	s.pressured[t] = pressured
	var line := _line_state(s, t, base_line, bu, carrier, pressured)
	_assign_123(s, t, carrier)
	_responsibility(s, t)
	return line


static func _pressured(s: MatchSim, t: int, c: int) -> bool:
	var cp := s.pos[c]
	var og := s.goal_of(1 - t)  # 우리 골
	for i in range(t * 11 + 1, t * 11 + 11):
		var dv := s.pos[i] - cp
		if dv.length_squared() < PRESS_R * PRESS_R and dv.dot(og - cp) > 0.0:
			return true
	return false


# ---------------------------------------------------------------- A. 라인 컨트롤


static func _line_state(
	s: MatchSim, t: int, base_line: float, bu: float, carrier: int, pressured: bool
) -> float:
	var o := 1 - t
	var prev: int = s.line_state[t]
	var st := Line.HOLD
	var why := "hold"
	# 깊이 보호: 라인 뒤 공간이 GK 커버보다 크고 압박이 없으면 강제 드롭
	var gk := t * 11
	var cover: float = (
		14.0 + 14.0 * s.role[gk][MatchTactics.RUN] * (0.5 + 0.5 * s._a(gk, "sweeping"))
	)
	var runner_near := false
	for k in range(o * 11 + 1, o * 11 + 11):
		var ku := s.to_u(t, s.pos[k])
		if ku < base_line + 5.0:
			runner_near = true
			break
	var back_pass := s.kicker >= 0 and s.team[s.kicker] == o and s.tick - s.kick_tick < 90
	back_pass = back_pass and s.last_pass_du < -3.0
	var ball_away := s.b_vel.x * s.dirs[t] > 3.0 and carrier < 0  # 공이 상대 골 쪽으로 감
	if pressured and s.trap_on[t] and runner_near and carrier >= 0:
		if s.decide_at[carrier] - s.tick < int(0.3 * MatchSim.HZ):
			st = Line.TRAP
			why = "trap:kick_coming"
	if st == Line.HOLD:
		if pressured and carrier >= 0:
			st = Line.STEP_UP
			why = "step_up:pressure"
		elif back_pass:
			st = Line.STEP_UP
			why = "step_up:back_pass"
		elif ball_away:
			st = Line.STEP_UP
			why = "step_up:ball_away"
		elif carrier >= 0 and not pressured and runner_near:
			st = Line.DROP
			why = "drop:free_carrier"
		elif carrier >= 0 and not pressured and base_line > cover + 4.0:
			st = Line.DEPTH
			why = "depth:behind_space"
	var target := base_line
	match st:
		Line.STEP_UP:
			target += STEP_UP_M
		Line.TRAP:
			target += TRAP_M
		Line.DROP:
			target -= DROP_M
		Line.DEPTH:
			target = minf(target, cover)
	target = clampf(target, 4.0, maxf(bu - 2.0, 4.0))
	if st != prev:
		s.line_state[t] = st
		s.line_why[t] = why
		var lead := s.line_leader[t]
		if st == Line.STEP_UP or st == Line.TRAP:
			if not (pressured or back_pass or ball_away):
				s.nonsense("nonsense_line_without_pressure", t)
			s.emit("line_step_up" if st == Line.STEP_UP else "line_trap", t, lead, {"why": why})
		elif st == Line.DROP or st == Line.DEPTH:
			s.emit("line_drop", t, lead, {"why": why})
		# 리더 신호 → 나머지 수비수는 반응 지연 뒤 따른다 (anticipation + 리더 leading)
		var lead_k := s._a(lead, "leading")
		for i in s.back_line[t]:
			var ant := s._a(i, "anticipation")
			var delay := lerpf(0.5, 0.1, ant * 0.6 + lead_k * 0.4)
			if i == lead:
				delay = 0.05
			s.line_follow_at[i] = s.tick + int(delay * MatchSim.HZ)
			s.latency_sum[t] += delay
			s.latency_n[t] += 1
	s.line_u[t] = target
	return target


## 수비수 i가 지금 따라야 할 라인 u (지연 + 평탄도 오차)
static func follower_line(s: MatchSim, i: int) -> float:
	var t := s.team[i]
	if s.tick >= s.line_follow_at[i]:
		s.line_seen[i] = s.line_u[t]
	return s.line_seen[i] + s.line_err[i]


## 라인이 깨졌나: 백라인 중 한 명이 다른 이들보다 1.5m 이상 처짐 → 상대를 온사이드로 살림
static func check_line_broken(s: MatchSim, t: int) -> void:
	var bl: Array = s.back_line[t]
	if bl.size() < 3:
		return
	var us: Array[float] = []
	for i in bl:
		us.append(s.to_u(t, s.pos[i]))
	us.sort()
	var spread := us[1] - us[0]
	var broken := spread > 1.5
	if broken and not s.line_broken[t]:
		var deep: int = bl[0]
		for i in bl:
			if s.to_u(t, s.pos[i]) < s.to_u(t, s.pos[deep]):
				deep = i
		s.emit("line_broken", t, deep, {"gap": snappedf(spread, 0.1)})
	s.line_broken[t] = broken


# ---------------------------------------------------------------- C. 1-2-3 배정


static func _assign_123(s: MatchSim, t: int, carrier: int) -> void:
	var o := 1 - t
	var d1 := -1
	var d2 := -1
	if carrier >= 0:
		var cp := s.pos[carrier]
		var b1 := 1e9
		var b2 := 1e9
		for i in range(t * 11 + 1, t * 11 + 11):
			var tt := s.pos[i].distance_to(cp) / s.spd_max[i]
			if tt < b1:
				b2 = b1
				d2 = d1
				b1 = tt
				d1 = i
			elif tt < b2:
				b2 = tt
				d2 = i
		# 지연 vs 압박: 공 쪽 수적 열세거나, 역습(전환) 중 지원이 아직 안 왔으면 지연 (§8.3-E, S06)
		var ours := 0
		var theirs := 0
		var og := s.goal_of(o)
		for k in s.N:
			if s.team[k] == t and k % 11 == 0:
				continue
			var dk := s.pos[k].distance_to(cp)
			if dk < 20.0:
				if s.team[k] == o:
					theirs += 1
				elif s.pos[k].distance_to(og) < cp.distance_to(og) + 2.0:
					ours += 1
		var mode := D1.PRESS
		var supp := d2 >= 0 and s.pos[d2].distance_to(cp) < 9.0
		if ours < theirs and not supp:
			mode = D1.JOCKEY
		if s.phase[t] == MatchSim.Phase.TRANS_LOSS and s.axes[t][1] < 0.6 and not supp:
			mode = D1.JOCKEY
		if d1 != s.d1[t]:
			s.emit("defender_1", t, d1, {"mode": D1.keys()[mode]})
			s.oblige(d1, "defender_1")
		s.d1_mode[t] = mode
	s.d1[t] = d1
	s.d2[t] = d2


## 1번 목표: 압박(커버 섀도 곡선) 또는 지연(골문과 공 사이 3m)
static func d1_target(s: MatchSim, i: int) -> Vector2:
	var t := s.team[i]
	var c := s.owner
	var cp := s.pos[c]
	var og := s.goal_of(1 - t)
	var to_goal := (og - cp).normalized()
	if s.d1_mode[t] == D1.JOCKEY:
		# 지연은 골에 가까울수록 붙는다 (중앙 3m → 박스 앞 1.5m). 3m로 계속 물러나면 돌파 판정(2.5m)이 안 걸려 박스까지 그냥 들어왔다
		var gap := lerpf(1.5, 3.0, clampf((cp.distance_to(og) - 18.0) / 20.0, 0.0, 1.0))
		return cp + to_goal * gap + s.vel[c] * 0.6
	# 커버 섀도: 위험 수신자(공 소유자 다음 패스 가치 최대 상대)와 공 사이를 등 뒤로 지우는 쪽으로 휘어 접근
	var danger := danger_receiver(s, t, c)
	var look := 0.6 + minf(cp.distance_to(s.pos[i]) / s.spd_max[i], 1.0)
	var p := cp + s.vel[c] * look + to_goal * 1.0
	if danger >= 0:
		var side := (s.pos[danger] - cp).normalized()
		p += side * 1.2 * s._a(i, "press_technique")
	return p


## 공 소유자 c 다음 패스 가치가 가장 큰 상대 (팀 t가 수비 중)
static func danger_receiver(s: MatchSim, t: int, c: int) -> int:
	var o := 1 - t
	var best := -1
	var bv := -1.0
	for k in range(o * 11 + 1, o * 11 + 11):
		if k == c:
			continue
		var v := s.xg_fast(o, s.pos[k]) + 0.01 * s.to_u(o, s.pos[k]) / 105.0
		v *= 1.0 - minf(s.pos[k].distance_to(s.pos[c]) / 45.0, 0.8)
		if v > bv:
			bv = v
			best = k
	return best


## 2번 목표: 1번 뒤 대각 6m (골문 쪽, 중앙으로 살짝)
static func d2_target(s: MatchSim, i: int) -> Vector2:
	var t := s.team[i]
	var d1 := s.d1[t]
	var base := s.pos[d1] if d1 >= 0 else s.anchor[i]
	var og := s.goal_of(1 - t)
	var back := (og - base).normalized()
	var center := Vector2(0, -signf(base.y)) * 0.4
	return base + (back + center).normalized() * 6.0


## 한 칸 슬라이드 체인: 백라인 수비수가 튀어나가면 옆이 그 자리 쪽으로 (최대 2칸)
static func slide_offset(s: MatchSim, i: int) -> float:
	var t := s.team[i]
	var bl: Array = s.back_line[t]
	var k := bl.find(i)
	if k < 0:
		return 0.0
	var out := 0.0
	for j in bl.size():
		var m: int = bl[j]
		if m == i:
			continue
		var stepped := m == s.d1[t] or s.to_u(t, s.pos[m]) > s.line_u[t] + 8.0
		if not stepped:
			continue
		var dist := absi(j - k)
		if dist <= 2:
			var w := 0.45 if dist == 1 else 0.15
			out += (s.base_v[m] - s.base_v[i]) * w
	return out


# ---------------------------------------------------------------- B. 책임표·인계 / D. 추적 vs 자리


static func _responsibility(s: MatchSim, t: int) -> void:
	var o := 1 - t
	var man: float = s.axes[t][2]
	var zone_r := 9.0 + 9.0 * man
	var d1 := s.d1[t]
	# 후보 쌍 (수비수 앵커 ~ 상대 위치), 이전 담당이면 가산(흔들림 방지), 대인이면 크게
	var pairs: Array = []
	for i in range(t * 11 + 1, t * 11 + 11):
		if i == d1:
			continue
		for k in range(o * 11 + 1, o * 11 + 11):
			if k == s.owner:
				continue
			var ku := s.to_u(t, s.pos[k])
			if ku > s.track_limit[i]:
				continue  # 추적 한계선 너머 (내 진영 기준 u)
			var dd := s.anchor[i].distance_to(s.pos[k])
			if s.mark_of[i] == k:
				dd -= 3.0 + 10.0 * man
			if dd < zone_r:
				pairs.append([dd, i, k])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	var new_mark := {}
	var taken := {}
	for p in pairs:
		if new_mark.has(p[1]) or taken.has(p[2]):
			continue
		new_mark[p[1]] = p[2]
		taken[p[2]] = true
	for i in range(t * 11 + 1, t * 11 + 11):
		var old: int = s.mark_of[i]
		var nk: int = new_mark.get(i, -1)
		if old == nk:
			continue
		# 내 담당이 다른 수비수에게 넘어감 = 인계 (넘김 → 받음)
		if old >= 0 and not taken.has(old):
			# 아무도 안 받음 → 추적 vs 자리 (D)
			if _track_value(s, i, old) > _stay_value(s, i):
				new_mark[i] = old
				taken[old] = true
				s.mark_of[i] = old
				s.why_mark[i] = "track_runner"
				continue
			s.emit("hand_over", t, i, {"runner": old, "to": -1})
		s.mark_of[i] = nk
		s.why_mark[i] = "take_over" if nk >= 0 else "stay_zone"
		if nk >= 0:
			# 받는 쪽 인지 지연 = anticipation·teamwork, 리더 leading이 줄임. 못 봤으면 다음 스캔까지
			var lead := s.line_leader[t]
			var kk := s._a(i, "anticipation") * 0.5 + s._a(i, "teamwork") * 0.5
			var delay := lerpf(0.9, 0.15, kk) * (1.0 - 0.3 * s._a(lead, "leading"))
			if not MatchPerception.sees(s, i, nk):
				delay = maxf(delay, (s.scan_at[i] - s.tick) / float(MatchSim.HZ) + 0.2)
			s.mark_from[i] = s.tick + int(delay * MatchSim.HZ)
			s.latency_sum[t] += delay
			s.latency_n[t] += 1
			s.oblige(i, "take_over")
			if delay > 1.0:
				s.st.handover_gap[t] += 1
				s.emit("handover_gap", t, i, {"runner": nk, "delay": snappedf(delay, 0.01)})


## 추적 가치 = 주자 도착 지점 위험도 × 자유일 확률
static func _track_value(s: MatchSim, i: int, k: int) -> float:
	var o := s.team[k]
	var dest := s.pos[k] + s.vel[k] * 1.5
	var free := 1.0 - minf(s._pressure(s.team[i], dest, 4.0), 1.0)
	var strict: float = s.axes[s.team[i]][2]
	return s.xg_fast(o, dest) * free * (1.0 + strict) + s.rng.randf() * 0.02 * (1.0 - s.a_decide[i])


## 자리 가치 = 내가 떠나면 비는 구역 위험도 × (커버할 동료 없으면 1, 있으면 0.4)
static func _stay_value(s: MatchSim, i: int) -> float:
	var t := s.team[i]
	var a := s.anchor[i]
	var danger := s.xg_fast(1 - t, a)
	var cover := false
	for m in range(t * 11 + 1, t * 11 + 11):
		if m != i and s.pos[m].distance_to(a) < 8.0:
			cover = true
			break
	var bonus := 1.5 if i in s.back_line[t] else 1.0  # 최후방 보너스
	return danger * (0.4 if cover else 1.0) * bonus


## 담당 상대가 있으면 그 상대 골문 쪽 위치 (인지 위치 기준). 아직 못 받았으면 앵커
static func mark_target(s: MatchSim, i: int, a: Vector2) -> Vector2:
	var k: int = s.mark_of[i]
	if k < 0 or s.tick < s.mark_from[i]:
		return a
	var t := s.team[i]
	var kp := MatchPerception.perceived(s, i, k)
	var og := s.goal_of(1 - t)
	var gs := kp + (og - kp).normalized() * lerpf(2.5, 1.2, s._a(i, "marking"))
	var man: float = s.axes[t][2]
	return a.lerp(gs, 0.35 + 0.6 * man)
