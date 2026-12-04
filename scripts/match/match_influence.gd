class_name MatchInfluence
extends RefCounted
## 영향 맵 (TACTICS §4.2): 2m 칸 53×34. 팀별 "먼저 닿는 정도" 밀도.
## 피치 컨트롤(Spearman) 단순화 — 선수 위치를 속도 방향으로 0.6초 앞당겨 원뿔 커널로 뿌린다.
## shortcut: 도달 시간 대신 거리 커널, 무거워지면 GDExtension으로.

const CELL := 2.0
const GX := 53
const GY := 34
const KR := 3  # 커널 반경(칸) = 6m
const LEAD := 0.6

var dens := PackedFloat32Array()  # [팀0 칸들..., 팀1 칸들...] (값 타입이라 한 배열로)
var _kernel := PackedFloat32Array()


func _init() -> void:
	dens.resize(GX * GY * 2)
	var w := KR * 2 + 1
	_kernel.resize(w * w)
	for dy in range(-KR, KR + 1):
		for dx in range(-KR, KR + 1):
			var d := sqrt(dx * dx + dy * dy)
			_kernel[(dy + KR) * w + dx + KR] = maxf(0.0, 1.0 - d / (KR + 0.5))


func update(pos: PackedVector2Array, vel: PackedVector2Array, team: PackedInt32Array) -> void:
	dens.fill(0.0)
	var w := KR * 2 + 1
	for i in pos.size():
		var p := pos[i] + vel[i] * LEAD
		var cx := int((p.x + 52.5) / CELL)
		var cy := int((p.y + 34.0) / CELL)
		var base := team[i] * GX * GY
		for dy in range(-KR, KR + 1):
			var y := cy + dy
			if y < 0 or y >= GY:
				continue
			var row := base + y * GX
			var krow := (dy + KR) * w + KR
			var koff := krow - cx
			for x in range(maxi(0, cx - KR), mini(GX - 1, cx + KR) + 1):
				dens[row + x] += _kernel[koff + x]


func cell(p: Vector2) -> int:
	var cx := clampi(int((p.x + 52.5) / CELL), 0, GX - 1)
	var cy := clampi(int((p.y + 34.0) / CELL), 0, GY - 1)
	return cy * GX + cx


## 팀 t의 공간 소유 −1..1
func control(t: int, p: Vector2) -> float:
	var c := cell(p)
	var a := dens[t * GX * GY + c]
	var b := dens[(1 - t) * GX * GY + c]
	return (a - b) / (a + b + 0.3)


func density(t: int, p: Vector2) -> float:
	return dens[t * GX * GY + cell(p)]


func cell_center(c: int) -> Vector2:
	return Vector2((c % GX + 0.5) * CELL - 52.5, (c / GX + 0.5) * CELL - 34.0)
