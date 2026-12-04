# gdlint:disable = max-file-lines
class_name MatchSim
extends RefCounted
## 결정적 경기 시뮬 코어 — 렌더와 분리 (TACTICS.md §4). 고정 dt + 시드 난수 → 같은 입력 = 같은 결과.
## 3층: 팀 두뇌 3Hz(팀별 엇갈림) / 선수 두뇌 10Hz(공에서 멀면 4Hz, 선수마다 엇갈림) / 몸·공 60Hz.
## 좌표: x = 길이(-52.5..52.5), y = 너비(-34..34). 3D 렌더는 (x, 높이, y).
## 팀 기준: u = 자기 골라인에서 앞으로(0..105), v = 왼쪽(+). world = (d*(u-52.5), d*v), d = 공격 방향 ±1.
## 선수 0~10 = 팀 0, 11~21 = 팀 1, 각 팀 0번 슬롯 = GK.
## LimboAI 연결 자리: _player_brain / _on_ball (BT로 교체), _team_brain 국면 판정 (HSM으로 교체).
## 트리거·반응 움직임(v0.5) 자리: emit() → _react() (지금은 비어 있음).

signal event(ev: Dictionary)

enum Phase { BUILD, PROGRESS, FINAL, BLOCK, PRESS, TRANS_WIN, TRANS_LOSS, SET }
enum Restart { NONE, KICKOFF, THROW, GOAL_KICK, CORNER, FREE_KICK, PENALTY }
enum Shot { NONE, GOAL, SAVE, MISS, BLOCK }

const HZ := 60
const DT := 1.0 / HZ
const BRAIN_EVERY := 6  # 10Hz
const BRAIN_FAR_EVERY := 15  # 4Hz (LOD, §4.3)
const TEAM_EVERY := 20  # 3Hz
const HL := 52.5
const HW := 34.0
const GOAL_HW := 3.66
const GOAL_H := 2.44
const POST_R := 0.12
const BALL_R := 0.11
const GRAV := 9.81
const ROLL := 2.0  # 구르는 공 감속 m/s²
const AIR_K := 0.012  # 공기 저항 (v² 비례)
const N := 22
const BOX_D := 16.5
const BOX_HW := 20.16
## 밸런스 노브 (§4.4 xG 보정) — 배치 러너로 맞춘다
const XG_SCALE := 1.0
const SHOT_MIN_XG := 0.03  # xG 모델 보정(약 절반)에 맞춰 같은 거리 기준 유지
const SHOOT_W := 0.7  # 슈팅 효용 배수 (낮을수록 더 좋은 기회를 기다림)

const DIRS8: Array[Vector2] = [
	Vector2(0.7071, 0.7071),
	Vector2(0, 1),
	Vector2(-0.7071, 0.7071),
	Vector2(-1, 0),
	Vector2(-0.7071, -0.7071),
	Vector2(0, -1),
	Vector2(0.7071, -0.7071),
	Vector2(1, 0),
]

## 공이 죽어 있는 시간(초) — 현실 경기는 90분 중 실제 플레이가 약 55~65분.
## shortcut: 교체·부상·항의 시간은 없음, 판정 단계에서 더한다
const DEAD_S := {
	Restart.THROW: [5.0, 12.0],
	Restart.GOAL_KICK: [14.0, 26.0],
	Restart.CORNER: [18.0, 32.0],
	Restart.FREE_KICK: [10.0, 30.0],
	Restart.PENALTY: [45.0, 75.0],
	Restart.KICKOFF: [40.0, 70.0],
}

## +x 골 기준 칸별 xG (클래스 로드 때 한 번 — 스레드 시작 전)
static var _xg_grid := _make_xg_grid()

var rng := RandomNumberGenerator.new()
var tick := 0
var half := 1
var half_ticks := 0  # 이번 하프 경과 틱
var half_len := 0  # 이번 하프 길이(틱, 추가시간 포함)
var finished := false
var end_tick := -1  # 시나리오 길이 제한 (−1 = 경기 끝까지)
var record_events := false
var keep_prev := false  # 렌더 보간용 이전 위치 (관전 씬만 켬)
var debug := false  # 패스 후보 기록 (디버그 오버레이)
var dbg_cands: Array = []  # [목표 위치, 효용, 종류] 마지막 공 소유 판단
var b_prev := Vector3(0, BALL_R, 0)
var events: Array = []

# 팀
var dirs := PackedInt32Array([1, -1])
var axes: Array = [[0.5, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]]  # 소유·압박·대인·관계 (0~1)
var phase := PackedInt32Array([Phase.SET, Phase.SET])
var offside_u := PackedFloat32Array([105.0, 105.0])  # 팀 t가 공격할 때 오프사이드 라인 u
var names := ["A", "B"]

# 선수 (구조체 배열 — 성능)
var team := PackedInt32Array()
var pos := PackedVector2Array()
var prev_pos := PackedVector2Array()  # 렌더 보간용
var vel := PackedVector2Array()
var tgt := PackedVector2Array()
var anchor := PackedVector2Array()
var urg := PackedFloat32Array()
var spd_max := PackedFloat32Array()
var acc_max := PackedFloat32Array()
var base_du := PackedFloat32Array()
var base_v := PackedFloat32Array()
var role: Array = []  # 선수별 역할 파라미터 배열 (MatchTactics.ROLES 값)
var role_id: Array = []
var attrs: Array = []  # PackedByteArray 54개
var touch_cd := PackedInt32Array()
var tackle_cd := PackedInt32Array()
var decide_at := PackedInt32Array()
var search_n := PackedInt32Array()
var search_off := PackedVector2Array()
var energy := PackedFloat32Array()  # 체력 0~1 (뛰는 만큼 줄고 걸을 때 조금 회복)
var drain_k := PackedFloat32Array()
var hi_load := PackedFloat32Array()  # 누적 고강도 부하 Σ(속도-3)²·dt (체력 보정·지표용)
## 공격 진행 추적 (참을성): 이번 소유에서 가장 멀리 간 공 위치와 그때 틱
var seq_best := PackedFloat32Array([0.0, 0.0])
var seq_prog := PackedInt32Array([0, 0])
var seq_from := PackedInt32Array([-1, -1])
var otl_live := false  # 날아가는 공이 라인 뒤 넘기기인가
var run_until := PackedInt32Array()  # 주고 달리기 끝나는 틱
var lay_to := PackedInt32Array()  # 서드맨: 받자마자 내줄 동료 (-1 없음)
var lay_until := PackedInt32Array()
var run_tgt := PackedVector2Array()

# 능력치 파생값 (0~1)
var a_touch := PackedFloat32Array()
var a_pass := PackedFloat32Array()
var a_long := PackedFloat32Array()
var a_drib := PackedFloat32Array()
var a_finish := PackedFloat32Array()
var a_tackle := PackedFloat32Array()
var a_inter := PackedFloat32Array()
var a_vision := PackedFloat32Array()
var a_decide := PackedFloat32Array()
var a_work := PackedFloat32Array()
var a_gk := PackedFloat32Array()
var a_aggr := PackedFloat32Array()
var a_head := PackedFloat32Array()
var a_scan := PackedFloat32Array()  # 스캔 빈도 (예측·집중)
var a_mark := PackedFloat32Array()
var a_offb := PackedFloat32Array()

# 공
var b_pos := Vector3(0, BALL_R, 0)
var b_vel := Vector3.ZERO
var owner := -1
var last_touch := -1
var kicker := -1
var kick_tick := -1
var intended := -1
var pass_target := Vector2.ZERO
var pass_from_u := 0.0
var is_cross := false
var shot := Shot.NONE
var shot_team := -1
var last_act := ""
var offside_mask := 0
var poss_team := 0
var poss_tick := 0  # 소유 팀이 바뀐 틱
var owner_since := 0
var last_ball_move := 0
var chaser := PackedInt32Array([-1, -1])
var pressers: Array = [[], []]

# 재개
var restart := Restart.KICKOFF
var restart_team := 0
var restart_pos := Vector2.ZERO
var restart_at := 0
var restart_taker := -1

# 수비 자동 반응 (§8.3, MatchDefense)
var pressured := [false, false]
var line_state := PackedInt32Array([0, 0])
var line_why := ["", ""]
var line_u := PackedFloat32Array([30.0, 30.0])
var line_leader := PackedInt32Array([-1, -1])
var back_line: Array = [[], []]
var line_broken := [false, false]
var line_follow_at := PackedInt32Array()
var line_seen := PackedFloat32Array()
var line_err := PackedFloat32Array()
var trap_on := [false, false]  # 오프사이드 트랩 (팀 설정)
var d1 := PackedInt32Array([-1, -1])
var d2 := PackedInt32Array([-1, -1])
var d1_mode := PackedInt32Array([0, 0])
var mark_of := PackedInt32Array()
var mark_from := PackedInt32Array()
var why_mark: Array = []
var track_limit := PackedFloat32Array()  # 대인 추적 한계선 (자기 진영 u)
var last_pass_du := 0.0
var press_t0 := PackedInt32Array([-99999, -99999])
var cp_lost := PackedInt32Array([-99999, -99999])
var latency_sum := PackedFloat32Array([0.0, 0.0])
var latency_n := PackedInt32Array([0, 0])
# 인지 (§8.2, MatchPerception)
var facing := PackedVector2Array()
var scan_at := PackedInt32Array()
var perc_pos := PackedVector2Array()
var perc_vel := PackedVector2Array()
var perc_tick := PackedInt32Array()
# 상대 읽기 (§8.5, MatchOppModel)
var opp_model: Array = [{}, {}]
# 이유 코드 (§8.9) · 말이 안 되는 움직임 감지 (§9.4)
var why: Array = []
var why_tick := PackedInt32Array()
var obligations: Array = []
var in_final := [false, false]
var in_box := [false, false]
var shape_bad := PackedFloat32Array([0.0, 0.0])
var ns_rest := PackedFloat32Array([0.0, 0.0])
var ns_off := PackedFloat32Array()
var ns_idle := PackedFloat32Array()
var ns_pair := PackedFloat32Array()  # i*N+k 같은 팀 근접 지속 시간
var jit_cell := PackedInt32Array()
var jit_prev := PackedInt32Array()
var jit_flips := PackedInt32Array()
var jit_t0 := PackedInt32Array()
var match_s := 5400.0  # 경기 시뮬 길이(초). 압축 규칙(§9.6 약 1,200초)이면 set_match_len

# 영향 맵 (§4.2) 2m 그리드, 팀별 도달 밀도
var map: MatchInfluence

# 지표
var st := {}
## 프로파일 (헤드리스 측정용, tools/match_prof.gd): 켜면 구간별 µs 누적
var prof_on := false
var live_ticks := 0  # 공이 살아 있는 틱 (실제 플레이 시간)
var prof := {}
var cal_pc := -1.0  # 계측: 마지막 패스의 예측 성공률
var cal_loft := false
var cal_drib := -1.0  # 계측: 마지막 드리블의 예측 유지 확률
var cal_dt := 0
## 실험·시청 옵션: false면 재개 대기를 짧게(예전 방식). 테스트용
var dead_time := true


