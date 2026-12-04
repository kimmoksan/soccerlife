extends RefCounted
## 도시 정의 데이터. 도시 하나 = 정의(Dictionary) → city_gen.gd 가 배치를 만든다.
## 손으로 쓴 정의(HAND)가 있으면 그걸 쓰고, 없으면 도시 이름으로 시드를 만들어 자동 정의(_auto).
## 실제 지도를 베끼지 않는다. 그 도시의 특징(강·항구·언덕 구시가지·운하·광장)만 살려 우리 식으로 배치.
##
## 정의 키
##   name, seed, size(한 변 m), drive_left
##   avenues_x / avenues_z: 큰길 좌표. 0 은 꼭 포함(main.PLACES 가 x=0, z=0 큰길에 붙어 있다)
##   districts: [{id, rect, zone, street(작은 길 간격, 0=없음), rh(작은 길 반폭), cars(작은 길 차 통행)}]
##              앞에서부터 처음 맞는 것. 마지막은 rect 없이 기본값
##   water: [Rect2] 이 안에 중심이 있는 큰 블록은 물 / bridges: {"x": [..], "z": [..]} 물을 건너는 큰길
##   parks: [Rect2] 중심이 안에 있는 큰 블록은 통째로 공원 / plazas: [Rect2] 중심이 안에 있는 블록(작은 블록 하나)이 광장
##   landmarks: [{kind, name, pos: Vector2, size: Vector3, color}]  (kind "stadium" 은 구단 경기장)
##   speed: {avenue, street} km/h

const ZONES := {
	# w: 앞면 폭, d: 깊이, gap: 건물 사이, floors, fh: 층 높이, roof: flat|gable, store: 1층 가게 확률
	"downtown":
	{
		"w": [9.0, 14.0],
		"d": [10.0, 16.0],
		"gap": [0.0, 0.6],
		"floors": [5, 10],
		"fh": 3.2,
		"roof": "flat",
		"store": 0.9,
		"walls": ["8fb4d9", "c9ccd4", "e7d6b8", "a9c7c0", "d8a7a0", "f0efe9", "9ea8c6"]
	},
	"shop":
	{
		"w": [7.0, 11.0],
		"d": [8.0, 12.0],
		"gap": [0.0, 0.8],
		"floors": [2, 4],
		"fh": 3.2,
		"roof": "flat",
		"store": 0.85,
		"walls": ["e9dcc6", "d9c4a8", "c9d3dc", "e6cfc0", "bcc9b6", "efe5d3", "d6b9a3"]
	},
	"oldtown":
	{
		# 좁은 골목에 다닥다닥 붙은 알록달록한 집, 기와지붕
		"w": [4.5, 7.0],
		"d": [7.0, 10.0],
		"gap": [0.0, 0.0],
		"floors": [3, 5],
		"fh": 3.0,
		"roof": "gable",
		"store": 0.35,
		"walls": ["f2d16b", "e88a6a", "f5ecd7", "8cc2d6", "e9b4c4", "b9d98c", "f0a95a"]
	},
	"apartment":
	{
		"w": [14.0, 22.0],
		"d": [12.0, 16.0],
		"gap": [3.0, 6.0],
		"floors": [6, 12],
		"fh": 3.0,
		"roof": "flat",
		"store": 0.3,
		"walls": ["e8e2d6", "d5dce4", "f2e6cf", "c8d6c6", "e3cfc2"]
	},
	"house":
	{
		"w": [6.0, 8.5],
		"d": [6.0, 8.0],
		"gap": [1.5, 3.5],
		"floors": [1, 2],
		"fh": 2.8,
		"roof": "gable",
		"store": 0.0,
		"walls": ["f6ead2", "fbf6ee", "dfe9f2", "f4d9d4", "e8f0d8", "f2dfb8"]
	},
	"villa":
	{
		"w": [10.0, 14.0],
		"d": [9.0, 12.0],
		"gap": [6.0, 10.0],
		"floors": [2, 3],
		"fh": 3.0,
		"roof": "gable",
		"store": 0.0,
		"walls": ["fbf6ee", "f3ead8", "ece4d4", "e9eef2"]
	},
	"industrial":
	{
		"w": [18.0, 30.0],
		"d": [14.0, 22.0],
		"gap": [2.0, 5.0],
		"floors": [1, 2],
		"fh": 4.5,
		"roof": "flat",
		"store": 0.0,
		"walls": ["a7a9ad", "b9a48f", "8f9aa3", "c2b8a3", "9a8f84"]
	},
}

