class_name MatchSquad
extends RefCounted
## 경기 시뮬용 선수단 (임시 생성기). 능력치 id·순서는 PLAYERS.md §3 (0~53 고정).
## shortcut: 능력치를 품질값 주변 정규분포로 뽑는다, player_db(약 7,000명) 나오면 그걸로 교체.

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
