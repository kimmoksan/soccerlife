class_name MatchSquad
extends RefCounted
## 경기 시뮬용 선수단 (임시 생성기). 능력치 id·순서는 PLAYERS.md §3 (0~53 고정).
## make = 임시 생성기(실험실 거울 경기용, 품질값 주변 정규분포). 실제 구단은 from_db로 player_db에서 뽑는다.

const ATTR_IDS: Array[String] = [
	"first_touch",
	"short_pass",
	"long_pass",
	"through_pass",
	"crossing",
	"dribbling",
	"shielding",
	"finishing",
	"long_shot",
	"heading",
	"technique",
	"weak_foot",
	"free_kick",
	"corner",
	"penalty",
	"marking",
	"interception",
	"standing_tackle",
	"sliding_tackle",
	"blocking",
	"def_positioning",
	"press_technique",
	"vision",
	"decisions",
	"anticipation",
	"off_ball",
	"creativity",
	"concentration",
	"composure",
	"determination",
	"bravery",
	"teamwork",
	"work_rate",
	"discipline",
	"aggression",
	"leading",
	"acceleration",
	"top_speed",
	"agility",
	"balance",
	"strength",
	"physique",
	"jumping",
	"stamina",
	"recovery",
	"reflexes",
	"handling",
	"one_on_one",
	"aerial_command",
	"gk_positioning",
	"sweeping",
	"penalty_saving",
	"distribution",
	"long_kick",
]
const GK_FIRST := 45  # 45~53 = 골키퍼 능력치

static var _idx := _make_idx()  # 스크립트 로드 때 한 번 (스레드 경합 없음)


static func _make_idx() -> Dictionary:
	var d := {}
	for k in ATTR_IDS.size():
		d[ATTR_IDS[k]] = k
	return d


static func idx(id: String) -> int:
	var i: int = _idx.get(id, -1)
	assert(i >= 0, "모르는 능력치 id: " + id)
	return i


## 11명(0번 GK) 능력치 배열. 같은 seed·quality면 같은 선수단.
static func make(seed: int, quality: float, spread := 7.0) -> Array[PackedByteArray]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array[PackedByteArray] = []
	for s in 11:
		var a := PackedByteArray()
		a.resize(ATTR_IDS.size())
		for k in ATTR_IDS.size():
			var q := quality
			if k >= GK_FIRST:
				q = quality if s == 0 else 20.0
			elif s == 0 and k < 22:
				q = quality - 25.0  # 골키퍼의 필드 기술은 낮게
			a[k] = clampi(roundi(rng.randfn(q, spread)), 1, 99)
		out.append(a)
	return out


## player_db 구단 c의 1군에서 전술 tac(MatchTactics.build 결과) 슬롯 순서대로 선발 11명 능력치.
## 슬롯마다 남은 선수 중 그 역할 적합도(role_fit)가 가장 높은 선수. 1차는 그 포지션 숙련 60 이상만.
## shortcut: 슬롯 순서대로 욕심쟁이 선택(전체 최적 배정 아님), 감독 AI 선발 나오면 그걸로.
static func from_db(db, c: int, tac: Dictionary) -> Array[PackedByteArray]:
	var defs: Array = db.Defs.ROLES
	var pool: PackedInt32Array = db.first_team[c]
	var used := {}
	var out: Array[PackedByteArray] = []
	for s in 11:
		var r := -1
		for k in defs.size():
			if defs[k][0] == tac.role_ids[s]:
				r = k
				break
		var grp: String = defs[r][1]
		var pos: int = db.Defs.POS_SLOT.find(grp)
		if grp in ["FB", "WB", "W"] and tac.slots[s][1] < 0:
			pos += 1  # _L 다음 칸이 _R (v 음수 = 오른쪽)
		var best := -1
		var best_f := -1.0
		for pass_i in 2:
			for i in pool:
				if used.has(i) or (pass_i == 0 and db.pos_skill[i * db.NP + pos] < 60):
					continue
				var f: float = db.role_fit(i, r, pos)
				if f > best_f:
					best_f = f
					best = i
			if best >= 0:
				break
		used[best] = true
		out.append(db.attrs.slice(best * ATTR_IDS.size(), (best + 1) * ATTR_IDS.size()))
	return out