## 나라별: 좌측통행, 벌금(원), 지붕 색 경향
const COUNTRY := {
	"잉글랜드": {"drive_left": true, "fine": 1.2, "roofs": ["7a4b3a", "5a5f6a", "8a5a4a"]},
	"스페인": {"drive_left": false, "fine": 1.0, "roofs": ["c0603a", "b5543a", "d07a4a"]},
	"독일": {"drive_left": false, "fine": 1.1, "roofs": ["9a3b2a", "5a5f6a", "8a4b3a"]},
	"이탈리아": {"drive_left": false, "fine": 1.0, "roofs": ["c0603a", "c87048", "a8503a"]},
	"프랑스": {"drive_left": false, "fine": 1.0, "roofs": ["5a6478", "4f5a6b", "a8603a"]},
	"포르투갈": {"drive_left": false, "fine": 0.9, "roofs": ["c8603a", "d27a4a", "b8503a"]},
	"네덜란드": {"drive_left": false, "fine": 1.1, "roofs": ["8a3b2a", "4a4f5a", "9a5a3a"]},
	"터키": {"drive_left": false, "fine": 0.8, "roofs": ["b8503a", "c8703a", "8a4b3a"]},
}
const FINES := {
	"speeding": 100_000, "red_light": 150_000, "accident": 300_000, "pedestrian": 1_000_000
}

## 손으로 쓴 정의. 기준 도시(임시: 리스본 — 총괄 확정 전).
## shortcut: 언덕은 아직 높이 없이 구역(oldtown·좁은 길)으로만 표현, 지형 높이는 기준 도시 확정 뒤 추가
const HAND := {
	"리스본":
	{
		"name": "리스본",
		"country": "포르투갈",
		"seed": 1147,
		"size": 2600.0,
		"avenues_x": [-1100.0, -820.0, -560.0, -300.0, 0.0, 260.0, 520.0, 800.0, 1100.0],
		"avenues_z": [-1100.0, -840.0, -600.0, -380.0, -180.0, 0.0, 180.0, 420.0, 700.0],
		"districts":
		[
			# 강변 평지 격자 번화가 (구시가지 아래쪽 중심)
			{
				"id": "baixa",
				"rect": Rect2(-300, -180, 560, 420),
				"zone": "downtown",
				"street": 60.0
			},
			# 동쪽 언덕 구시가지: 아주 좁은 골목, 차 못 다님
			{
				"id": "alfama",
				"rect": Rect2(260, -380, 540, 620),
				"zone": "oldtown",
				"street": 34.0,
				"rh": 2.6,
				"cars": false
			},
			# 서쪽 언덕 구시가지: 밤 거리, 좁은 길(일방통행 느낌)
			{
				"id": "alto",
				"rect": Rect2(-560, -380, 260, 620),
				"zone": "oldtown",
				"street": 40.0,
				"rh": 3.0
			},
			# 강변 서쪽 부두·창고
			{
				"id": "docas",
				"rect": Rect2(-1300, 180, 1000, 520),
				"zone": "industrial",
				"street": 0.0
			},
			# 북쪽 신시가지 대로·아파트
			{
				"id": "novas",
				"rect": Rect2(-300, -1100, 1100, 720),
				"zone": "apartment",
				"street": 90.0
			},
			# 북동쪽 상가
			{"id": "leste", "rect": Rect2(800, -1300, 500, 1100), "zone": "shop", "street": 70.0},
			# 북서쪽 주택가
			{
				"id": "oeste",
				"rect": Rect2(-1300, -1300, 1000, 920),
				"zone": "house",
				"street": 55.0
			},
			# 동쪽 강변 상가
			{"id": "oriente", "rect": Rect2(800, -200, 500, 900), "zone": "shop", "street": 80.0},
			{"id": "default", "zone": "shop", "street": 70.0},
		],
		# 남쪽 큰 강 하구 (강폭 넓음), 서쪽 끝은 바다로 열림
		"water": [Rect2(-1300, 700, 2600, 600)],
		"bridges": {"x": [], "z": []},
		"parks": [Rect2(-300, -600, 300, 220), Rect2(-820, -840, 260, 240)],
		# 강변 대광장: 번화가 남쪽 끝
		"plazas": [Rect2(70, 500, 120, 120)],
		"landmarks":
		[
			{
				"kind": "stadium",
				"name": "북부 경기장",
				"pos": Vector2(130, -720),
				"size": Vector3(150, 28, 110),
				"color": "d94a3a"
			},
			{
				"kind": "stadium",
				"name": "동부 경기장",
				"pos": Vector2(950, -720),
				"size": Vector3(140, 26, 100),
				"color": "3aa75a"
			},
			{
				"kind": "stadium",
				"name": "서부 경기장",
				"pos": Vector2(-700, 450),
				"size": Vector3(110, 20, 80),
				"color": "3a6ad9"
			},
			{
				"kind": "cathedral",
				"name": "대성당",
				"pos": Vector2(400, 90),
				"size": Vector3(26, 30, 44),
				"color": "efe4cc"
			},
			{
				"kind": "tower",
				"name": "강변 탑",
				"pos": Vector2(-960, 560),
				"size": Vector3(14, 36, 14),
				"color": "e8dcc0"
			},
			{
				"kind": "market",
				"name": "중앙 시장",
				"pos": Vector2(-150, 300),
				"size": Vector3(60, 12, 40),
				"color": "d9a86a"
			},
		],
		"speed": {"avenue": 50, "street": 30},
	},
}


