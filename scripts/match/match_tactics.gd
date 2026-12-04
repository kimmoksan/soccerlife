class_name MatchTactics
extends RefCounted
## 경기 시뮬용 전술 데이터 (TACTICS.md §1.11 프리셋 · §3.1 슬롯 · §3.3 역할 일부).
## 팀 기준 좌표: du = 수비 라인에서 앞으로(m), v = 왼쪽(+)/오른쪽(−) (m).
## 역할 69개(scripts/player_roles.gd)의 능력치 가중치에서 성향(RUN·PRESS·RISK·DRIB·SHOOT)을 계산한다.
## 위치값(DU·DV_IN·STAY·FREE)은 아래 ROLES 표(38개)에서, 없는 역할은 같은 포지션 평균.

## 역할 파라미터 순서
enum { DU, DV_IN, RUN, STAY, PRESS, FREE, RISK, DRIB, SHOOT }
## du: 공 소유 시 앞으로(m) / dv_in: 안쪽으로(m, 음수 = 바깥) / run: 뒷공간 침투 / stay: 잔류(레스트 디펜스)
## press: 압박 점프 / free: 위치 탐색 반경(m) / risk·drib·shoot: 공 소유 성향 0~1
## 포메이션: 슬롯 11개 [du, v]. 0번은 GK(du 무시).
const FORMATIONS := {
	"4-3-3":
	[
		[-28, 0],
		[0, -22],
		[0, -8],
		[0, 8],
		[0, 22],
		[9, 0],
		[16, -11],
		[16, 11],
		[28, -24],
		[28, 24],
		[31, 0],
	],
	"4-4-2":
	[
		[-28, 0],
		[0, -22],
		[0, -8],
		[0, 8],
		[0, 22],
		[14, -8],
		[14, 8],
		[14, -24],
		[14, 24],
		[28, -6],
		[28, 6],
	],
	"4-2-3-1":
	[
		[-28, 0],
		[0, -22],
		[0, -8],
		[0, 8],
		[0, 22],
		[9, -7],
		[9, 7],
		[20, 0],
		[21, -23],
		[21, 23],
		[31, 0],
	],
	"3-5-2":
	[
		[-28, 0],
		[0, -13],
		[0, 0],
		[0, 13],
		[8, -27],
		[8, 27],
		[9, 0],
		[16, -11],
		[16, 11],
		[28, -6],
		[28, 6],
	],
}

const Defs := preload("res://scripts/player_roles.gd")
## 성향 파라미터 ← 그 역할 가중치에서 보는 능력치들
const TRAIT_KEYS := {
	RUN: ["off_ball", "acceleration", "top_speed"],
	PRESS: ["press_technique", "work_rate", "stamina", "aggression"],
	RISK: ["vision", "through_pass", "creativity", "long_pass"],
	DRIB: ["dribbling", "agility", "balance", "technique"],
	SHOOT: ["finishing", "long_shot", "composure"],
}
## 임시 결정: 성향 = 포지션 평균(아래 표) + TRAIT_GAIN × (가중치 점수 − 포지션 평균 점수). 포지션 안에서 역할 차이만 가중치로 정한다
const TRAIT_GAIN := 0.8

