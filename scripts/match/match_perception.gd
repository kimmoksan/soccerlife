class_name MatchPerception
extends RefCounted
## 인지 모델 (TACTICS §8.2): 몸 방향 + 시야 원뿔(±60° 선명, ±100° 흐릿, 그 밖은 안 보임) + 스캔.
## 시야 밖 상대는 스캔 때만 갱신, 그 사이엔 마지막 본 위치 + 속도로 추정. 반경 25m 안 상대만.
## 상태: s.perc_pos/perc_vel/perc_tick (관찰자 i × 대상 k = i*22+k), s.facing, s.scan_at.

const R2 := 625.0  # 25m
const COS_CLEAR := 0.5  # cos 60°
const COS_BLUR := -0.17  # cos 100°


## 선수 두뇌 틱마다: 몸 방향 정하고, 보이는 상대 갱신
static func update(s: MatchSim, i: int) -> void:
	var t := s.team[i]
	var p := s.pos[i]
	var b := s.ball2()
	var to_b := (b - p).normalized()
	var f := to_b
	var mk: int = s.mark_of[i]
	if mk >= 0:
		# 수비수 자세: 공과 마크 대상을 같이 보려고 반쯤 연다
		var to_m := (s.pos[mk] - p).normalized()
		var strict: float = s.axes[t][2] * 0.5 + s.a_mark[i] * 0.5
		f = (to_b * (1.0 - strict * 0.6) + to_m * (0.4 + strict * 0.6)).normalized()
	elif s.vel[i].length_squared() > 4.0 and s.owner != i:
		f = (s.vel[i].normalized() + to_b).normalized()
	if f == Vector2.ZERO:
		f = Vector2(s.dirs[t], 0)
	s.facing[i] = f
	if s.poss_team == t:
		# shortcut: 상대 인지는 수비할 때만 쓴다(마크·인계). 공격 쪽은 실제 위치를 본다고 친다. 공격 반응(§8.4)에 인지가 필요해지면 다시 켠다
		return
	var scan := s.tick >= s.scan_at[i]
	if scan:
		var iv := lerpf(2.0, 0.6, s.a_scan[i])
		iv *= 1.0 + 0.5 * (1.0 - s.energy[i])  # 지치면 덜 둘러본다
		if p.distance_squared_to(b) > 900.0:
			iv *= 1.4  # 공이 멀면 덜 자주
		s.scan_at[i] = s.tick + int(iv * MatchSim.HZ)
	elif (s.tick / MatchSim.BRAIN_EVERY + i) % 2 == 1:
		# shortcut: 시야 갱신은 5Hz(두뇌 두 번에 한 번) — 0.2초면 반응 지연 안쪽. 판정 정밀도 문제 나오면 10Hz로
		return
	var o := 1 - t
	var base := i * MatchSim.N
	var ps := s.pos
	var vs := s.vel
	for k in range(o * 11, o * 11 + 11):
		var q := ps[k]
		var dv := q - p
		var d2 := dv.length_squared()
		if d2 > R2 and not scan:
			continue
		var c := f.dot(dv / sqrt(maxf(d2, 0.0001)))
		if c >= COS_CLEAR or scan:
			s.perc_pos[base + k] = q
		elif c >= COS_BLUR:
			s.perc_pos[base + k] = q + Vector2(s.rng.randfn(0.0, 1.2), s.rng.randfn(0.0, 1.2))
		else:
			continue
		s.perc_vel[base + k] = vs[k]
		s.perc_tick[base + k] = s.tick


## i가 생각하는 k의 위치 (마지막 본 위치 + 속도 × 경과, 최대 2초)
static func perceived(s: MatchSim, i: int, k: int) -> Vector2:
	var j := i * MatchSim.N + k
	var age := minf((s.tick - s.perc_tick[j]) / float(MatchSim.HZ), 2.0)
	return s.perc_pos[j] + s.perc_vel[j] * age


## 최근 0.5초 안에 봤나
static func sees(s: MatchSim, i: int, k: int) -> bool:
	return s.tick - s.perc_tick[i * MatchSim.N + k] < MatchSim.HZ / 2


## 점 p가 선수 i의 시야 원뿔(흐릿 포함) 밖인가 — 공격수의 블라인드사이드 읽기용
static func blind_to(s: MatchSim, i: int, p: Vector2) -> bool:
	var dv := (p - s.pos[i]).normalized()
	return s.facing[i].dot(dv) < COS_BLUR