func _init(tac_a: Dictionary, tac_b: Dictionary, squad_a: Array, squad_b: Array, seed: int) -> void:
	rng.seed = seed
	map = MatchInfluence.new()
	team.resize(N)
	for arr in [pos, prev_pos, vel, tgt, anchor]:
		arr.resize(N)
	for arr in [
		urg,
		spd_max,
		acc_max,
		base_du,
		base_v,
		a_touch,
		a_pass,
		a_long,
		a_drib,
		a_finish,
		a_tackle,
		a_inter,
		a_vision,
		a_decide,
		a_work,
		a_gk,
		a_aggr,
		a_head,
		a_scan,
		a_mark,
		a_offb
	]:
		arr.resize(N)
	search_off.resize(N)
	run_until.resize(N)
	lay_to.resize(N)
	lay_to.fill(-1)
	lay_until.resize(N)
	energy.resize(N)
	energy.fill(1.0)
	drain_k.resize(N)
	hi_load.resize(N)
	run_tgt.resize(N)
	for arr in [touch_cd, tackle_cd, decide_at, search_n]:
		arr.resize(N)
	for arr in [
		line_follow_at, mark_from, why_tick, scan_at, jit_cell, jit_prev, jit_flips, jit_t0
	]:
		arr.resize(N)
	for arr in [line_seen, line_err, track_limit, ns_off, ns_idle]:
		arr.resize(N)
	mark_of.resize(N)
	mark_of.fill(-1)
	facing.resize(N)
	perc_pos.resize(N * N)
	perc_vel.resize(N * N)
	perc_tick.resize(N * N)
	perc_tick.fill(-99999)
	ns_pair.resize(N * N)
	why.resize(N)
	why.fill("")
	why_mark.resize(N)
	why_mark.fill("")
	role.resize(N)
	role_id.resize(N)
	attrs.resize(N)
	var tacs := [tac_a, tac_b]
	var squads := [squad_a, squad_b]
	for t in 2:
		names[t] = tacs[t].get("name", names[t])
		axes[t] = tacs[t].axes
		for s in 11:
			var i := t * 11 + s
			team[i] = t
			base_du[i] = tacs[t].slots[s][0]
			base_v[i] = tacs[t].slots[s][1]
			role[i] = tacs[t].roles[s]
			role_id[i] = tacs[t].role_ids[s]
			attrs[i] = squads[t][s]
			_derive(i)
	for k in [
		"goals",
		"shots",
		"on_target",
		"xg",
		"poss_ticks",
		"passes",
		"passes_ok",
		"fwd_passes",
		"press_wins",
		"tackles",
		"fouls",
		"corners",
		"throws",
		"goal_kicks",
		"offsides",
		"shape_break_s"
	]:
		st[k] = [0, 0] if k != "xg" and k != "shape_break_s" else [0.0, 0.0]
	st["anomalies"] = {}
	for k in [
		"final_third_entries",
		"box_entries",
		"ppda_pass",
		"def_actions",
		"ctrl_fail",
		"otl_att",
		"otl_ok",
		"press_starts",
		"press_wins5",
		"cp_losses",
		"cp_regain5",
		"behind_line",
		"shape_breaks",
		"handover_gap",
		"free_man_samples",
		"buildup_samples",
		"interceptions",
		"long_passes",
		"crosses",
		"takeons",
		"takeons_ok",
		"third_man",
		"third_man_ok",
		"obligations"
	]:
		st[k] = [0, 0]
	st["nonsense"] = [{}, {}]
	for t in 2:
		_setup_defense(t, tacs[t])
		opp_model[t] = MatchOppModel.new_model()
	_new_half(1)


func _a(i: int, id: String) -> float:
	return attrs[i][MatchSquad.idx(id)] / 100.0


func _derive(i: int) -> void:
	spd_max[i] = 7.0 + 2.6 * _a(i, "top_speed")  # PLAYERS §3.7: 7.0~9.6 m/s
	acc_max[i] = 3.5 + 2.0 * _a(i, "acceleration") + 1.0 * _a(i, "agility")  # 3.5~6.5
	a_touch[i] = _a(i, "first_touch") * 0.7 + _a(i, "technique") * 0.3
	a_pass[i] = _a(i, "short_pass") * 0.8 + _a(i, "composure") * 0.2
	a_long[i] = _a(i, "long_pass")
	a_drib[i] = _a(i, "dribbling") * 0.6 + _a(i, "agility") * 0.2 + _a(i, "balance") * 0.2
	a_finish[i] = _a(i, "finishing")
	a_tackle[i] = _a(i, "standing_tackle") * 0.7 + _a(i, "strength") * 0.3
	a_inter[i] = _a(i, "interception") * 0.6 + _a(i, "anticipation") * 0.4
	a_vision[i] = _a(i, "vision")
	a_decide[i] = _a(i, "decisions")
	a_work[i] = _a(i, "work_rate")
	a_gk[i] = (_a(i, "reflexes") + _a(i, "handling") + _a(i, "gk_positioning")) / 3.0
	a_aggr[i] = _a(i, "aggression")
	a_head[i] = _a(i, "heading") * 0.5 + _a(i, "jumping") * 0.5
	a_scan[i] = _a(i, "anticipation") * 0.6 + _a(i, "concentration") * 0.4
	a_mark[i] = _a(i, "marking")
	a_offb[i] = _a(i, "off_ball")
	# 평균 팀 고강도 부하 약 1만 → 90분에 체력 약 0.4~0.6 소모. shortcut: 실측 활동량 표로 다시 맞춘다
	drain_k[i] = 0.000045 * lerpf(1.3, 0.7, _a(i, "stamina"))


## 백라인·라인 리더·추적 한계선·트랩 (§8.3-A·B)
func _setup_defense(t: int, tac: Dictionary) -> void:
	var bl: Array = []
	for s in range(1, 11):
		if base_du[t * 11 + s] <= 1.0:
			bl.append(t * 11 + s)
	bl.sort_custom(func(a, b): return base_v[a] < base_v[b])
	back_line[t] = bl
	var lead := -1
	for i in bl:
		if absf(base_v[i]) < 16.0 and (lead < 0 or _a(i, "leading") > _a(lead, "leading")):
			lead = i  # shortcut: 자동(CB 중 leading 최고). 직접 지정은 tac.line_leader 슬롯으로
	if tac.has("line_leader"):
		lead = t * 11 + int(tac.line_leader)
	line_leader[t] = lead if lead >= 0 else bl[0]
	trap_on[t] = tac.get("offside_trap", axes[t][1] >= 0.7)  # shortcut: 기본값 = 압박 높이 70 이상이면 켬
	for s in range(1, 11):
		var i := t * 11 + s
		var du := base_du[i]
		var lim := 105.0
		if du <= 1.0:
			lim = 55.0 if absf(base_v[i]) < 16.0 else 75.0  # CB 하프라인, 풀백 측면 끝까지
		elif du < 12.0:
			lim = 70.0  # 앵커·6번: 중앙 1/3
		track_limit[i] = lim + float(tac.get("track_limit_delta", 0.0))


## 경기 시뮬 길이(초) — 압축 규칙. 하프 길이·추가시간을 비례로
func set_match_len(sec: float) -> void:
	match_s = sec
	half_len = int((sec / 2.0) * HZ + (half_len - 45 * 60 * HZ) * sec / 5400.0)


func nonsense(id: String, t: int) -> void:
	st.nonsense[t][id] = st.nonsense[t].get(id, 0) + 1
	emit(id, t, -1)


## 반응 의무 등록 (1초 안 목표가 안 바뀌면 nonsense_no_reaction)
func oblige(i: int, kind: String) -> void:
	if i >= 0:
		obligations.append([i, tick, tgt[i], why[i], kind])


func _why(i: int, code: String) -> void:
	why[i] = code
	why_tick[i] = tick


# ---------------------------------------------------------------- 진행


## 실험실용 시작 상황. full = 90분, corner = 팀0 코너 25초, goal_kick = 팀0 골킥 40초.
func start_situation(kind: String) -> void:
	if kind == "full":
		return
	_team_brain(0)
	_team_brain(1)
	match kind:
		"corner":
			_begin_restart(Restart.CORNER, 0, Vector2(dirs[0] * HL, -HW), 1.0)
			end_tick = tick + 25 * HZ
		"goal_kick":
			_begin_restart(Restart.GOAL_KICK, 0, to_world(0, 5.5, 5.0), 1.0)
			end_tick = tick + 40 * HZ
		_:
			assert(false, "모르는 상황: " + kind)
	for i in N:
		pos[i] = tgt[i]
	prev_pos = pos.duplicate()


func run_to_end() -> void:
	while not finished:
		step()


func _pf(key: String, t0: int) -> void:
	prof[key] = prof.get(key, 0) + Time.get_ticks_usec() - t0


func step() -> void:
	if finished:
		return
	var p0 := Time.get_ticks_usec() if prof_on else 0
	tick += 1
	half_ticks += 1
	if keep_prev:
		prev_pos = pos.duplicate()
		b_prev = b_pos
	var tm := tick % TEAM_EVERY
	if tm == 0:
		map.update(pos, vel, team)
		if prof_on:
			_pf("map", p0)
			p0 = Time.get_ticks_usec()
		_team_brain(0)
		if prof_on:
			_pf("team", p0)
			p0 = Time.get_ticks_usec()
		MatchMetrics.sample(self)
		if prof_on:
			_pf("metrics", p0)
			p0 = Time.get_ticks_usec()
		if tick % HZ == 0:
			MatchOppModel.update(self, 0)
			MatchOppModel.update(self, 1)
			if prof_on:
				_pf("opp", p0)
				p0 = Time.get_ticks_usec()
	elif tm == TEAM_EVERY / 2:
		_team_brain(1)
		if prof_on:
			_pf("team", p0)
			p0 = Time.get_ticks_usec()
	if tick % 3 == 0:
		_assign_chasers()
	if restart != Restart.NONE:
		_restart_logic()
	var bx := Vector2(b_pos.x, b_pos.z)
	for i in N:
		var k := tick + i * 7
		var near_t := k % BRAIN_EVERY == 0
		if not near_t and k % BRAIN_FAR_EVERY != 0:
			continue
		var far := (
			restart == Restart.NONE and owner != i and pos[i].distance_squared_to(bx) > 1225.0
		)
		if near_t if not far else k % BRAIN_FAR_EVERY == 0:
			_player_brain(i)
	if prof_on:
		_pf("brains", p0)
		p0 = Time.get_ticks_usec()
	_body()
	if prof_on:
		_pf("body", p0)
		p0 = Time.get_ticks_usec()
	_ball()
	if prof_on:
		_pf("ball", p0)
	if restart == Restart.NONE:
		live_ticks += 1
		st.poss_ticks[poss_team] += 1  # 점유: 마지막으로 통제한 팀 (패스 비행 중 포함, 죽은 공 제외)
	if half_ticks >= half_len and restart == Restart.NONE and shot == Shot.NONE:
		if half == 1:
			_new_half(2)
		else:
			finished = true
	if end_tick > 0 and tick >= end_tick:
		finished = true


func minute() -> float:
	return (45.0 if half == 2 else 0.0) + half_ticks / float(HZ) / 60.0 * (5400.0 / match_s)


func _new_half(h: int) -> void:
	half = h
	half_ticks = 0
	var stoppage := rng.randi_range(60, 180 if h == 1 else 300) * match_s / 5400.0
	half_len = int((match_s / 2.0 + stoppage) * HZ)
	dirs = PackedInt32Array([1, -1]) if h == 1 else PackedInt32Array([-1, 1])
	_set_kickoff(0 if h == 1 else 1)


func _set_kickoff(t: int) -> void:
	for i in N:
		var d := dirs[team[i]]
		var u := clampf(base_du[i] + 22.0, 8.0, 48.0) if base_du[i] > -20 else 2.0
		pos[i] = Vector2(d * (u - HL), d * base_v[i])
		vel[i] = Vector2.ZERO
		tgt[i] = pos[i]
	prev_pos = pos.duplicate()
	_begin_restart(Restart.KICKOFF, t, Vector2.ZERO, 1.5)


# ---------------------------------------------------------------- 좌표 도우미


func to_u(t: int, p: Vector2) -> float:
	return p.x * dirs[t] + HL


func to_v(t: int, p: Vector2) -> float:
	return p.y * dirs[t]


func to_world(t: int, u: float, v: float) -> Vector2:
	return Vector2(dirs[t] * (u - HL), dirs[t] * v)


func ball2() -> Vector2:
	return Vector2(b_pos.x, b_pos.z)


func goal_of(t: int) -> Vector2:  # 팀 t가 공격하는 골
	return Vector2(dirs[t] * HL, 0)


## 위치 p에서 팀 t가 슈팅할 때 기대 득점 (거리·각도 로지스틱)
func xg_at(t: int, p: Vector2) -> float:
	return _xg_plus(Vector2(p.x * dirs[t], p.y * dirs[t]))


static func _make_xg_grid() -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(MatchInfluence.GX * MatchInfluence.GY)
	for c in g.size():
		var p := Vector2(
			(c % MatchInfluence.GX + 0.5) * MatchInfluence.CELL - HL,
			(c / MatchInfluence.GX + 0.5) * MatchInfluence.CELL - HW
		)
		g[c] = _xg_plus(p)
	return g