static func get_def(city: String, country := "") -> Dictionary:
	if HAND.has(city):
		return HAND[city]
	return _auto(city, country)


static func country_of(def: Dictionary) -> Dictionary:
	return COUNTRY.get(def.get("country", ""), COUNTRY["포르투갈"])


static func _auto(city: String, country: String) -> Dictionary:
	## 손으로 쓴 정의가 없는 도시: 이름 해시로 특징을 고른다. 같은 이름 → 같은 도시.
	## shortcut: 나라·도시 특징을 반영하지 못하는 랜덤 조합, 도시별 손 정의로 하나씩 교체할 것
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(city)
	var size := 2000.0 + 200.0 * rng.randi_range(0, 4)
	var half := size / 2
	var ax: Array = [0.0]
	var az: Array = [0.0]
	for arr in [ax, az]:
		for s in [-1.0, 1.0]:
			var p := 0.0
			while true:
				p += rng.randf_range(200, 320)
				if p > half - 120:
					break
				arr.append(p * s)
		arr.sort()
	var zones := ["downtown", "shop", "oldtown", "apartment", "house", "villa", "industrial"]
	var districts := [
		{"id": "center", "rect": Rect2(-280, -260, 560, 520), "zone": "downtown", "street": 60.0}
	]
	for i in 5:
		var z: String = zones[1 + rng.randi() % (zones.size() - 1)]
		var c := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		var w := rng.randf_range(400, 900)
		var d := {"id": "d%d" % i, "rect": Rect2(c.x - w / 2, c.y - w / 2, w, w), "zone": z}
		d.street = {"oldtown": 36.0, "industrial": 0.0, "villa": 90.0}.get(
			z, rng.randf_range(55, 85)
		)
		if z == "oldtown":
			d.rh = 2.8
		districts.append(d)
	districts.append(
		{"id": "default", "zone": "shop" if rng.randf() < 0.5 else "house", "street": 70.0}
	)
	var water: Array = []
	var bridges := {"x": [], "z": []}
	match rng.randi() % 3:
		0:  # 도시를 가로지르는 강 (남북 방향 큰길이 다리)
			var zr: float = az[az.size() - 2] if az.size() > 3 else 600.0
			water.append(Rect2(-half - 200, zr + 1, size + 400, 150))
			bridges.x = ax.filter(func(v): return int(v) % 2 == 0)
		1:  # 해안 (도시 한쪽이 바다)
			water.append(Rect2(-half - 200, az[az.size() - 1] + 1, size + 400, 800))
	var stadiums := []
	for i in 3:
		stadiums.append(
			{
				"kind": "stadium",
				"name": "경기장 %d" % (i + 1),
				"pos":
				Vector2(
					rng.randf_range(-half + 200, half - 200), rng.randf_range(-half + 200, -200)
				),
				"size": Vector3(130, 24, 95),
				"color":
				(
					"%02x%02x%02x"
					% [rng.randi_range(40, 220), rng.randi_range(40, 220), rng.randi_range(40, 220)]
				)
			}
		)
	return {
		"name": city,
		"country": country,
		"seed": hash(city) & 0xffff,
		"size": size,
		"avenues_x": ax,
		"avenues_z": az,
		"districts": districts,
		"water": water,
		"bridges": bridges,
		"parks":
		[Rect2(rng.randf_range(-half, half - 300), rng.randf_range(-half, half - 300), 300, 240)],
		"plazas": [],
		"landmarks":
		(
			stadiums
			+ [
				{
					"kind": "cathedral",
					"name": "성당",
					"pos": Vector2(150, -120),
					"size": Vector3(24, 28, 40),
					"color": "efe4cc"
				}
			]
		),
		"speed": {"avenue": 50, "street": 30},
	}