## 기준 표: 위치값 + 포지션별 성향 수준. 성향 칸은 포지션 평균 계산에만 쓰고, 실제 값은 role_p(가중치에서 계산).
const ROLES := {
	"gk": [0, 0, 0.0, 1.0, 0.0, 0, 0.2, 0.0, 0.0],
	"gk_sweeper": [0, 0, 1.0, 1.0, 0.0, 0, 0.3, 0.0, 0.0],
	"gk_build": [0, 0, 0.5, 1.0, 0.0, 0, 0.5, 0.0, 0.0],
	"cb_stopper": [0, 0, 0.0, 0.9, 0.6, 3, 0.3, 0.1, 0.0],
	"cb_cover": [-3, 0, 0.0, 1.0, 0.2, 3, 0.2, 0.05, 0.0],
	"cb_ball": [2, 0, 0.0, 0.9, 0.3, 4, 0.6, 0.3, 0.0],
	"cb_box": [-4, 0, 0.0, 1.0, 0.3, 2, 0.1, 0.0, 0.0],
	"cb_side": [6, -2, 0.0, 0.6, 0.4, 5, 0.4, 0.4, 0.0],
	"fb_def": [4, 0, 0.0, 0.9, 0.4, 4, 0.2, 0.1, 0.0],
	"fb_att": [30, -4, 0.2, 0.2, 0.4, 6, 0.4, 0.4, 0.05],
	"fb_play": [18, -2, 0.1, 0.4, 0.4, 6, 0.7, 0.3, 0.05],
	"fb_inv": [12, 14, 0.0, 0.7, 0.4, 4, 0.4, 0.2, 0.02],
	"fb_stay": [0, 4, 0.0, 1.0, 0.3, 3, 0.2, 0.1, 0.0],
	"wb_att": [34, -4, 0.4, 0.1, 0.4, 6, 0.4, 0.5, 0.1],
	"wb_play": [22, -4, 0.1, 0.3, 0.4, 6, 0.6, 0.3, 0.05],
	"dm_anchor": [0, 0, 0.0, 0.9, 0.4, 4, 0.3, 0.1, 0.02],
	"dm_pivot": [4, 0, 0.0, 0.8, 0.4, 5, 0.4, 0.2, 0.03],
	"dm_winner": [2, 0, 0.0, 0.6, 0.9, 6, 0.3, 0.2, 0.03],
	"dm_regista": [2, 0, 0.0, 0.8, 0.3, 6, 0.7, 0.2, 0.05],
	"cm_b2b": [14, 0, 0.3, 0.3, 0.7, 8, 0.4, 0.4, 0.15],
	"cm_deep": [2, 0, 0.0, 0.7, 0.5, 5, 0.5, 0.2, 0.05],
	"cm_free8": [16, -2, 0.3, 0.2, 0.6, 8, 0.6, 0.4, 0.2],
	"cm_cover": [6, -6, 0.0, 0.6, 0.7, 6, 0.3, 0.2, 0.05],
	"cm_mezzala": [16, -8, 0.4, 0.2, 0.5, 8, 0.5, 0.5, 0.2],
	"cm_second": [6, 0, 0.0, 0.5, 0.6, 8, 0.3, 0.3, 0.1],
	"am_transition": [6, 0, 0.2, 0.3, 0.3, 8, 0.8, 0.4, 0.2],
	"w_trad": [6, -4, 0.2, 0.1, 0.4, 6, 0.4, 0.6, 0.15],
	"w_wide": [8, -6, 0.2, 0.0, 0.5, 5, 0.4, 0.7, 0.2],
	"w_inside": [8, 12, 0.6, 0.0, 0.7, 8, 0.4, 0.5, 0.4],
	"w_sidemid": [4, 2, 0.1, 0.3, 0.5, 6, 0.4, 0.3, 0.1],
	"w_counter": [6, 0, 0.6, 0.0, 0.3, 8, 0.4, 0.8, 0.3],
	"w_def": [0, 0, 0.0, 0.5, 0.5, 5, 0.3, 0.3, 0.1],
	"w_target": [6, -2, 0.0, 0.1, 0.4, 5, 0.3, 0.2, 0.2],
	"st_complete": [0, 0, 0.4, 0.0, 0.6, 8, 0.4, 0.4, 0.6],
	"st_runner": [0, 0, 1.0, 0.0, 0.5, 8, 0.3, 0.4, 0.7],
	"st_second": [-6, 0, 0.3, 0.0, 0.7, 9, 0.5, 0.4, 0.5],
	"st_false9": [-10, 0, 0.1, 0.0, 0.9, 10, 0.6, 0.5, 0.4],
	"st_link": [-4, 0, 0.1, 0.0, 0.5, 8, 0.5, 0.3, 0.5],
	"st_target": [2, 0, 0.0, 0.0, 0.4, 5, 0.3, 0.2, 0.6],
}