static func _xg_plus(p: Vector2) -> float:
	var dist := p.distance_to(Vector2(HL, 0))
	var a1 := (Vector2(HL, GOAL_HW) - p).angle()
	var a2 := (Vector2(HL, -GOAL_HW) - p).angle()
	var ang := absf(wrapf(a1 - a2, -PI, PI))
	# 현실 기준점에 맞춘 계수 (정면 6m 0.41 / 11m 0.17 / 16m 0.08 / 20m 0.05 / 25m 0.03, 오픈 플레이 발 슈팅)
	return 1.0 / (1.0 + exp(-(-1.408 + 1.523 * ang - 0.107 * dist)))


## 칸 단위 xG (판단용 근사). 실제 슈팅 판정은 xg_at
func xg_fast(t: int, p: Vector2) -> float:
	var d := dirs[t]
	var cx := clampi(int((p.x * d + HL) * 0.5), 0, MatchInfluence.GX - 1)
	var cy := clampi(int((p.y * d + HW) * 0.5), 0, MatchInfluence.GY - 1)
	return _xg_grid[cy * MatchInfluence.GX + cx]


func emit(type: String, t: int, i: int, extra := {}) -> void:
	if record_events:
		var ev := {"tick": tick, "min": snappedf(minute(), 0.01), "type": type, "team": t, "p": i}
		if t >= 0:
			ev["bu"] = snappedf(to_u(t, ball2()), 0.1)
		ev.merge(extra)
		events.append(ev)
		event.emit(ev)
	_react(type, t, i)


func _react(_type: String, _t: int, _i: int) -> void:
	pass  # 트리거 엔진(4단계·TACTICS v0.5) 연결 자리


func _anomaly(kind: String) -> void:
	st.anomalies[kind] = st.anomalies.get(kind, 0) + 1


# ---------------------------------------------------------------- 팀 두뇌 (3Hz)


func _team_brain(t: int) -> void:
	var o := 1 - t
	var d := dirs[t]
	var b := ball2()
	var bu := to_u(t, b)
	var bv := to_v(t, b)
	var poss_ax: float = axes[t][0]
	var press_ax: float = axes[t][1]
	var rel_ax: float = axes[t][3]
	var since := tick - poss_tick
	var has := poss_team == t
	if has:
		if seq_from[t] != poss_tick:
			seq_from[t] = poss_tick
			seq_best[t] = bu
			seq_prog[t] = tick
		elif bu > seq_best[t] + 8.0:
			seq_best[t] = bu
			seq_prog[t] = tick
	# 국면 판정 (LimboAI HSM 자리)
	var ph: int
	if restart != Restart.NONE:
		ph = Phase.SET
	elif since < 5 * HZ:
		ph = Phase.TRANS_WIN if has else Phase.TRANS_LOSS
	elif has:
		ph = Phase.BUILD if bu < 35 else (Phase.PROGRESS if bu < 70 else Phase.FINAL)
	else:
		ph = Phase.PRESS if bu > lerpf(95.0, 40.0, press_ax) else Phase.BLOCK
	phase[t] = ph
	# 상대 오프사이드 라인: 상대 필드 선수 중 뒤에서 두 번째 (내 기준 u)
	var us: Array[float] = []
	for k in range(o * 11, o * 11 + 11):
		us.append(to_u(t, pos[k]))
	us.sort()
	offside_u[t] = maxf(maxf(us[9], bu), HL)
	# 형태: 수비 라인 높이·폭
	var attacking := has and ph != Phase.TRANS_LOSS
	var line: float
	var stretch: float
	var width: float
	var shift: float
	if attacking:
		line = clampf(bu - lerpf(34.0, 26.0, poss_ax), 12.0, 58.0)
		stretch = 1.25
		width = 1.0 + 0.12 * (1.0 - rel_ax)
		shift = 0.12 + 0.4 * rel_ax
	else:
		line = clampf(bu - 32.0, lerpf(9.0, 18.0, press_ax), lerpf(30.0, 52.0, press_ax))
		line = maxf(minf(line, bu - 4.0), 4.0)  # 공보다 앞에 남은 수비 라인은 쓸모없다
		if ph != Phase.SET:
			line = MatchDefense.update(self, t, line, bu)
		stretch = lerpf(1.0, 0.82, press_ax)
		width = 0.7
		shift = 0.42
	for s in 11:
		var i := t * 11 + s
		var r: Array = role[i]
		if s == 0:
			var gu: float = clampf(2.0 + bu * (0.05 + 0.08 * r[MatchTactics.RUN]), 2.0, 18.0)
			anchor[i] = to_world(t, gu, clampf(bv * 0.12, -3.0, 3.0))
			continue
		var u := line + base_du[i] * stretch
		var v := base_v[i] * width + bv * shift
		if not attacking and ph != Phase.SET and i in back_line[t]:
			u = MatchDefense.follower_line(self, i)  # 라인 리더 신호를 지연 뒤 따름
			v += MatchDefense.slide_offset(self, i) * width
			v = bv + clampf(v - bv, -30.0, 30.0)
		if attacking:
			var f := 1.0 if ph != Phase.BUILD else 0.6
			u += r[MatchTactics.DU] * f
			v -= signf(base_v[i]) * r[MatchTactics.DV_IN]
			if ph == Phase.TRANS_WIN:
				u += 8.0 * r[MatchTactics.RUN]  # 역습: 침투형이 먼저 뛴다
		u = clampf(u, 3.0, 102.0)
		v = clampf(v, -HW + 1.5, HW - 1.5)
		anchor[i] = to_world(t, u, v)
	# 압박 담당 (공 가진 상대에게 가까운 순)
	var pr: Array = []
	if not has and owner >= 0:
		var n := 1
		if ph == Phase.PRESS:
			n = 1 + roundi(2.0 * press_ax)
		elif ph == Phase.TRANS_LOSS:
			n = 1 + roundi(2.0 * press_ax)  # 역압박
		if bu < 30.0:
			n += 1  # 우리 박스 근처: 한 명 더 붙는다
		pr = _nearest(t, pos[owner], n + 1, true)
		pr.erase(d2[t])  # 2번은 커버
		if d1[t] >= 0:
			pr.erase(d1[t])
			pr.push_front(d1[t])
		pr.resize(mini(pr.size(), n))
		var lim := 10.0 + 15.0 * press_ax
		for k in range(pr.size() - 1, 0, -1):  # 첫 명은 항상, 나머지는 가까울 때만
			if pos[pr[k]].distance_to(pos[owner]) > lim:
				pr.remove_at(k)
	pressers[t] = pr
	if attacking or ph == Phase.SET:
		d1[t] = -1
		d2[t] = -1
		if attacking:
			_clear_marks(t)
		return
	# 형태 붕괴 감지: 수비 중 필드 선수 앞뒤 간격
	var umin := 999.0
	var umax := -999.0
	for s in range(1, 11):
		var u2 := to_u(t, pos[t * 11 + s])
		umin = minf(umin, u2)
		umax = maxf(umax, u2)
	if umax - umin > 55.0:
		st.shape_break_s[t] += float(TEAM_EVERY) / HZ
	MatchDefense.check_line_broken(self, t)
	_check_anomalies(t)


func _clear_marks(t: int) -> void:
	for i in range(t * 11, t * 11 + 11):
		mark_of[i] = -1


func _nearest(t: int, p: Vector2, n: int, skip_gk: bool) -> Array:
	var best: Array = []
	for i in range(t * 11 + (1 if skip_gk else 0), t * 11 + 11):
		var dd := pos[i].distance_squared_to(p)
		var k := best.size()
		while k > 0 and best[k - 1][0] > dd:
			k -= 1
		if k < n:
			best.insert(k, [dd, i])
			if best.size() > n:
				best.pop_back()
	return best.map(func(e): return e[1])


func _nearest1(t: int, p: Vector2) -> int:
	var best := -1
	var bd := 1e18
	var ps := pos
	for i in range(t * 11 + 1, t * 11 + 11):
		var dd := ps[i].distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = i
	return best


func _check_anomalies(t: int) -> void:
	for i in range(t * 11, t * 11 + 11):
		if vel[i].length() > spd_max[i] * 1.05:
			_anomaly("over_speed")
		if absf(pos[i].x) > HL + 4.0 or absf(pos[i].y) > HW + 4.0:
			_anomaly("out_of_pitch")
		var crowd := 0
		for k in range(t * 11, t * 11 + 11):
			if pos[k].distance_squared_to(pos[i]) < 9.0:
				crowd += 1
		if crowd >= 5:
			_anomaly("crowding")
	if t == 0:
		if b_vel.length_squared() > 0.01 or owner >= 0:
			last_ball_move = tick
		elif restart == Restart.NONE and tick - last_ball_move > 15 * HZ:
			_anomaly("ball_stuck")
			last_ball_move = tick
		if owner >= 0 and tick - owner_since > 12 * HZ:
			_anomaly("long_hold")
			owner_since = tick
		if is_nan(b_pos.x) or is_nan(b_pos.z):
			_anomaly("nan")


func _assign_chasers() -> void:
	if owner >= 0 or restart != Restart.NONE:
		chaser[0] = -1
		chaser[1] = -1
		return
	var b := ball2()
	var bv2 := Vector2(b_vel.x, b_vel.z)
	for t in 2:
		var best := -1
		var bt := 1e9
		for i in range(t * 11, t * 11 + 11):
			if i == kicker and tick - kick_tick < 20:
				continue
			var p := b + bv2 * clampf(pos[i].distance_to(b) / spd_max[i], 0.0, 2.0) * 0.6
			var tt := pos[i].distance_to(p) / spd_max[i]
			if i % 11 == 0:
				var gu := to_u(t, p)
				if gu > BOX_D or absf(to_v(t, p)) > BOX_HW:
					tt += 3.0  # GK는 박스 밖으로 잘 안 나감
			if tt < bt:
				bt = tt
				best = i
		chaser[t] = best
	# 패스가 날아가는 중: 받는 쪽보다 먼저 닿을 수 있을 때만 상대가 끊으러 간다 (아니면 자리·마크 유지)
	if intended >= 0 and kicker >= 0:
		var rt := team[intended]
		var o := 1 - rt
		var ci := chaser[o]
		if ci >= 0:
			var p_r := pass_target
			var t_r := pos[intended].distance_to(p_r) / spd_max[intended]
			var t_b := b.distance_to(p_r) / maxf(bv2.length(), 4.0)
			var t_need := maxf(t_r, t_b)
			var t_o := _intercept_time(ci, b, bv2)
			if t_o > t_need - 0.15:
				chaser[o] = -1


## 선수 k가 굴러가는 공 길목에 닿는 가장 빠른 시간 (0.25초 간격 표본, 최대 3초)
func _intercept_time(k: int, b: Vector2, bv: Vector2) -> float:
	var sp := bv.length()
	var dir := bv / maxf(sp, 0.01)
	var tt := 0.0
	while tt <= 3.0:
		var travel := (
			maxf(0.0, sp * tt - 0.5 * ROLL * tt * tt) if sp > ROLL * tt else sp * sp / (2.0 * ROLL)
		)
		var q := b + dir * travel
		if pos[k].distance_to(q) - 0.9 <= spd_max[k] * tt * 0.85:
			return tt
		tt += 0.25
	return 99.0


# ---------------------------------------------------------------- 선수 두뇌 (10Hz / 4Hz)


func _player_brain(i: int) -> void:
	var before := tgt[i]
	if restart == Restart.NONE:
		if prof_on:
			var q0 := Time.get_ticks_usec()
			MatchPerception.update(self, i)
			_pf("perception", q0)
		else:
			MatchPerception.update(self, i)
	if prof_on:
		var q1 := Time.get_ticks_usec()
		_brain_inner(i)
		_pf("b_" + why[i], q1)
	else:
		_brain_inner(i)
	if why_tick[i] != tick and tgt[i].distance_squared_to(before) > 0.25:
		nonsense("nonsense_no_reason", team[i])


