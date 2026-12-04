extends RefCounted
## 선수 능력치·포지션·역할 정의 (docs/PLAYERS.md §3·§4가 기준). 인덱스 순서는 세이브 호환 때문에 고정, 새 값은 뒤에만.

enum Group { ATTACK, SET_PIECE, DEFENSE, MENTAL, PHYSICAL, GK }

## §3 능력치 54개 (0~53). 그룹: 공격 기술 0~11 / 세트피스 12~14 / 수비 15~21 / 정신 22~35 / 신체 36~44 / GK 45~53
const ATTRS := [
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
const ATTR_COUNT := 54
const GROUP_START := [0, 12, 15, 22, 36, 45, 54]
const PHYSIQUE := 41  # 키·체중에서 계산 (§3.7)

## §3.10 포지션 12칸. 역할의 슬롯 그룹(GK·CB·FB·WB·DM·CM·AM·W·ST)과 좌우.
const POSITIONS := [
	"GK", "CB", "FB_L", "FB_R", "WB_L", "WB_R", "DM", "CM", "AM", "W_L", "W_R", "ST"
]
const POS_SLOT := ["GK", "CB", "FB", "FB", "WB", "WB", "DM", "CM", "AM", "W", "W", "ST"]

## §4.3 역할 69개: [id, 슬롯, 이름, {능력치 id: 3 핵심 / 2 중요 / 1 보조}]
const ROLES := [
	[
		"gk",
		"GK",
		"전통 골키퍼",
		{
			"reflexes": 3,
			"handling": 3,
			"gk_positioning": 3,
			"aerial_command": 2,
			"long_kick": 2,
			"concentration": 2,
			"jumping": 2,
			"penalty_saving": 1,
			"one_on_one": 1,
			"physique": 1
		}
	],
	[
		"gk_sweeper",
		"GK",
		"스위퍼키퍼",
		{
			"gk_positioning": 3,
			"sweeping": 3,
			"one_on_one": 3,
			"reflexes": 2,
			"distribution": 2,
			"decisions": 2,
			"acceleration": 2,
			"composure": 1,
			"short_pass": 1
		}
	],
	[
		"gk_build",
		"GK",
		"빌드업 골키퍼",
		{
			"distribution": 3,
			"composure": 3,
			"reflexes": 3,
			"short_pass": 2,
			"first_touch": 2,
			"decisions": 2,
			"gk_positioning": 2,
			"vision": 1,
			"long_kick": 1,
			"weak_foot": 1
		}
	],
	[
		"cb_stopper",
		"CB",
		"스토퍼",
		{
			"standing_tackle": 3,
			"aggression": 3,
			"marking": 3,
			"heading": 2,
			"strength": 2,
			"acceleration": 2,
			"anticipation": 2,
			"bravery": 1,
			"jumping": 1
		}
	],
	[
		"cb_cover",
		"CB",
		"커버 CB",
		{
			"def_positioning": 3,
			"anticipation": 3,
			"concentration": 3,
			"top_speed": 2,
			"interception": 2,
			"marking": 2,
			"decisions": 2,
			"heading": 1,
			"acceleration": 1,
			"composure": 1
		}
	],
	[
		"cb_ball",
		"CB",
		"볼 플레잉 CB",
		{
			"short_pass": 3,
			"def_positioning": 3,
			"composure": 3,
			"long_pass": 2,
			"vision": 2,
			"interception": 2,
			"standing_tackle": 2,
			"heading": 1,
			"strength": 1,
			"through_pass": 1,
			"first_touch": 1
		}
	],
	[
		"cb_carry",
		"CB",
		"운반형 CB",
		{
			"dribbling": 3,
			"def_positioning": 3,
			"composure": 3,
			"short_pass": 2,
			"acceleration": 2,
			"first_touch": 2,
			"decisions": 2,
			"balance": 1,
			"strength": 1,
			"through_pass": 1
		}
	],
	[
		"cb_side",
		"CB",
		"사이드 CB (3백)",
		{
			"def_positioning": 3,
			"standing_tackle": 3,
			"short_pass": 3,
			"dribbling": 2,
			"acceleration": 2,
			"stamina": 2,
			"marking": 2,
			"crossing": 1,
			"work_rate": 1,
			"first_touch": 1
		}
	],
	[
		"cb_libero",
		"CB",
		"리베로",
		{
			"def_positioning": 3,
			"vision": 3,
			"composure": 3,
			"anticipation": 2,
			"short_pass": 2,
			"long_pass": 2,
			"decisions": 2,
			"dribbling": 1,
			"first_touch": 1,
			"leading": 1
		}
	],
	[
		"cb_mid",
		"CB",
		"미드필드 CB",
		{
			"short_pass": 3,
			"composure": 3,
			"def_positioning": 3,
			"first_touch": 2,
			"decisions": 2,
			"interception": 2,
			"vision": 2,
			"standing_tackle": 1,
			"teamwork": 1,
			"agility": 1
		}
	],
	[
		"cb_line",
		"CB",
		"라인 리더 CB",
		{
			"def_positioning": 3,
			"leading": 3,
			"anticipation": 3,
			"concentration": 2,
			"interception": 2,
			"decisions": 2,
			"acceleration": 2,
			"heading": 1,
			"composure": 1,
			"standing_tackle": 1
		}
	],
	[
		"cb_box",
		"CB",
		"박스 수비 CB",
		{
			"heading": 3,
			"blocking": 3,
			"concentration": 3,
			"strength": 2,
			"jumping": 2,
			"marking": 2,
			"bravery": 2,
			"def_positioning": 2,
			"physique": 1,
			"aggression": 1,
			"sliding_tackle": 1
		}
	],
	[
		"cb_man",
		"CB",
		"대인 수비 CB",
		{
			"marking": 3,
			"standing_tackle": 3,
			"acceleration": 3,
			"strength": 2,
			"aggression": 2,
			"agility": 2,
			"top_speed": 2,
			"concentration": 2,
			"anticipation": 1,
			"heading": 1
		}
	],
	[
		"fb_def",
		"FB",
		"수비형 풀백",
		{
			"marking": 3,
			"standing_tackle": 3,
			"def_positioning": 3,
			"concentration": 2,
			"acceleration": 2,
			"interception": 2,
			"discipline": 2,
			"heading": 1,
			"strength": 1
		}
	],
	[
		"fb_att",
		"FB",
		"공격형 풀백",
		{
			"crossing": 3,
			"stamina": 3,
			"acceleration": 3,
			"work_rate": 2,
			"top_speed": 2,
			"dribbling": 2,
			"off_ball": 2,
			"standing_tackle": 2,
			"def_positioning": 1,
			"teamwork": 1
		}
	],
	[
		"fb_inv",
		"FB",
		"인버티드 풀백",
		{
			"short_pass": 3,
			"decisions": 3,
			"def_positioning": 3,
			"vision": 2,
			"first_touch": 2,
			"composure": 2,
			"teamwork": 2,
			"acceleration": 1,
			"standing_tackle": 1,
			"interception": 1
		}
	],
	[
		"fb_stay",
		"FB",
		"스리백 풀백",
		{
			"def_positioning": 3,
			"standing_tackle": 3,
			"marking": 3,
			"strength": 2,
			"heading": 2,
			"concentration": 2,
			"short_pass": 2,
			"composure": 1,
			"interception": 1
		}
	],
	[
		"fb_under",
		"FB",
		"언더랩 풀백",
		{
			"off_ball": 3,
			"acceleration": 3,
			"stamina": 3,
			"short_pass": 2,
			"dribbling": 2,
			"decisions": 2,
			"work_rate": 2,
			"crossing": 1,
			"first_touch": 1,
			"teamwork": 1
		}
	],
	[
		"fb_play",
		"FB",
		"플레이메이킹 풀백",
		{
			"crossing": 3,
			"long_pass": 3,
			"vision": 3,
			"through_pass": 2,
			"stamina": 2,
			"first_touch": 2,
			"technique": 2,
			"free_kick": 1,
			"def_positioning": 1,
			"decisions": 1
		}
	],
	[
		"fb_free",
		"FB",
		"자유형 풀백",
		{
			"short_pass": 3,
			"teamwork": 3,
			"stamina": 3,
			"first_touch": 2,
			"creativity": 2,
			"off_ball": 2,
			"decisions": 2,
			"dribbling": 1,
			"def_positioning": 1,
			"work_rate": 1
		}
	],
	[
		"wb",
		"WB",
		"윙백",
		{
			"stamina": 3,
			"crossing": 3,
			"work_rate": 3,
			"acceleration": 2,
			"top_speed": 2,
			"dribbling": 2,
			"standing_tackle": 2,
			"def_positioning": 2,
			"off_ball": 1,
			"teamwork": 1
		}
	],
	[
		"wb_inv",
		"WB",
		"인버티드 윙백",
		{
			"short_pass": 3,
			"stamina": 3,
			"decisions": 3,
			"first_touch": 2,
			"work_rate": 2,
			"vision": 2,
			"def_positioning": 2,
			"acceleration": 1,
			"teamwork": 1,
			"interception": 1
		}
	],
	[
		"wb_def",
		"WB",
		"수비형 윙백",
		{
			"def_positioning": 3,
			"marking": 3,
			"stamina": 3,
			"standing_tackle": 2,
			"acceleration": 2,
			"concentration": 2,
			"work_rate": 2,
			"crossing": 1,
			"heading": 1
		}
	],
	[
		"wb_att",
		"WB",
		"공격형 윙백",
		{
			"crossing": 3,
			"acceleration": 3,
			"dribbling": 3,
			"stamina": 2,
			"top_speed": 2,
			"off_ball": 2,
			"work_rate": 2,
			"finishing": 1,
			"standing_tackle": 1,
			"first_touch": 1
		}
	],
	[
		"wb_play",
		"WB",
		"플레이메이킹 윙백",
		{
			"crossing": 3,
			"long_pass": 3,
			"vision": 3,
			"stamina": 2,
			"through_pass": 2,
			"first_touch": 2,
			"short_pass": 2,
			"technique": 1,
			"def_positioning": 1,
			"work_rate": 1
		}
	],
	[
		"dm_anchor",
		"DM",
		"앵커",
		{
			"def_positioning": 3,
			"interception": 3,
			"concentration": 3,
			"short_pass": 2,
			"anticipation": 2,
			"discipline": 2,
			"composure": 2,
			"strength": 1,
			"standing_tackle": 1,
			"decisions": 1
		}
	],
	[
		"dm_regista",
		"DM",
		"레지스타",
		{
			"vision": 3,
			"long_pass": 3,
			"decisions": 3,
			"short_pass": 2,
			"through_pass": 2,
			"first_touch": 2,
			"composure": 2,
			"creativity": 1,
			"free_kick": 1
		}
	],
	[
		"dm_drop",
		"DM",
		"내려앉는 6번",
		{
			"short_pass": 3,
			"composure": 3,
			"def_positioning": 3,
			"long_pass": 2,
			"first_touch": 2,
			"decisions": 2,
			"interception": 2,
			"teamwork": 1,
			"vision": 1
		}
	],
	[
		"dm_winner",
		"DM",
		"볼 위닝 미드",
		{
			"interception": 3,
			"standing_tackle": 3,
			"work_rate": 3,
			"aggression": 2,
			"anticipation": 2,
			"stamina": 2,
			"press_technique": 2,
			"strength": 1,
			"bravery": 1
		}
	],
	[
		"dm_halfback",
		"DM",
		"하프백",
		{
			"def_positioning": 3,
			"marking": 3,
			"anticipation": 3,
			"heading": 2,
			"standing_tackle": 2,
			"concentration": 2,
			"discipline": 2,
			"strength": 1,
			"blocking": 1,
			"short_pass": 1
		}
	],
	[
		"dm_pivot",
		"DM",
		"피보테",
		{
			"short_pass": 3,
			"decisions": 3,
			"composure": 3,
			"first_touch": 2,
			"agility": 2,
			"vision": 2,
			"def_positioning": 2,
			"anticipation": 1,
			"teamwork": 1,
			"interception": 1
		}
	],
	[
		"dm_counterpress",
		"DM",
		"역압박 6번",
		{
			"interception": 3,
			"anticipation": 3,
			"def_positioning": 3,
			"press_technique": 2,
			"acceleration": 2,
			"standing_tackle": 2,
			"composure": 2,
			"short_pass": 1,
			"concentration": 1,
			"strength": 1
		}
	],
	[
		"dm_man",
		"DM",
		"대인 추적 미드",
		{
			"marking": 3,
			"work_rate": 3,
			"stamina": 3,
			"standing_tackle": 2,
			"acceleration": 2,
			"aggression": 2,
			"concentration": 2,
			"interception": 1,
			"agility": 1
		}
	],
	[
		"dm_decoy",
		"DM",
		"미끼 6번",
		{
			"composure": 3,
			"first_touch": 3,
			"shielding": 3,
			"short_pass": 2,
			"agility": 2,
			"decisions": 2,
			"balance": 2,
			"vision": 1,
			"teamwork": 1
		}
	],
	[
		"cm_b2b",
		"CM",
		"박스투박스",
		{
			"stamina": 3,
			"work_rate": 3,
			"off_ball": 3,
			"short_pass": 2,
			"standing_tackle": 2,
			"finishing": 2,
			"determination": 2,
			"long_shot": 1,
			"interception": 1,
			"recovery": 1
		}
	],
	[
		"cm_mezzala",
		"CM",
		"메짤라",
		{
			"off_ball": 3,
			"dribbling": 3,
			"short_pass": 3,
			"work_rate": 2,
			"finishing": 2,
			"acceleration": 2,
			"teamwork": 2,
			"vision": 1,
			"long_shot": 1
		}
	],
	[
		"cm_deep",
		"CM",
		"깊은 8번",
		{
			"short_pass": 3,
			"decisions": 3,
			"composure": 3,
			"long_pass": 2,
			"def_positioning": 2,
			"first_touch": 2,
			"teamwork": 2,
			"interception": 1,
			"vision": 1
		}
	],
	[
		"cm_support",
		"CM",
		"지원 8번",
		{
			"short_pass": 3,
			"first_touch": 3,
			"teamwork": 3,
			"off_ball": 2,
			"agility": 2,
			"decisions": 2,
			"work_rate": 2,
			"composure": 1,
			"vision": 1
		}
	],
	[
		"cm_runner",
		"CM",
		"침투형 8번",
		{
			"off_ball": 3,
			"finishing": 3,
			"anticipation": 3,
			"stamina": 2,
			"acceleration": 2,
			"work_rate": 2,
			"first_touch": 2,
			"long_shot": 1,
			"composure": 1
		}
	],
	[
		"cm_roam",
		"CM",
		"로밍 플레이메이커",
		{
			"vision": 3,
			"short_pass": 3,
			"off_ball": 3,
			"creativity": 2,
			"stamina": 2,
			"first_touch": 2,
			"decisions": 2,
			"dribbling": 2,
			"work_rate": 1,
			"through_pass": 1
		}
	],
	[
		"cm_free8",
		"CM",
		"프리 8",
		{
			"through_pass": 3,
			"first_touch": 3,
			"off_ball": 3,
			"vision": 2,
			"creativity": 2,
			"finishing": 2,
			"decisions": 2,
			"long_shot": 1,
			"agility": 1,
			"composure": 1
		}
	],
	[
		"cm_cover",
		"CM",
		"측면 커버 8번",
		{
			"work_rate": 3,
			"stamina": 3,
			"def_positioning": 3,
			"teamwork": 2,
			"short_pass": 2,
			"standing_tackle": 2,
			"discipline": 2,
			"interception": 1,
			"concentration": 1
		}
	],
	[
		"cm_vertical",
		"CM",
		"수직 런너 8번",
		{
			"off_ball": 3,
			"acceleration": 3,
			"work_rate": 3,
			"stamina": 2,
			"dribbling": 2,
			"finishing": 2,
			"decisions": 2,
			"through_pass": 1,
			"top_speed": 1
		}
	],
	[
		"cm_second",
		"CM",
		"세컨드볼 미드",
		{
			"anticipation": 3,
			"aggression": 3,
			"work_rate": 3,
			"strength": 2,
			"standing_tackle": 2,
			"bravery": 2,
			"stamina": 2,
			"balance": 1,
			"short_pass": 1,
			"long_shot": 1
		}
	],
	[
		"am_10",
		"AM",
		"10번",
		{
			"through_pass": 3,
			"vision": 3,
			"first_touch": 3,
			"creativity": 2,
			"decisions": 2,
			"technique": 2,
			"shielding": 2,
			"long_shot": 1,
			"agility": 1
		}
	],
	[
		"am_trequartista",
		"AM",
		"트레콰르티스타",
		{
			"creativity": 3,
			"technique": 3,
			"through_pass": 3,
			"dribbling": 2,
			"vision": 2,
			"first_touch": 2,
			"off_ball": 2,
			"long_shot": 1,
			"agility": 1,
			"composure": 1
		}
	],
	[
		"am_shadow",
		"AM",
		"섀도 스트라이커",
		{
			"off_ball": 3,
			"finishing": 3,
			"anticipation": 3,
			"acceleration": 2,
			"first_touch": 2,
			"composure": 2,
			"dribbling": 2,
			"long_shot": 1,
			"work_rate": 1
		}
	],
	[
		"am_press",
		"AM",
		"압박형 10번",
		{
			"press_technique": 3,
			"work_rate": 3,
			"stamina": 3,
			"through_pass": 2,
			"anticipation": 2,
			"aggression": 2,
			"first_touch": 2,
			"short_pass": 1,
			"teamwork": 1,
			"decisions": 1
		}
	],
	[
		"am_transition",
		"AM",
		"전환 플레이메이커",
		{
			"through_pass": 3,
			"vision": 3,
			"decisions": 3,
			"first_touch": 2,
			"long_pass": 2,
			"composure": 2,
			"dribbling": 2,
			"technique": 1,
			"work_rate": 1,
			"agility": 1
		}
	],
	[
		"am_halfspace",
		"AM",
		"하프스페이스 10번",
		{
			"press_technique": 3,
			"through_pass": 3,
			"first_touch": 3,
			"work_rate": 2,
			"agility": 2,
			"off_ball": 2,
			"finishing": 2,
			"stamina": 1,
			"decisions": 1,
			"short_pass": 1
		}
	],
	[
		"w_trad",
		"W",
		"전통 윙어",
		{
			"crossing": 3,
			"dribbling": 3,
			"top_speed": 3,
			"acceleration": 2,
			"agility": 2,
			"stamina": 2,
			"off_ball": 2,
			"first_touch": 1,
			"technique": 1
		}
	],
	[
		"w_inv",
		"W",
		"인버티드 윙어",
		{
			"dribbling": 3,
			"acceleration": 3,
			"long_shot": 3,
			"finishing": 2,
			"first_touch": 2,
			"agility": 2,
			"technique": 2,
			"off_ball": 1,
			"creativity": 1
		}
	],
	[
		"w_inside",
		"W",
		"인사이드 포워드",
		{
			"off_ball": 3,
			"finishing": 3,
			"acceleration": 3,
			"dribbling": 2,
			"first_touch": 2,
			"composure": 2,
			"anticipation": 2,
			"top_speed": 1,
			"long_shot": 1
		}
	],
	[
		"w_wide",
		"W",
		"와이드 플레이메이커",
		{
			"vision": 3,
			"through_pass": 3,
			"first_touch": 3,
			"short_pass": 2,
			"creativity": 2,
			"decisions": 2,
			"dribbling": 2,
			"technique": 1,
			"crossing": 1,
			"agility": 1
		}
	],
	[
		"w_target",
		"W",
		"와이드 타깃",
		{
			"heading": 3,
			"strength": 3,
			"jumping": 3,
			"shielding": 2,
			"first_touch": 2,
			"physique": 2,
			"crossing": 2,
			"bravery": 1,
			"balance": 1
		}
	],
	[
		"w_def",
		"W",
		"수비형 윙어",
		{
			"work_rate": 3,
			"marking": 3,
			"stamina": 3,
			"standing_tackle": 2,
			"def_positioning": 2,
			"teamwork": 2,
			"discipline": 2,
			"crossing": 1,
			"acceleration": 1
		}
	],
	[
		"w_hold",
		"W",
		"폭 고정 윙어",
		{
			"dribbling": 3,
			"acceleration": 3,
			"agility": 3,
			"balance": 2,
			"first_touch": 2,
			"top_speed": 2,
			"discipline": 2,
			"crossing": 1,
			"finishing": 1
		}
	],
	[
		"w_sidemid",
		"W",
		"측면 미드필더",
		{
			"work_rate": 3,
			"stamina": 3,
			"teamwork": 3,
			"crossing": 2,
			"def_positioning": 2,
			"short_pass": 2,
			"press_technique": 2,
			"standing_tackle": 1,
			"acceleration": 1,
			"discipline": 1
		}
	],
	[
		"w_counter",
		"W",
		"역습 윙어",
		{
			"acceleration": 3,
			"top_speed": 3,
			"dribbling": 3,
			"stamina": 2,
			"decisions": 2,
			"finishing": 2,
			"work_rate": 2,
			"through_pass": 1,
			"recovery": 1
		}
	],
	[
		"w_approach",
		"W",
		"접근형 윙어",
		{
			"short_pass": 3,
			"first_touch": 3,
			"teamwork": 3,
			"dribbling": 2,
			"creativity": 2,
			"agility": 2,
			"off_ball": 2,
			"technique": 1,
			"decisions": 1
		}
	],
	[
		"st_target",
		"ST",
		"타깃맨",
		{
			"heading": 3,
			"strength": 3,
			"shielding": 3,
			"jumping": 2,
			"physique": 2,
			"first_touch": 2,
			"finishing": 2,
			"teamwork": 1,
			"bravery": 1
		}
	],
	[
		"st_poacher",
		"ST",
		"포처",
		{
			"finishing": 3,
			"off_ball": 3,
			"anticipation": 3,
			"composure": 2,
			"first_touch": 2,
			"acceleration": 2,
			"heading": 2,
			"weak_foot": 1,
			"agility": 1
		}
	],
	[
		"st_false9",
		"ST",
		"폴스9",
		{
			"first_touch": 3,
			"vision": 3,
			"short_pass": 3,
			"decisions": 2,
			"dribbling": 2,
			"off_ball": 2,
			"creativity": 2,
			"finishing": 1,
			"teamwork": 1
		}
	],
	[
		"st_runner",
		"ST",
		"침투형 공격수",
		{
			"off_ball": 3,
			"acceleration": 3,
			"finishing": 3,
			"top_speed": 2,
			"anticipation": 2,
			"composure": 2,
			"first_touch": 2,
			"dribbling": 1,
			"agility": 1
		}
	],
	[
		"st_press",
		"ST",
		"압박형 공격수",
		{
			"work_rate": 3,
			"press_technique": 3,
			"acceleration": 3,
			"anticipation": 2,
			"finishing": 2,
			"stamina": 2,
			"aggression": 2,
			"off_ball": 1,
			"determination": 1
		}
	],
	[
		"st_complete",
		"ST",
		"완성형 공격수",
		{
			"finishing": 3,
			"off_ball": 3,
			"first_touch": 3,
			"composure": 3,
			"dribbling": 2,
			"heading": 2,
			"short_pass": 2,
			"strength": 2,
			"acceleration": 2,
			"long_shot": 1,
			"technique": 1,
			"decisions": 1
		}
	],
	[
		"st_link",
		"ST",
		"연계형 공격수",
		{
			"first_touch": 3,
			"shielding": 3,
			"short_pass": 3,
			"strength": 2,
			"teamwork": 2,
			"decisions": 2,
			"vision": 2,
			"finishing": 1,
			"balance": 1
		}
	],
	[
		"st_press9",
		"ST",
		"압박형 폴스9",
		{
			"press_technique": 3,
			"first_touch": 3,
			"work_rate": 3,
			"vision": 2,
			"short_pass": 2,
			"off_ball": 2,
			"teamwork": 2,
			"anticipation": 1,
			"finishing": 1,
			"stamina": 1
		}
	],
	[
		"st_second",
		"ST",
		"세컨드 스트라이커",
		{
			"off_ball": 3,
			"work_rate": 3,
			"first_touch": 3,
			"finishing": 2,
			"press_technique": 2,
			"short_pass": 2,
			"teamwork": 2,
			"stamina": 1,
			"long_shot": 1,
			"anticipation": 1
		}
	],
]


## 능력치 id → 인덱스
static func attr_index(id: String) -> int:
	var i := ATTRS.find(id)
	assert(i >= 0, "unknown attribute id: " + id)
	return i


static func group_of(attr: int) -> int:
	for g in 6:
		if attr < GROUP_START[g + 1]:
			return g
	return Group.GK