## 쉬운 프리셋 (TACTICS §1.11). axes = [소유, 압박, 수비(존0~대인100), 구조(포지셔널0~관계100)]
const PRESETS := {
	"possession_433":
	{
		"formation": "4-3-3",
		"axes": [90, 80, 20, 10],
		"roles":
		[
			"gk_build",
			"fb_inv",
			"cb_ball",
			"cb_cover",
			"fb_stay",
			"dm_pivot",
			"cm_free8",
			"cm_free8",
			"w_wide",
			"w_wide",
			"st_complete",
		],
	},
	"press_433":
	{
		"formation": "4-3-3",
		"axes": [55, 95, 30, 35],
		"roles":
		[
			"gk_sweeper",
			"fb_play",
			"cb_ball",
			"cb_cover",
			"fb_att",
			"dm_anchor",
			"cm_cover",
			"cm_b2b",
			"w_inside",
			"w_inside",
			"st_false9",
		],
	},
	"balanced_442":
	{
		"formation": "4-4-2",
		"axes": [50, 75, 5, 20],
		"roles":
		[
			"gk",
			"fb_def",
			"cb_stopper",
			"cb_cover",
			"fb_att",
			"cm_b2b",
			"cm_deep",
			"w_trad",
			"w_sidemid",
			"st_second",
			"st_complete",
		],
	},
	"lowblock_4231":
	{
		"formation": "4-2-3-1",
		"axes": [35, 20, 35, 25],
		"roles":
		[
			"gk",
			"fb_def",
			"cb_box",
			"cb_cover",
			"fb_def",
			"dm_anchor",
			"dm_winner",
			"am_transition",
			"w_counter",
			"w_def",
			"st_link",
		],
	},
	"counter_442":
	{
		"formation": "4-4-2",
		"axes": [20, 30, 15, 30],
		"roles":
		[
			"gk",
			"fb_def",
			"cb_stopper",
			"cb_box",
			"fb_def",
			"cm_b2b",
			"cm_deep",
			"w_counter",
			"w_sidemid",
			"st_runner",
			"st_second",
		],
	},
	"wingback_352":
	{
		"formation": "3-5-2",
		"axes": [55, 55, 40, 20],
		"roles":
		[
			"gk_sweeper",
			"cb_stopper",
			"cb_ball",
			"cb_side",
			"wb_att",
			"wb_play",
			"dm_regista",
			"cm_b2b",
			"cm_mezzala",
			"st_link",
			"st_runner",
		],
	},
	"direct_442":
	{
		"formation": "4-4-2",
		"axes": [10, 50, 15, 20],
		"roles":
		[
			"gk",
			"fb_def",
			"cb_stopper",
			"cb_box",
			"fb_def",
			"cm_second",
			"cm_b2b",
			"w_sidemid",
			"w_target",
			"st_target",
			"st_second",
		],
	},
}


## 역할 id → 파라미터 9개 (69개 전부). 스크립트 로드 때 만든다(스레드 경쟁 방지)
static var role_p := _derive_roles()


## 프리셋 이름 → 시뮬 입력. axes_override가 있으면 4축만 바꾼다(매트릭스 실험용).
static func build(preset: String, axes_override: Array = []) -> Dictionary:
	assert(PRESETS.has(preset), "모르는 프리셋: " + preset)
	var p: Dictionary = PRESETS[preset]
	var slots: Array = FORMATIONS[p.formation]
	var roles: Array = []
	for r in p.roles:
		assert(role_p.has(r), "모르는 역할: " + r)
		roles.append(role_p[r])
	var axes: Array = axes_override if axes_override.size() == 4 else p.axes
	return {
		"name": preset,
		"slots": slots,
		"role_ids": p.roles,
		"roles": roles,
		"axes": axes.map(func(x): return x / 100.0),
	}


static func _trait_score(w: Dictionary, keys: Array) -> float:
	var sum := 0.0
	for k in keys:
		sum += w.get(k, 0)
	return sum / (3.0 * keys.size())


static func _derive_roles() -> Dictionary:
	# 포지션(slot)별: 기준 표 역할들의 파라미터 평균, 가중치 점수 평균
	var slot_p := {}
	var slot_f := {}
	var slot_n := {}
	for d in Defs.ROLES:
		if not ROLES.has(d[0]):
			continue
		var sl: String = d[1]
		if not slot_n.has(sl):
			slot_p[sl] = PackedFloat32Array()
			slot_p[sl].resize(9)
			slot_f[sl] = {}
			slot_n[sl] = 0
		slot_n[sl] += 1
		for k in 9:
			slot_p[sl][k] += ROLES[d[0]][k]
		for t in TRAIT_KEYS:
			slot_f[sl][t] = slot_f[sl].get(t, 0.0) + _trait_score(d[3], TRAIT_KEYS[t])
	var out := {}
	for d in Defs.ROLES:
		var sl: String = d[1]
		var n: float = slot_n[sl]
		var p: Array = []
		for k in 9:
			p.append(ROLES[d[0]][k] if ROLES.has(d[0]) else slot_p[sl][k] / n)
		if sl != "GK":  # GK는 표 값 그대로 (RUN = 스위핑 범위)
			for t in TRAIT_KEYS:
				var dev: float = _trait_score(d[3], TRAIT_KEYS[t]) - slot_f[sl][t] / n
				p[t] = clampf(slot_p[sl][t] / n + TRAIT_GAIN * dev, 0.0, 1.0)
		out[d[0]] = p
	return out