func _brain_inner(i: int) -> void:
	var t := team[i]
	if restart != Restart.NONE:
		_why(i, "restart")
		_restart_target(i)
		return
	if owner == i:
		_why(i, "on_ball")
		_on_ball(i)
		return
	var b := ball2()
	if owner < 0:
		if intended == i:
			_why(i, "receive")
			tgt[i] = _ball_predict(clampf(pos[i].distance_to(b) / spd_max[i], 0.0, 1.5))
			urg[i] = 1.0
			return
		if chaser[t] == i:
			_why(i, "chase")
			var dd := pos[i].distance_to(b)
			tgt[i] = _ball_predict(clampf(dd / spd_max[i], 0.0, 1.5))
			urg[i] = 1.0
			return
	var r: Array = role[i]
	var a := anchor[i]
	var s := i % 11
	if s == 0:
		_why(i, "gk")
		tgt[i] = a
		urg[i] = 0.8
		if owner >= 0 and team[owner] != t:
			var op := pos[owner]
			if op.distance_to(goal_of(1 - t)) < 18.0:  # 1대1: 각 좁히기
				tgt[i] = goal_of(1 - t).lerp(op, 0.45)
				urg[i] = 1.0
		return
	if poss_team == t and phase[t] != Phase.TRANS_LOSS and run_until[i] > tick:
		_why(i, "run")  # 주고 달리기: 방금 준 공을 다시 받으러 앞 공간으로
		tgt[i] = run_tgt[i]
	elif poss_team == t and phase[t] != Phase.TRANS_LOSS:
		_why(i, "space")
		tgt[i] = _space_search(i, a, r)
	else:
		if owner >= 0 and team[owner] != t and (i == d1[t] or i in pressers[t]):
			var op := pos[owner]
			var jockey := i == d1[t] and d1_mode[t] == MatchDefense.D1.JOCKEY
			if i == d1[t]:
				tgt[i] = MatchDefense.d1_target(self, i)
			else:
				# pursuit: 상대 예측 위치 + arrive 지연(1/1.6초) 보정, 골문 쪽 1m
				var og := goal_of(1 - t)
				var look := 0.6 + minf(op.distance_to(pos[i]) / spd_max[i], 1.0)
				tgt[i] = op + vel[owner] * look + (og - op).normalized() * 1.0
			_why(i, "jockey" if jockey else "press")
			urg[i] = 0.75 + 0.25 * a_work[i]
			if op.distance_to(pos[i]) < 1.7 and tackle_cd[i] < tick:
				if not jockey or rng.randf() < 0.15:  # 지연은 거의 태클 안 함
					_try_tackle(i)
			return
		if owner >= 0 and team[owner] != t and i == d2[t]:
			_why(i, "cover")
			tgt[i] = MatchDefense.d2_target(self, i)
		else:
			var mt := MatchDefense.mark_target(self, i, a)
			_why(i, "mark" if mt != a else "anchor")
			tgt[i] = mt
	var to := tgt[i] - pos[i]
	urg[i] = clampf(0.5 + to.length() / 20.0, 0.5, 1.0) * (0.8 + 0.2 * a_work[i])
	if poss_team != t and (pos[i].distance_to(b) < 12.0 or to_u(t, b) < 35.0):
		# 수비: 공이 가까이 있거나 자기 1/3이면 서둘러 자리 잡음 (전엔 자리 근처면 걷는 속도라 운반하는 선수에게 그냥 지나쳐졌다)
		urg[i] = maxf(urg[i], 0.85 + 0.15 * a_work[i])
	_separate(i)


func _ball_predict(sec: float) -> Vector2:
	var v := Vector2(b_vel.x, b_vel.z)
	var sp := v.length()
	if sp < 0.01:
		return ball2()
	var tt := minf(sec, sp / ROLL)
	return ball2() + v / sp * (sp * tt - 0.5 * ROLL * tt * tt)


## 공격 시 오프볼 위치: 앵커 주변 후보 칸 중 점수 최대 (§4.2).
## 성능: 선수 두뇌 두 번에 한 번만 탐색, 사이에는 (앵커 + 지난 오프셋). 칸 조회는 인라인.
func _space_search(i: int, a: Vector2, r: Array) -> Vector2:
	search_n[i] += 1
	if search_n[i] % 2 == 0:
		return a + search_off[i]
	var t := team[i]
	var d := dirs[t]
	var free: float = r[MatchTactics.FREE] * (0.7 + 0.6 * axes[t][3]) * (1.5 - 0.5 * patience(t))
	var b := ball2()
	var best := a
	var best_s := -1e9
	var off := offside_u[t] - 0.8
	var run: float = r[MatchTactics.RUN]
	var can_run := run > 0.0 and owner >= 0 and team[owner] == t
	var gx := MatchInfluence.GX
	var cells := gx * MatchInfluence.GY
	var own := t * cells
	var opp := (1 - t) * cells
	var dens := map.dens
	var nd := _nearest1(1 - t, a)  # 가장 가까운 수비수의 시야 밖이면 가산 (블라인드사이드 §8.4-G)
	var nf := facing[nd]
	var np := pos[nd]
	var blind_b := 0.2 * a_offb[i]
	# 침투 타이밍: 공 가진 동료가 곧 판단하고(0.4초 안) 크게 압박받지 않으면 라인 뒤로 출발
	var go_run := (
		can_run
		and 105.0 - offside_u[t] > 18.0
		and decide_at[owner] - tick < int(0.4 * HZ)
		and _pressure(1 - t, pos[owner], 3.0) < 0.5
	)
	# 박스 공략: 측면 파이널 서드에 공이 있으면 앞쪽 선수는 니어·파 포스트·페널티 스폿 후보 (크로스 받을 사람)
	var wide_v := to_v(t, pos[owner]) if can_run else 0.0
	var box_b := 0.0
	if can_run and to_u(t, pos[owner]) > 68.0 and absf(wide_v) > 12.0 and to_u(t, a) > 50.0:
		box_b = 1.5 * (r[MatchTactics.SHOOT] + 0.5 * run)
	for k in 13:
		var c := a
		if k > 0 and k < 9:
			c = a + DIRS8[k - 1] * free
		elif k == 9:
			if not can_run:
				continue
			c = to_world(t, off, to_v(t, a))  # 뒷공간 침투 후보: 라인 바로 위에서 대기
			if go_run:
				c = to_world(t, minf(off + 6.0, 100.0), to_v(t, a))  # 패스 나가는 순간 출발
		elif k > 9:
			if box_b <= 0.0:
				continue
			var zu: float = [99.0, 97.0, 92.0][k - 10]
			var zv: float = [3.0, -5.0, 0.0][k - 10] * signf(wide_v)
			c = to_world(t, minf(zu, off), zv)
		c.x = clampf(c.x, -HL + 1.0, HL - 1.0)
		c.y = clampf(c.y, -HW + 1.0, HW - 1.0)
		var cu := c.x * d + HL
		var cx := int((c.x + HL) * 0.5)
		var cy := int((c.y + HW) * 0.5)
		var ci := cy * gx + cx
		var da := dens[own + ci]
		var dop := dens[opp + ci]
		var xg_c := _xg_grid[ci if d > 0 else cells - 1 - ci]
		var sc := -0.08 * c.distance_to(a)
		sc += 0.5 * (da - dop) / (da + dop + 0.3)
		sc += 2.5 * xg_c
		sc -= 0.7 * maxf(0.0, da - 0.9)
		var db := c.distance_squared_to(b)
		if db > 36.0 and db < 1024.0:
			sc += 0.15
		if cu > off and not (k == 9 and go_run):
			sc -= 3.0
		if k == 9:
			sc += 0.5 * run
		elif k > 9:
			sc += box_b
		if nf.dot((c - np).normalized()) < MatchPerception.COS_BLUR:
			sc += blind_b
		if sc > best_s:
			best_s = sc
			best = c
	search_off[i] = best - a
	return best


func _separate(i: int) -> void:
	var t := team[i]
	var p := tgt[i]
	var ps := pos
	for k in range(t * 11 + 1, t * 11 + 11):
		if k == i:
			continue
		var dv := p - ps[k]
		var dd := dv.length_squared()
		if dd < 9.0 and dd > 0.0001:
			p += dv / sqrt(dd) * (3.0 - sqrt(dd)) * 0.5
	tgt[i] = p


# ---------------------------------------------------------------- 공 소유 판단 (BT 자리)


func _on_ball(i: int) -> void:
	if cal_drib >= 0.0 and team[i] == cal_dt:
		_cal_drib(true)
	if _lay_off(i):
		return
	var t := team[i]
	var p := pos[i]
	var g := goal_of(t)
	var fwd := Vector2(dirs[t], 0)
	if decide_at[i] > tick:
		return
	var press_now := _pressure(1 - t, p, 3.0)
	var poss_ax: float = axes[t][0]
	var r: Array = role[i]
	var cu := to_u(t, p)
	var calm := patience(t)
	# 점유 철학의 위험 회피는 빌드업에서 크고 파이널 서드에선 줄어든다 (뺏겨도 역습 위험이 작은 곳에선 시도)
	var att_zone := clampf((cu - 60.0) / 25.0, 0.0, 1.0)
	var alpha := 1.0 + 2.0 * poss_ax * calm * (1.0 - 0.6 * att_zone)
	var direct := 0.04 + 0.2 * (1.0 - poss_ax)
	if phase[t] == Phase.TRANS_WIN:
		# 막 뺏은 순간: 상대가 정리 안 됐을 때 앞으로 (역습 철학일수록 강하게)
		direct *= 1.5 + 1.5 * (1.0 - poss_ax)
	var loss_cost := 0.06 * (1.0 - cu / 105.0) + 0.01
	var keepv := 0.03 * poss_ax * calm  # 소유를 이어 가는 가치 (점유 철학일수록)
	# 제친 상대 수 가치(패킹): 점유 팀은 안전만 보면 뒤로만 돌린다 → 라인을 넘기는 패스를 상대 1명당 가치로.
	# 임시 결정: 1명당 0.006×(0.5+소유축) — 안전한 백패스(소유 가치 약 0.027)를 3~4명 넘기는 85% 패스가 이기는 수준
	var pack_v := 0.006 * (0.5 + poss_ax)
	var temp := 0.03 * (1.0 - a_decide[i]) + 0.004
	var best_u := -1e9
	var best_kind := 0  # 0 보유, 1 드리블, 2 패스, 3 슈팅
	var best_tgt := p
	var best_rcv := -1
	var best_loft := false
	var best_otl := false  # 라인 뒤 넘기기 후보였나 (계측)
	var best_pc := 0.0
	var best_lay := -1  # 서드맨 내줄 동료
	var v_here := _value(t, p)
	var is_gk := i % 11 == 0
	if debug:
		dbg_cands.clear()
	# 슈팅
	var xg := _shot_xg(i, p, press_now)
	if not is_gk and xg > SHOT_MIN_XG * (1.4 - r[MatchTactics.SHOOT]):
		var us: float = xg * (SHOOT_W + 0.5 * r[MatchTactics.SHOOT]) + rng.randf() * temp
		if us > best_u:
			best_u = us
			best_kind = 3
			best_otl = false
	# 드리블
	if not is_gk:
		var dir := (g - p).normalized().lerp(fwd, 0.5).normalized()
		for side in [-0.6, 0.0, 0.6]:
			var f := p + dir.rotated(side) * 7.0
			f.y = clampf(f.y, -HW + 1.5, HW - 1.5)
			var keep := clampf(
				(0.55 + 0.4 * a_drib[i]) - 0.25 * _map_pressure(t, f) - 0.15 * press_now, 0.05, 0.97
			)
			keep *= _pass_safety(i, p, f, false)  # 길목에 수비가 있으면 못 뚫는다
			var tk := _takeon_def(i, f)
			if tk >= 0:
				keep *= _takeon_p(i, tk, press_now)  # 바로 앞 수비와 1대1 (실제 판정과 같은 확률)
			var prog := (to_u(t, f) - cu) / 105.0
			var ud := (
				0.9 * pow(keep, alpha) * (_value(t, f) + prog * direct + keepv)
				- (1.0 - keep) * loss_cost
			)
			ud += 0.01 * r[MatchTactics.DRIB] + rng.randf() * temp
			if ud > best_u:
				best_u = ud
				best_kind = 1
				best_otl = false
				best_tgt = f
				best_pc = keep
	# 보유 (6m 안에 상대가 없을 때만, 점유 철학일수록 잠깐 더 기다림)
	var press6 := _pressure(1 - t, p, 6.0)
	if press6 < 0.15 and not is_gk:
		var uh := (1.0 - press6) * (v_here + keepv) * (0.85 + 0.1 * poss_ax) + rng.randf() * temp
		if uh > best_u:
			best_u = uh
			best_kind = 0
			best_otl = false
	# 패스
	var vrange := 25.0 + 35.0 * a_vision[i] + (25.0 if is_gk else 0.0)
	for k in range(t * 11, t * 11 + 11):
		if k == i:
			continue
		var q := pos[k]
		var dd := p.distance_to(q)
		if dd < 4.0 or dd > vrange:
			continue
		for lead in 2:
			var aim := q
			if lead == 1:
				var vk := vel[k]
				if vk.x * dirs[t] < 2.5:
					continue  # 앞으로 뛰는 동료에게만 리드 패스
				aim = q + vk * clampf(dd / 14.0, 0.4, 1.6)
				aim.x = clampf(aim.x, -HL + 1.0, HL - 1.0)
				aim.y = clampf(aim.y, -HW + 1.0, HW - 1.0)
			if to_u(t, aim) > offside_u[t] and lead == 0:
				continue  # 이미 오프사이드 위치인 동료에게는 안 줌
			var da := p.distance_to(aim)
			var loft := da > 36.0 or (da > 26.0 and poss_ax < 0.3)
			var pc := _pass_safety(i, p, aim, loft)
			var skill := a_long[i] if loft else a_pass[i]
			if loft:
				pc *= 0.6 + 0.2 * skill  # 뜬 공은 받기·경합이 어렵다 (실측 성공률에 맞춤: 예측 0.8 → 실제 0.62였음)
			pc *= 1.0 - da * 0.006 * (1.0 - skill)
			pc *= 1.0 - 0.3 * _map_pressure(t, aim)
			pc = clampf(pc, 0.02, 0.98)
			var prog := (to_u(t, aim) - cu) / 105.0
			var byp := pack_v * _bypassed(t, cu, to_u(t, aim))
			var up := (
				pow(pc, alpha) * (_value(t, aim) + prog * direct + keepv + byp)
				- (1.0 - pc) * loss_cost
			)
			up += prog * 0.03 * r[MatchTactics.RISK] + rng.randf() * temp
			if debug:
				dbg_cands.append([aim, up, 2])
			if up > best_u:
				best_u = up
				best_kind = 2
				best_otl = false
				best_tgt = aim
				best_rcv = k
				best_loft = loft
				best_pc = pc
				best_lay = -1
			# 서드맨: 마크당한 동료 발밑으로 → 그가 원터치로 앞쪽 빈 동료에게 (압박 탈출 §8.4)
			if lead == 0 and not loft and pc > 0.5 and dd < 25.0 and k % 11 != 0:
				var lay := _third_man(i, k, cu)
				if lay[0] >= 0:
					var pc3: float = pc * lay[1]
					var m: int = lay[0]
					var prog3 := (to_u(t, pos[m]) - cu) / 105.0
					var byp3 := pack_v * _bypassed(t, cu, to_u(t, pos[m]))
					var u3 := (
						pow(pc3, alpha) * (_value(t, pos[m]) + prog3 * direct + keepv + byp3)
						- (1.0 - pc3) * loss_cost
					)
					u3 += prog3 * 0.03 * r[MatchTactics.RISK] + rng.randf() * temp
					if u3 > best_u:
						best_u = u3
						best_kind = 2
						best_otl = false
						best_tgt = aim
						best_rcv = k
						best_loft = false
						best_pc = pc3
						best_lay = m
	# 오픈 플레이 크로스: 측면 끝에서 니어·파 포스트로. 그 지점 공중볼 경합(헤딩 + GK 공중 장악)으로 성공 확률
	var side_v := to_v(t, p)
	var best_cross := false
	if cu > 70.0 and absf(side_v) > BOX_HW - 4.0 and not is_gk:
		var crs := _a(i, "crossing")
		if prof_on:
			prof["xw_%d" % t] = prof.get("xw_%d" % t, 0) + 1
		for zone in 2:
			var aim := to_world(
				t, 99.0 if zone == 0 else 97.0, signf(side_v) * (3.0 if zone == 0 else -4.0)
			)
			var att := 0.0
			var dfn := 0.0
			var rcv := -1
			var rd := 12.0
			for k in 22:
				var dk := pos[k].distance_to(aim)
				if dk > 12.0 or k == i:
					continue
				var wk := 1.0 - dk / 12.0  # 공이 뜬 사이(약 1.5초) 달려 들어올 수 있는 거리
				if team[k] == t:
					if to_u(t, pos[k]) > offside_u[t] + 0.3:
						continue
					att += wk * (0.5 + a_head[k])
					if dk < rd:
						rd = dk
						rcv = k
				elif k % 11 == 0:
					dfn += wk * (0.5 + _a(k, "aerial_command")) * 1.5
				else:
					dfn += wk * (0.5 + a_head[k])
			if rcv < 0:
				continue
			var pc := att / (att + dfn + 0.2) * (0.6 + 0.35 * crs)
			if prof_on:
				prof["xc_%d" % t] = prof.get("xc_%d" % t, [0, 0.0, 0.0])
				prof["xc_%d" % t][0] += 1
				prof["xc_%d" % t][1] += pc
				prof["xc_%d" % t][2] += att
			var prog := (to_u(t, aim) - cu) / 105.0
			var up := (
				pow(pc, alpha) * (0.7 * _value(t, aim) + prog * direct + keepv)
				- (1.0 - pc) * loss_cost
			)
			up += rng.randf() * temp
			if up > best_u:
				best_u = up
				best_kind = 2
				best_otl = false
				best_tgt = aim
				best_rcv = rcv
				best_loft = true
				best_pc = pc
				best_cross = true
				best_lay = -1
	# 라인 뒤로 넘기기 (§8.4 공격 반응): 상대 라인이 높고 뒷공간이 넓으면, 라인 근처 동료와 수비의 경주
	var line_u := offside_u[t]
	if 105.0 - line_u > 18.0:
		var skl := a_long[i]
		var depth := clampf((105.0 - line_u) * 0.35, 8.0, 18.0)  # 뒷공간이 넓을수록 깊게
		for k in range(t * 11 + 1, t * 11 + 11):
			var uk := to_u(t, pos[k])
			if k == i or uk > line_u or uk < line_u - 12.0:
				continue
			var aim := to_world(t, minf(line_u + depth, 99.0), clampf(to_v(t, pos[k]), -25.0, 25.0))
			var da := p.distance_to(aim)
			if da < 20.0 or da > vrange + 15.0:
				continue
			var lag := 0.3 * (1.0 - clampf(vel[k].x * dirs[t] / 5.0, 0.0, 1.0))  # 이미 뛰고 있으면 출발 지연 없음
			var t_r := maxf(pos[k].distance_to(aim) / spd_max[k] + lag, da / 18.0)
			var t_d := 99.0
			var back := Vector2(-dirs[1 - t], 0)  # 상대가 자기 골 쪽으로 뛰는 방향
			for o in range((1 - t) * 11, (1 - t) * 11 + 11):
				var to_o := pos[o].distance_to(aim) / spd_max[o]
				if o % 11 != 0 and vel[o].dot(back) < 2.0:
					to_o += 0.45  # 앞을 보고 있던 수비: 반응 + 몸 돌리기
				elif o % 11 == 0 and absf(to_v(t, aim)) > BOX_HW:
					to_o += 0.3  # GK가 박스 밖 측면까지 나오기
				t_d = minf(t_d, to_o)
			var pc := clampf(0.5 + 0.35 * (t_d - t_r), 0.05, 0.9) * (0.75 + 0.2 * skl)
			pc *= 1.0 - da * 0.006 * (1.0 - skl)
			var prog := (to_u(t, aim) - cu) / 105.0
			var up := (
				pow(pc, alpha) * (_value(t, aim) + prog * direct + keepv) - (1.0 - pc) * loss_cost
			)
			up += prog * 0.03 * r[MatchTactics.RISK] + rng.randf() * temp
			if up > best_u:
				best_u = up
				best_kind = 2
				best_otl = false
				best_tgt = aim
				best_rcv = k
				best_loft = true
				best_otl = true
				best_pc = pc
				best_cross = false
				best_lay = -1
	if prof_on:  # 판단 분포 계측: 팀_구역(0~2)_종류
		var zk := (
			"dec_%d_%d_%d" % [t, clampi(int(cu / 35.0), 0, 2), best_kind + (4 if best_otl else 0)]
		)
		prof[zk] = prof.get(zk, 0) + 1
		if best_kind == 2:
			var pk := "pdu_%d_%d" % [t, clampi(int(cu / 35.0), 0, 2)]
			prof[pk] = prof.get(pk, 0.0) + (to_u(t, best_tgt) - cu)
	var hold := lerpf(0.45, 0.9, poss_ax) * (1.0 - 0.6 * press_now)
	decide_at[i] = tick + int(hold * HZ)
	match best_kind:
		0:
			tgt[i] = p
			urg[i] = 0.3
		1:
			tgt[i] = best_tgt
			urg[i] = 0.85
			last_act = "carry"
			_take_on(i, best_tgt, press_now)
			if prof_on:
				cal_drib = best_pc
				cal_dt = t
		2:
			_kick_pass(i, best_rcv, best_tgt, best_loft, press_now)
			otl_live = best_otl
			cal_pc = best_pc if prof_on else -1.0
			cal_loft = best_loft
			if best_cross:
				is_cross = true
				st.crosses[t] += 1
			if best_otl:
				st.otl_att[t] += 1
			if best_lay >= 0:
				lay_to[best_rcv] = best_lay
				lay_until[best_rcv] = tick + int(2.5 * HZ)
				st.third_man[t] += 1
			_give_and_go(i, best_tgt, best_loft, press_now)
		3:
			_shoot(i, xg, press_now, false)


## 주고 달리기 (2대1·서드맨의 기본): 짧은 땅볼 패스 뒤 앞 공간으로 뛰어 다시 받을 길을 만든다
## 돌파: 드리블 방향 앞 2.5m 안에 (아직 안 제쳐진) 수비가 있으면 1대1 판정. 지면 수비가 공을 뺏는다(파울 가능).
## 전에는 드리블이 목표점만 바꾸고 아무도 막지 않아 사실상 위험이 없었다 (실측 유지율 99.7%).
func _take_on(i: int, aim: Vector2, press: float) -> void:
	var k := _takeon_def(i, aim)
	if k < 0:
		return
	var t := team[i]
	st.takeons[t] += 1
	if rng.randf() < _takeon_p(i, k, press):
		st.takeons_ok[t] += 1
		tackle_cd[k] = tick + int(1.4 * HZ)  # 제쳐짐
	else:
		_tackle_resolve(k, i, 1.0, 0.05)


## 드리블 방향 앞 2.5m 안의 (아직 안 제쳐진) 가장 가까운 수비, 없으면 -1
func _takeon_def(i: int, aim: Vector2) -> int:
	var p := pos[i]
	var dir := (aim - p).normalized()
	var k := -1
	var kd := 2.5
	for o in range((1 - team[i]) * 11, (1 - team[i]) * 11 + 11):
		var dv := pos[o] - p
		var dd := dv.length()
		if dd < kd and tackle_cd[o] < tick and dv.dot(dir) > 0.3 * dd:
			kd = dd
			k = o
	return k


## 돌파 성공 확률. 임시 결정: 같은 능력이면 약 50% (현실 돌파 성공률 45~55%),
## 3m 안 다른 수비 1명마다 −0.12 (밀집 수비 앞 돌파는 협력 수비에 막힌다 — 로우블록 박스 진입 과다 원인)
func _takeon_p(i: int, k: int, press: float) -> float:
	var extra := 0
	for o in range((1 - team[i]) * 11, (1 - team[i]) * 11 + 11):
		if o != k and pos[o].distance_squared_to(pos[i]) < 9.0:
			extra += 1
	return clampf(
		0.5 + 0.6 * (a_drib[i] - a_tackle[k]) - 0.15 * press - 0.12 * extra, 0.1, 0.85
	)


## 서드맨 후보: k가 받아서 원터치로 줄 수 있는, 지금 공보다 앞(+5m) 동료 중 가장 안전한 쪽. [동료, 성공 확률]
## shortcut: 내주는 패스 안전도는 지금 위치 기준(공이 가는 동안 움직임 무시), 실측 cal로 다시 볼 것
func _third_man(i: int, k: int, cu: float) -> Array:
	var t := team[i]
	var best := -1
	var best_p := 0.0
	for m in range(t * 11 + 1, t * 11 + 11):
		if m == i or m == k:
			continue
		var um := to_u(t, pos[m])
		var dm := pos[k].distance_to(pos[m])
		if um < cu + 5.0 or dm < 5.0 or dm > 22.0 or um > offside_u[t]:
			continue
		var pm := _pass_safety(k, pos[k], pos[m], false) * (1.0 - 0.3 * _map_pressure(t, pos[m]))
		pm *= 0.9 + 0.08 * a_pass[k]  # 원터치는 조금 어렵다
		if pm > best_p:
			best_p = pm
			best = m
	return [best, best_p] if best_p > 0.5 else [-1, 0.0]


## 계획된 서드맨 내주기 실행. 아직 열려 있으면 원터치 패스 (true), 아니면 평소 판단
func _lay_off(i: int) -> bool:
	var m := lay_to[i]
	lay_to[i] = -1
	if m < 0 or lay_until[i] < tick or team[m] != team[i]:
		return false
	var pm := _pass_safety(i, pos[i], pos[m], false)
	if pm < 0.5:
		return false
	st.third_man_ok[team[i]] += 1
	_kick_pass(i, m, pos[m], false, _pressure(1 - team[i], pos[i], 2.5))
	decide_at[i] = tick + int(0.5 * HZ)
	return true


## u0~u1 사이(팀 기준 앞쪽)에 있는 상대 필드 선수 수 = 그 패스가 제치는 상대
func _bypassed(t: int, u0: float, u1: float) -> int:
	if u1 <= u0 + 2.0:
		return 0
	var n := 0
	for o in range((1 - t) * 11 + 1, (1 - t) * 11 + 11):
		var uo := to_u(t, pos[o])
		if uo > u0 and uo < u1:
			n += 1
	return n


func _cal_drib(kept: bool) -> void:
	var ck := "cal_D%d" % clampi(int(cal_drib * 10.0), 0, 9)
	var cv: Array = prof.get(ck, [0, 0])
	cv[0] += 1
	cv[1] += 1 if kept else 0
	prof[ck] = cv
	cal_drib = -1.0


func _give_and_go(i: int, aim: Vector2, loft: bool, press: float) -> void:
	if loft or i % 11 == 0 or pos[i].distance_to(aim) > 18.0:
		return
	var t := team[i]
	var cu := to_u(t, pos[i])
	if cu < 35.0:
		return  # 자기 진영 깊은 곳에선 안 뛴다 (레스트 디펜스)
	var p_go: float = (
		(0.15 + 0.35 * a_offb[i]) * (0.6 + 0.8 * press) * (0.5 + role[i][MatchTactics.RUN])
	)
	if rng.randf() > p_go:
		return
	var tu := minf(cu + 12.0, offside_u[t] - 0.5)
	var v := to_v(t, pos[i])
	if tu - cu < 4.0:
		tu = minf(cu + 4.0, offside_u[t] - 0.5)
		v += 8.0 * (-signf(v) if absf(v) > 12.0 else (1.0 if rng.randf() < 0.5 else -1.0))
	run_tgt[i] = to_world(t, tu, clampf(v, -30.0, 30.0))
	run_until[i] = tick + int(1.6 * HZ)


## 참을성 1→0.3: 공격이 8초 넘게 전진 못 하면 위험 회피가 풀리고 템포를 올린다 (메마른 점유 방지)
## 임시 결정: 8초 뒤부터 20초에 걸쳐 풀림. 실측 소유 시퀀스 길이로 다시 맞춘다
func patience(t: int) -> float:
	if poss_team != t or seq_from[t] != poss_tick:
		return 1.0
	var stale := (tick - seq_prog[t]) / float(HZ)
	return clampf(1.0 - (stale - 8.0) / 20.0, 0.3, 1.0)


## 실제 슈팅 xG: 위치 + 주변 수비 + GK가 각을 좁혔나
func _shot_xg(i: int, p: Vector2, press_now: float) -> float:
	var t := team[i]
	var o := 1 - t
	var xg := xg_at(t, p) * (1.0 - 0.35 * press_now) * (1.0 - 0.35 * _pressure(o, p, 5.0))
	var gd := pos[o * 11].distance_to(p)
	if gd < 4.0:
		xg *= 0.55 + 0.45 * gd / 4.0
	return xg


## 위치 가치 (xT 근사): 그곳에서 슈팅할 때 기대 득점 + 전진
func _value(t: int, p: Vector2) -> float:
	var mp := _map_pressure(t, p)
	return xg_fast(t, p) * 0.8 * (1.0 - 0.6 * mp) + 0.02 * to_u(t, p) / 105.0


## 영향 맵으로 본 그 칸의 상대 밀도 0~1 (판단용 근사)
func _map_pressure(t: int, p: Vector2) -> float:
	return minf(map.density(1 - t, p) * 0.5, 1.0)


## 반경 안 상대 압박 정도 0~1
func _pressure(o: int, p: Vector2, rad: float) -> float:
	var s := 0.0
	var r2 := rad * rad
	for k in range(o * 11, o * 11 + 11):
		var dd := pos[k].distance_squared_to(p)
		if dd < r2:
			s += 1.0 - sqrt(dd) / rad
	return minf(s, 1.0)


## 패스길 안전도: 상대가 공보다 먼저 길목에 닿을 수 있나
func _pass_safety(i: int, a: Vector2, b: Vector2, loft: bool) -> float:
	var o := 1 - team[i]
	var ab := b - a
	var l2 := ab.length_squared()
	var risk := 0.0
	var dd := sqrt(l2)
	# 실제 땅볼 속도(_kick_pass와 같은 식)의 평균으로 도달 시간, 수비 도달 거리는 추격 판정(_intercept_time)과 같은 0.85·최고속
	var bsp := (sqrt(100.0 + 2.0 * ROLL * dd) + 10.0) * 0.5 if not loft else 18.0
	for k in range(o * 11, o * 11 + 11):
		var q := pos[k]
		var tt := clampf((q - a).dot(ab) / l2, 0.0, 1.0)
		if loft and tt < 0.8:
			continue  # 띄운 공은 낙하 지점 근처만
		var c := a + ab * tt
		var dist := q.distance_to(c)
		var ball_t := dd * tt / bsp
		var reach := 1.2 + spd_max[k] * maxf(ball_t - 0.2, 0.0) * 0.85
		if dist < reach:
			risk += (1.0 - dist / reach) * (0.9 if k % 11 != 0 else 0.6)
	return clampf(1.0 - risk, 0.0, 1.0)


# ---------------------------------------------------------------- 킥


func _release(i: int) -> void:
	owner = -1
	kicker = i
	kick_tick = tick
	last_touch = i
	intended = -1
	is_cross = false
	shot = Shot.NONE
	touch_cd[i] = tick + 18


func _kick_pass(i: int, rcv: int, aim: Vector2, loft: bool, press: float, throw := false) -> void:
	var t := team[i]
	var p := ball2()
	var skill := a_long[i] if loft else a_pass[i]
	var err := deg_to_rad(lerpf(7.0, 1.5, skill) * (1.0 + press))
	if throw:
		err = deg_to_rad(3.0)
	var to := aim - p
	var dd := to.length()
	var dir := to.normalized().rotated(rng.randfn(0.0, err))
	dd *= 1.0 + rng.randfn(0.0, 0.06 * (1.5 - skill))
	_release(i)
	intended = rcv
	pass_target = p + dir * dd
	pass_from_u = to_u(t, p)
	last_pass_du = to_u(t, aim) - pass_from_u
	if pass_from_u < 63.0:
		st.ppda_pass[t] += 1
	if loft:
		st.long_passes[t] += 1
	if loft:
		var flat := dd * 0.85
		var ang := deg_to_rad(30.0 if not throw else 20.0)
		var sp := sqrt(flat * GRAV / sin(2.0 * ang)) * 1.06  # 공기 저항 보정
		b_vel = Vector3(dir.x * sp * cos(ang), sp * sin(ang), dir.y * sp * cos(ang))
	else:
		var sp := sqrt(100.0 + 2.0 * ROLL * dd)
		if throw:
			sp = minf(sp, 13.0)
		b_vel = Vector3(dir.x * sp, 0.0, dir.y * sp)
	b_pos.y = maxf(b_pos.y, BALL_R)
	# 오프사이드: 패스 순간 위치로 판정
	offside_mask = 0
	if not throw and restart != Restart.GOAL_KICK and restart != Restart.CORNER:
		for k in range(t * 11 + 1, t * 11 + 11):
			if k != i and to_u(t, pos[k]) > offside_u[t] + 0.3:
				offside_mask |= 1 << k
	st.passes[t] += 1
	last_act = "pass"
	emit("pass", t, i, {"to": rcv, "loft": loft})


func _cross(i: int, aim: Vector2) -> void:
	_kick_pass(i, -1, aim, true, 0.0)
	is_cross = true


func _shoot(i: int, xg: float, press: float, header: bool) -> void:
	var t := team[i]
	var o := 1 - t
	var p := ball2()
	var g := goal_of(t)
	var gk := o * 11
	var q := xg * XG_SCALE
	q *= lerpf(0.75, 1.25, a_heading_or_finish(i, header))
	q *= lerpf(1.2, 0.8, a_gk[gk])
	# 블록: 슈팅 길목 가까운 수비수
	var p_block := 0.0
	for k in range(o * 11 + 1, o * 11 + 11):
		var dk := pos[k].distance_to(p)
		if dk < 4.0 and (pos[k] - p).dot(g - p) > 0.0:
			p_block += 0.12 * (1.0 - dk / 4.0) * (1.0 + _a(k, "blocking"))
	var on_t := clampf(0.35 + 0.35 * a_finish[i] - 0.2 * press, 0.15, 0.8)
	var roll := rng.randf()
	var out := Shot.MISS
	if roll < p_block:
		out = Shot.BLOCK
	elif roll < p_block + q:
		out = Shot.GOAL
	elif roll < p_block + maxf(on_t, q + 0.05):
		out = Shot.SAVE
	# 결과를 실제 궤적으로 만든다 (시뮬이 곧 결과 — 연출과 결과가 같은 공)
	var aim: Vector3
	var gkp := pos[gk]
	match out:
		Shot.GOAL:
			var side := -1.0 if gkp.y > 0 else 1.0
			aim = Vector3(g.x, rng.randf_range(0.2, 2.1), side * rng.randf_range(1.8, 3.3))
		Shot.SAVE:
			aim = Vector3(g.x, rng.randf_range(0.3, 1.8), clampf(gkp.y, -3.0, 3.0))
		Shot.MISS:
			if rng.randf() < 0.5:
				aim = Vector3(g.x, rng.randf_range(2.7, 4.5), rng.randf_range(-3.5, 3.5))
			else:
				var s2 := 1.0 if rng.randf() < 0.5 else -1.0
				aim = Vector3(g.x, rng.randf_range(0.2, 2.0), s2 * rng.randf_range(4.0, 7.0))
		Shot.BLOCK:
			if rng.randf() < 0.35:  # 몸 맞고 골라인 밖 → 코너
				var sy := signf(p.y) if p.y != 0.0 else 1.0
				aim = Vector3(g.x + signf(g.x) * 2.0, 0.5, sy * rng.randf_range(6.0, 16.0))
			else:
				var dv := Vector2.from_angle(rng.randf() * TAU)
				aim = Vector3(p.x + dv.x * 15.0, 0.3, p.y + dv.y * 15.0)
	_release(i)
	shot = out
	shot_team = t
	var flat := Vector2(aim.x - p.x, aim.z - p.y)
	var sp := 26.0 if not header else 14.0
	if out == Shot.BLOCK:
		sp = 9.0
	var ft := flat.length() / sp
	var vy := (aim.y - b_pos.y + 0.5 * GRAV * ft * ft) / ft
	b_vel = Vector3(flat.x / ft, vy, flat.y / ft)
	st.shots[t] += 1
	st.xg[t] += xg
	if out == Shot.GOAL or out == Shot.SAVE:
		st.on_target[t] += 1
	last_act = "shot"
	emit(
		"shot",
		t,
		i,
		{
			"xg": snappedf(xg, 0.001),
			"out": Shot.keys()[out],
			"dist": snappedf(p.distance_to(g), 0.1),
			"def": _pressure(o, p, 5.0)
		}
	)


func a_heading_or_finish(i: int, header: bool) -> float:
	return a_head[i] if header else a_finish[i]


func _try_tackle(i: int) -> void:
	var t := team[i]
	var v := owner
	if v < 0:
		return
	tackle_cd[i] = tick + int(1.0 * HZ)
	var press_ax: float = axes[t][1]
	var near_goal := to_u(t, pos[v]) < 25.0
	# 붙었다고 매번 들어가지 않는다: 압박 성향·골문 근처일수록 자주 (나머지는 지연·견제)
	if rng.randf() > 0.06 + 0.14 * press_ax + (0.2 if near_goal else 0.0):
		return
	_tackle_resolve(i, v, clampf(0.32 + 0.45 * (a_tackle[i] - a_drib[v]), 0.08, 0.75), 0.1)


func _tackle_resolve(i: int, v: int, p_win: float, foul_base: float) -> void:
	var t := team[i]
	var r := rng.randf()
	var p_foul := foul_base + 0.08 * a_aggr[i]
	st.tackles[t] += 1
	if to_u(1 - t, pos[v]) < 63.0:
		st.def_actions[t] += 1
	if r < p_foul:
		st.fouls[t] += 1
		emit("foul", t, i, {"on": v})
		var fp := pos[v]
		var vt := 1 - t
		var vu := to_u(vt, fp)
		if vu > 105.0 - BOX_D and absf(fp.y) < BOX_HW:
			_begin_restart(Restart.PENALTY, vt, to_world(vt, 105.0 - 11.0, 0.0), 2.5)
		else:
			_begin_restart(Restart.FREE_KICK, vt, fp, 2.0)
	elif r < p_foul + p_win:
		tackle_cd[v] = tick + int(0.8 * HZ)
		touch_cd[v] = tick + 30
		if rng.randf() < 0.55:
			_gain(i)
		else:
			_release(v)
			var dv := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.0, 7.0)
			b_vel = Vector3(dv.x, 0.0, dv.y)
			last_touch = i
		emit("tackle_won", t, i)
	else:
		tackle_cd[i] = tick + int(1.4 * HZ)  # 제쳐짐


# ---------------------------------------------------------------- 몸 (60Hz)


func _body() -> void:
	for i in N:
		var p := pos[i]
		var v := vel[i]
		var to := tgt[i] - p
		# 체력: 3m/s 넘는 달리기는 (속도-3)²에 비례해 소모, 2.5m/s 아래면 조금 회복
		var sp := v.length()
		var e := energy[i]
		if sp > 3.0:
			var ld := (sp - 3.0) * (sp - 3.0) * DT
			hi_load[i] += ld
			e -= drain_k[i] * ld
		elif sp < 2.5:
			e += 0.00002 * DT
		e = clampf(e, 0.0, 1.0)
		energy[i] = e
		var cap := spd_max[i] * urg[i] * (0.8 + 0.2 * e)
		if owner == i:
			cap *= 0.72 + 0.18 * a_drib[i]
		var want := to * 1.6
		var wl := want.length_squared()
		if wl > cap * cap:
			want *= cap / sqrt(wl)
		var dv := want - v
		var amax := acc_max[i] * DT * (0.75 + 0.25 * e)
		var dl := dv.length_squared()
		if dl > amax * amax:
			dv *= amax / sqrt(dl)
		v += dv
		vel[i] = v
		p += v * DT
		p.x = clampf(p.x, -HL - 3.0, HL + 3.0)
		p.y = clampf(p.y, -HW - 3.0, HW + 3.0)
		pos[i] = p
	_collide()


## 상대끼리 몸 충돌: 0.75m(몸 두 개) 안이면 밀어내고 서로 다가가는 속도는 없앤다.
## 전엔 상대 몸을 그냥 통과해서, 공 가진 선수가 수비를 뚫고 걸어 들어갔다. 돌파에 진 수비(tackle_cd)는 공 가진 선수를 못 막는다.
func _collide() -> void:
	for i in 11:
		for j in range(11, 22):
			var d := pos[j] - pos[i]
			var dd := d.length_squared()
			if dd >= 0.5625 or dd < 1e-6:
				continue
			if (owner == i and tackle_cd[j] > tick) or (owner == j and tackle_cd[i] > tick):
				continue
			var l := sqrt(dd)
			var nrm := d / l
			var push := (0.75 - l) * 0.5
			pos[i] -= nrm * push
			pos[j] += nrm * push
			var rel := (vel[i] - vel[j]).dot(nrm)
			if rel > 0.0:
				vel[i] -= nrm * rel * 0.5
				vel[j] += nrm * rel * 0.5


# ---------------------------------------------------------------- 공 (60Hz)


func _ball() -> void:
	if owner >= 0:
		var p := pos[owner]
		var v := vel[owner]
		var f := v.normalized() if v.length_squared() > 0.25 else Vector2(dirs[team[owner]], 0)
		var bp := p + f * 0.55
		bp.x = clampf(bp.x, -HL + 0.3, HL - 0.3)  # 몰고 있는 공은 라인 안 (shortcut: 드리블로 라인 밖에 나가는 상황 없음)
		bp.y = clampf(bp.y, -HW + 0.3, HW - 0.3)
		b_pos = Vector3(bp.x, BALL_R, bp.y)
		b_vel = Vector3(v.x, 0, v.y)
		_check_lines()
		return
	# 공중 / 구르기
	var v := b_vel
	if b_pos.y > BALL_R + 0.001 or v.y > 0.0:
		v.y -= GRAV * DT
		if shot == Shot.NONE:
			v -= v * v.length() * AIR_K * DT  # 슈팅은 궤적 계산과 맞추려고 저항 없음
		b_pos += v * DT
		if b_pos.y < BALL_R:
			b_pos.y = BALL_R
			if v.y < -1.2:
				v.y = -v.y * 0.55
				v.x *= 0.8
				v.z *= 0.8
			else:
				v.y = 0.0
	else:
		var h := Vector2(v.x, v.z)
		var sp := h.length()
		if sp > 0.0:
			var ns := maxf(sp - (ROLL + 0.02 * sp * sp) * DT, 0.0)
			h *= ns / sp
			v = Vector3(h.x, 0.0, h.y)
			b_pos += v * DT
	b_vel = v
	if shot != Shot.NONE and tick - kick_tick > 3 * HZ:
		shot = Shot.NONE  # 멈춘 슈팅 공은 다시 누구나
	_posts()
	if _check_lines():
		return
	_touches()


## 골대·크로스바 반사
func _posts() -> void:
	if absf(absf(b_pos.x) - HL) > 0.3:
		return
	var az := absf(b_pos.z)
	if b_pos.y < GOAL_H and absf(az - GOAL_HW) < POST_R + BALL_R:
		if signf(b_vel.x) == signf(b_pos.x):
			b_vel.x = -b_vel.x * 0.6
			b_vel.z += rng.randfn(0.0, 1.5)
			emit("post", -1, -1)
	elif az < GOAL_HW and absf(b_pos.y - GOAL_H) < POST_R + BALL_R:
		if signf(b_vel.x) == signf(b_pos.x):
			b_vel.x = -b_vel.x * 0.5
			b_vel.y = -absf(b_vel.y)
			emit("bar", -1, -1)


## 골·라인 아웃 → 재개. 처리했으면 true
func _check_lines() -> bool:
	if absf(b_pos.x) > HL + BALL_R:
		var end_t := 0 if signf(b_pos.x) == float(dirs[0]) else 1  # 이 골을 공격하는 팀
		var def_t := 1 - end_t
		if absf(b_pos.z) < GOAL_HW and b_pos.y < GOAL_H:
			st.goals[end_t] += 1
			emit(
				"goal",
				end_t,
				last_touch,
				{"score": [st.goals[0], st.goals[1]], "by": last_act, "shot": Shot.keys()[shot]}
			)
			_set_kickoff(def_t)
			return true
		var lt := team[last_touch] if last_touch >= 0 else def_t
		var sz := signf(b_pos.z) if b_pos.z != 0 else 1.0
		if lt == def_t:
			st.corners[end_t] += 1
			_begin_restart(Restart.CORNER, end_t, Vector2(signf(b_pos.x) * HL, sz * HW), 3.0)
		else:
			st.goal_kicks[def_t] += 1
			_begin_restart(Restart.GOAL_KICK, def_t, to_world(def_t, 5.5, sz * 5.0), 2.5)
		return true
	if absf(b_pos.z) > HW + BALL_R:
		var lt2 := team[last_touch] if last_touch >= 0 else 0
		st.throws[1 - lt2] += 1
		var x := clampf(b_pos.x, -HL + 1.0, HL - 1.0)
		_begin_restart(Restart.THROW, 1 - lt2, Vector2(x, signf(b_pos.z) * HW), 1.8)
		return true
	return false


## 굴러오는 공 받기·가로채기·헤더·GK 처리
func _touches() -> void:
	var b := ball2()
	var h := b_pos.y
	var sp := b_vel.length()
	# 닿을 수 있는 선수 중 (거리 / 닿는 범위)가 가장 작은 한 명만 시도 — 선수 순서 편향 없음
	var pick := -1
	var pick_r := 1.0
	var pick_box := false
	for i in N:
		if touch_cd[i] > tick:
			continue
		var t := team[i]
		var is_gk := i % 11 == 0
		# 슈팅 공은 결과대로: 골·빗나감은 아무도 못 건드림, 선방은 GK만
		if shot != Shot.NONE and shot != Shot.BLOCK and not (shot == Shot.SAVE and is_gk):
			continue
		var in_box := is_gk and to_u(t, b) < BOX_D + 0.5 and absf(to_v(t, b)) < BOX_HW + 0.5
		var reach := 0.9
		var top := 0.7
		if in_box:
			reach = 1.6 if shot != Shot.SAVE else 2.6
			top = 2.6
		elif h > 0.7:
			reach = 1.0
			top = 2.3 + 0.4 * a_head[i]
		if h > top:
			continue
		var rr := pos[i].distance_squared_to(b) / (reach * reach)
		if rr < pick_r:
			pick_r = rr
			pick = i
			pick_box = in_box
	if pick >= 0:
		_touch(pick, pick_box, h, sp, b)


func _touch(i: int, in_box: bool, h: float, sp: float, b: Vector2) -> void:
	var t := team[i]
	var is_gk := i % 11 == 0
	if _offside_called(i):
		return
	if shot == Shot.SAVE:
		_gk_save(i)
		return
	touch_cd[i] = tick + 18
	if in_box:
		if rng.randf() < 0.85 + 0.1 * a_gk[i]:
			_gain(i)
			decide_at[i] = tick + int(1.2 * HZ)
			return
		_deflect(i, 0.5)
		return
	if h > 1.2 and _header(i, b):
		return
	# 자기 박스에서 크로스·컷백을 막으면 꽤 자주 골라인 밖 (코너)
	var kt := team[kicker] if kicker >= 0 else -1
	if kt == 1 - t and (is_cross or to_u(t, b) < 8.0) and to_u(t, b) < BOX_D and rng.randf() < 0.35:
		_release(i)
		b_vel = Vector3(-dirs[t] * rng.randf_range(5.0, 9.0), 1.5, signf(b.y + 0.01) * 3.0)
		_offside_reset_if_opponent(i)
		last_act = "block"
		return
	# 받기: 평범한 패스는 대부분 깔끔하게(터치 0.65 → 약 0.9), 빠르거나 뜬 공·압박일수록 흘림
	var p := 0.78 + 0.2 * a_touch[i] - maxf(0.0, sp - 11.0) * 0.04
	p -= 0.15 * _pressure(1 - t, b, 2.5)
	if h > 0.7:
		p -= 0.15
	if i != intended and team[i] != (team[kicker] if kicker >= 0 else -1):
		p *= 0.5 + 0.4 * a_inter[i]  # 가로채기는 예상 못 한 공
	if rng.randf() < clampf(p, 0.1, 0.97):
		_gain(i)
	else:
		if i == intended:
			st.ctrl_fail[t] += 1  # 받는 선수가 흘림 (패스 실패 원인 분해용)
		_deflect(i, 0.45)


## 공중볼 헤더: 처리했으면 true (상대 박스 헤딩슛·자기 박스 걷어내기·흘리기)
func _header(i: int, b: Vector2) -> bool:
	var t := team[i]
	var opp_box := to_u(t, b) > 105.0 - BOX_D and absf(to_v(t, b)) < BOX_HW
	var own_box := to_u(t, b) < BOX_D + 4.0
	if opp_box and (is_cross or poss_team == t):
		owner = -1
		var xg := xg_at(t, b) * 0.55
		st.headers = st.get("headers", 0) + 1
		_shoot(i, xg, _pressure(1 - t, b, 2.0), true)
		return true
	if own_box and rng.randf() < 0.3:
		# 급한 헤더는 뒤로 흘러 골라인 밖 (코너)
		_release(i)
		var gx := -dirs[t] * 1.0
		b_vel = Vector3(
			gx * rng.randf_range(6.0, 10.0), 3.0, signf(b.y + 0.01) * rng.randf_range(2.0, 6.0)
		)
		_offside_reset_if_opponent(i)
		last_act = "clear"
		return true
	if own_box or rng.randf() < 0.3:
		_clear(i)
		return true
	return false


func _deflect(i: int, keep: float) -> void:
	last_touch = i
	b_vel *= keep
	b_vel.x += rng.randfn(0.0, 2.0)
	b_vel.z += rng.randfn(0.0, 2.0)
	b_vel.y = absf(b_vel.y) * 0.3
	shot = Shot.NONE
	last_act = "deflect"
	_offside_reset_if_opponent(i)


func _clear(i: int) -> void:
	var t := team[i]
	var dv := Vector2(dirs[t], rng.randfn(0.0, 0.6)).normalized()
	var sp := rng.randf_range(16.0, 24.0)
	_release(i)
	b_vel = Vector3(dv.x * sp * 0.8, sp * 0.6, dv.y * sp * 0.8)
	_offside_reset_if_opponent(i)
	last_act = "clear"
	emit("clear", t, i)


func _gk_save(i: int) -> void:
	var t := team[i]
	touch_cd[i] = tick + 30
	shot = Shot.NONE
	_offside_reset_if_opponent(i)
	if rng.randf() < 0.45 + 0.4 * _a(i, "handling"):
		_gain(i)
		decide_at[i] = tick + int(1.5 * HZ)
		emit("save", t, i, {"held": true})
	else:
		last_touch = i
		var sz := signf(b_pos.z) if b_pos.z != 0 else 1.0
		b_vel = Vector3(
			-signf(b_pos.x) * rng.randf_range(0.0, 6.0), 3.0, sz * rng.randf_range(4.0, 9.0)
		)
		if rng.randf() < 0.5:
			b_vel = Vector3(signf(b_pos.x) * 5.0, 3.5, sz * 5.0)  # 골대 옆·위로 쳐내 골라인 밖 → 코너
		last_act = "parry"
		emit("save", t, i, {"held": false})


func _offside_reset_if_opponent(i: int) -> void:
	if kicker >= 0 and team[kicker] != team[i]:
		offside_mask = 0


## 오프사이드 위치 선수가 공을 건드리면(잡든 흘리든) 판정 → 상대 간접 프리킥
func _offside_called(i: int) -> bool:
	var t := team[i]
	if not (offside_mask & (1 << i)) or kicker < 0 or team[kicker] != t:
		return false
	st.offsides[t] += 1
	emit("offside", t, i)
	offside_mask = 0
	_begin_restart(Restart.FREE_KICK, 1 - t, pos[i], 1.5)
	return true


## 공 소유 획득 (오프사이드·소유 전환·압박 성공 지표)
func _gain(i: int) -> void:
	var t := team[i]
	if _offside_called(i):
		return
	offside_mask = 0
	if cal_pc >= 0.0 and kicker >= 0 and intended >= 0 and owner < 0:  # 계측: 예측 성공률 vs 실제
		var ck := "cal_%s%d" % ["L" if cal_loft else "G", clampi(int(cal_pc * 10.0), 0, 9)]
		var cv: Array = prof.get(ck, [0, 0, 0, 0])
		cv[0] += 1
		cv[1] += 1 if team[kicker] == t else 0
		cv[2] += 1 if team[kicker] != t and last_touch == intended else 0  # 받는 선수가 놓침
		cv[3] += 1 if team[kicker] != t and last_touch == kicker else 0  # 아무도 안 건드림(빗나감·늦음)
		prof[ck] = cv
		cal_pc = -1.0
	if kicker >= 0 and team[kicker] == t and intended >= 0 and owner < 0:
		st.passes_ok[t] += 1
		if to_u(t, pos[i]) - pass_from_u > 10.0:
			st.fwd_passes[t] += 1
	if kicker >= 0 and team[kicker] != t and intended >= 0 and owner < 0:
		st.interceptions[t] += 1
		if to_u(1 - t, pos[i]) < 63.0:
			st.def_actions[t] += 1
	if otl_live and kicker >= 0 and owner < 0:
		st.otl_ok[t] += 1 if team[kicker] == t else 0
	otl_live = false
	if kicker >= 0 and team[kicker] == t and owner < 0:
		var o := 1 - t
		if to_u(o, pos[i]) < line_u[o] - 1.0 and phase[o] != Phase.SET:
			st.behind_line[o] += 1  # 상대 라인 뒤에서 받음
	if cal_drib >= 0.0 and t != cal_dt:
		_cal_drib(false)
	if poss_team != t:
		if to_u(t, pos[i]) > HL:
			st.press_wins[t] += 1
		if tick - press_t0[t] < 5 * HZ:
			st.press_wins5[t] += 1
		if tick - cp_lost[t] < 5 * HZ:
			st.cp_regain5[t] += 1
		press_t0[t] = -99999
		cp_lost[t] = -99999
		cp_lost[1 - t] = tick
		st.cp_losses[1 - t] += 1
		if prof_on:  # 계측: 뺏긴 곳(뺏긴 팀 기준 구역 0~2)과 마지막 행동
			var lk := "loss_%d_%d_%s" % [1 - t, clampi(int(to_u(1 - t, pos[i]) / 35.0), 0, 2), last_act]
			prof[lk] = prof.get(lk, 0) + 1
		for k in range((1 - t) * 11, (1 - t) * 11 + 11):  # 뺏긴 팀: 전환 순간 0.2~0.5초 안에 둘러봄
			scan_at[k] = mini(scan_at[k], tick + int(lerpf(0.5, 0.2, a_scan[k]) * HZ))
		poss_team = t
		poss_tick = tick
		emit("win", t, i)
	owner = i
	owner_since = tick
	last_touch = i
	intended = -1
	shot = Shot.NONE
	is_cross = false
	b_vel = Vector3.ZERO
	# 받고 공을 다루는 시간: 여유 있으면 길게(0.4~0.8초), 붙으면 빨리(원터치에 가깝게)
	var pr := _pressure(1 - t, pos[i], 4.0)
	decide_at[i] = tick + int(lerpf(0.8, 0.4, a_touch[i]) * (1.0 - 0.5 * pr) * HZ)
	if lay_to[i] >= 0 and lay_until[i] > tick:
		decide_at[i] = tick + int(0.15 * HZ)  # 서드맨 내주기는 원터치


# ---------------------------------------------------------------- 재개 (세트피스 정지 국면)


func _begin_restart(kind: int, t: int, at: Vector2, wait: float) -> void:
	if dead_time and DEAD_S.has(kind) and not (kind == Restart.KICKOFF and half_ticks < HZ):
		var rg: Array = DEAD_S[kind]
		wait = maxf(wait, rng.randf_range(rg[0], rg[1]) * match_s / 5400.0)
	restart = kind
	restart_team = t
	restart_pos = at
	restart_at = tick + int(wait * HZ)
	owner = -1
	intended = -1
	shot = Shot.NONE
	offside_mask = 0
	b_pos = Vector3(at.x, BALL_R, at.y)
	b_vel = Vector3.ZERO
	if kind == Restart.GOAL_KICK:
		restart_taker = t * 11
	else:
		restart_taker = _nearest(t, at, 1, kind != Restart.PENALTY)[0]
		if kind == Restart.KICKOFF:
			pos[restart_taker] = at - Vector2(dirs[t] * 0.5, 0)
	poss_team = t
	poss_tick = tick
	scan_at.fill(tick)  # 재개 뒤 첫 두뇌에서 다 둘러봄
	if kind != Restart.KICKOFF:
		emit("restart", t, restart_taker, {"kind": Restart.keys()[kind]})
	for k in N:
		_restart_target(k)


func _restart_target(i: int) -> void:
	var t := team[i]
	if i == restart_taker:
		tgt[i] = restart_pos - (goal_of(t) - restart_pos).normalized() * 0.5
		urg[i] = 1.0
		return
	var a := anchor[i]
	var u := to_u(t, a)
	var v := to_v(t, a)
	match restart:
		Restart.KICKOFF:
			u = minf(u, HL - 1.0)
			if i % 11 != 0:
				u = clampf(base_du[i] + 22.0, 8.0, HL - 1.5)
		Restart.CORNER:
			var s := i % 11
			if t == restart_team:
				if s in [2, 3, 9, 10, 7]:
					u = 92.0 + fmod(s * 3.7, 8.0)  # 박스 안 자리 (선수별 고정 — 틱마다 흔들리지 않게)
					v = fmod(s * 5.3, 16.0) - 8.0
			elif s != 0 and s != 10:
				u = 3.0 + fmod(s * 2.9, 9.0)
				v = fmod(s * 4.1, 18.0) - 9.0
		Restart.PENALTY:
			if i % 11 != 0 or t == restart_team:
				u = clampf(u, 20.0, 85.0) if t == restart_team else clampf(u, 15.0, 30.0)
	var p := to_world(t, u, v)
	if i % 11 == 0 and t != restart_team and restart == Restart.PENALTY:
		p = goal_of(1 - t) * 0.99
	# 상대 세트피스: 9.15m 밖
	if t != restart_team and restart != Restart.CORNER:
		var dv := p - restart_pos
		if dv.length() < 9.2:
			p = (
				restart_pos
				+ (dv.normalized() if dv.length() > 0.01 else Vector2(-dirs[t], 0)) * 9.2
			)
	p.x = clampf(p.x, -HL + 0.5, HL - 0.5)
	p.y = clampf(p.y, -HW + 0.5, HW - 0.5)
	tgt[i] = p
	urg[i] = 0.8


func _restart_logic() -> void:
	var tk := restart_taker
	if tick < restart_at or pos[tk].distance_to(restart_pos) > 1.2:
		return
	var t := restart_team
	var kind := restart
	restart = Restart.NONE
	b_pos = Vector3(restart_pos.x, BALL_R, restart_pos.y)
	match kind:
		Restart.CORNER:
			var aim := to_world(t, rng.randf_range(93.0, 100.0), rng.randf_range(-6.0, 6.0))
			_cross(tk, aim)
		Restart.THROW:
			var best := -1
			var bd := 1e9
			for k in range(t * 11 + 1, t * 11 + 11):
				var dd := pos[k].distance_to(restart_pos)
				if k != tk and dd > 3.0 and dd < bd:
					bd = dd
					best = k
			_kick_pass(tk, best, pos[best], bd > 12.0, 0.0, true)
		Restart.PENALTY:
			_gain(tk)
			_shoot(tk, 0.76, 0.0, false)
		_:
			_gain(tk)
			decide_at[tk] = tick
			_on_ball(tk)


# ---------------------------------------------------------------- 결과


func result() -> Dictionary:
	var tot: int = st.poss_ticks[0] + st.poss_ticks[1]
	var poss: float = 0.5 if tot == 0 else st.poss_ticks[0] / float(tot)
	return {
		"teams": names,
		"goals": st.goals,
		"shots": st.shots,
		"on_target": st.on_target,
		"xg": [snappedf(st.xg[0], 0.01), snappedf(st.xg[1], 0.01)],
		"possession": [snappedf(poss, 0.001), snappedf(1.0 - poss, 0.001)],
		"passes": st.passes,
		"passes_ok": st.passes_ok,
		"fwd_passes": st.fwd_passes,
		"press_wins": st.press_wins,
		"tackles": st.tackles,
		"fouls": st.fouls,
		"corners": st.corners,
		"offsides": st.offsides,
		"shape_break_s": [snappedf(st.shape_break_s[0], 0.1), snappedf(st.shape_break_s[1], 0.1)],
		"anomalies": st.anomalies,
		"ticks": tick,
		"sim_s": snappedf(tick / float(HZ), 0.01),
		"metrics": MatchMetrics.report(self),
	}


## 결정성 확인용 상태 해시
func state_hash() -> int:
	var h := hash([tick, st.goals, st.shots, st.passes])
	for i in N:
		h = hash([h, pos[i].x, pos[i].y])
	return hash([h, b_pos.x, b_pos.y, b_pos.z])
