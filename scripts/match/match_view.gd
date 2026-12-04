extends Node3D
## 경기 3D 관전 (최소): 캡슐 22개 + 공, 시뮬 틱 사이 보간만. 디버그 오버레이는 godot_debug_draw_3d.
## 키: 1 영향 맵 / 2 목표 위치 / 3 패스 후보 / Space 일시정지 / +,- 배속
## 실행 인자 (-- 뒤): --a=프리셋 --b=프리셋 --seed=N --skip=초(빨리감기) --capture --out=경로.png
## 캡처: godot --path . --position -10000,-10000 res://scenes/match_view.tscn -- --skip=120 --capture

const COLORS := [Color(0.85, 0.2, 0.2), Color(0.2, 0.4, 0.9)]

var sim: MatchSim
var acc := 0.0
var speed := 1.0
var paused := false
var show_map := true
var show_tgt := true
var show_pass := true
var bodies: Array[MeshInstance3D] = []
var ball: MeshInstance3D


func _ready() -> void:
	var opt := {"a": "balanced_442", "b": "possession_433", "seed": "1", "skip": "0"}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() == 2 else "1"
	var sq := MatchSquad.make(20261204, 65.0)
	sim = MatchSim.new(MatchTactics.build(opt.a), MatchTactics.build(opt.b), sq, sq, int(opt.seed))
	for k in int(float(opt.skip) * MatchSim.HZ):
		sim.step()
	sim.keep_prev = true
	sim.debug = true
	sim.step()
	_build_scene()
	if opt.has("capture"):
		_capture(opt.get("out", "user://match_view.png"))


func _build_scene() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.7, 0.85)
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MatchSim.HL * 2 + 6, MatchSim.HW * 2 + 6)
	pitch.mesh = pm
	pitch.material_override = _mat(Color(0.22, 0.5, 0.22))
	add_child(pitch)
	for t in 2:
		for s in 11:
			var m := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.35
			cm.height = 1.8
			m.mesh = cm
			var c: Color = COLORS[t]
			m.material_override = _mat(c.darkened(0.4) if s == 0 else c)
			add_child(m)
			bodies.append(m)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = MatchSim.BALL_R * 2.0  # 보기 좋게 두 배
	sm.height = sm.radius * 2.0
	ball.mesh = sm
	ball.material_override = _mat(Color.WHITE)
	add_child(ball)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 55, 62)
	cam.fov = 55
	add_child(cam)
	cam.look_at(Vector3(0, 0, 4))


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _process(delta: float) -> void:
	if not paused and not sim.finished:
		acc += delta * speed
		while acc >= MatchSim.DT:
			sim.step()
			acc -= MatchSim.DT
	var al := acc / MatchSim.DT
	for i in MatchSim.N:
		var p := sim.prev_pos[i].lerp(sim.pos[i], al)
		bodies[i].position = Vector3(p.x, 0.9, p.y)
	ball.position = sim.b_prev.lerp(sim.b_pos, al) + Vector3(0, MatchSim.BALL_R, 0)
	_draw_debug()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_1:
				show_map = not show_map
			KEY_2:
				show_tgt = not show_tgt
			KEY_3:
				show_pass = not show_pass
			KEY_SPACE:
				paused = not paused
			KEY_EQUAL, KEY_KP_ADD:
				speed = minf(speed * 2.0, 16.0)
			KEY_MINUS, KEY_KP_SUBTRACT:
				speed = maxf(speed / 2.0, 0.25)


func _draw_debug() -> void:
	var t := sim.poss_team
	if show_map:
		# 공 가진 팀 기준 공간 소유: 빨강(상대) ~ 초록(우리), 공 주변 40m만
		var b := sim.ball2()
		for c in MatchInfluence.GX * MatchInfluence.GY:
			var p := sim.map.cell_center(c)
			if p.distance_squared_to(b) > 1600.0:
				continue
			var v := sim.map.control(t, p)
			if absf(v) < 0.15:
				continue
			var col := Color(0.1, 0.9, 0.2, 0.5) if v > 0 else Color(0.9, 0.1, 0.1, 0.5)
			DebugDraw3D.draw_square(Vector3(p.x, 0.05, p.y), 1.6 * absf(v), col)
	if show_tgt:
		for i in MatchSim.N:
			var a := sim.pos[i]
			var g := sim.tgt[i]
			DebugDraw3D.draw_line(
				Vector3(a.x, 0.1, a.y), Vector3(g.x, 0.1, g.y), COLORS[sim.team[i]].lightened(0.4)
			)
	if show_pass and sim.owner >= 0:
		var o := sim.pos[sim.owner]
		var best := -1e9
		for c in sim.dbg_cands:
			best = maxf(best, c[1])
		for c in sim.dbg_cands:
			var q: Vector2 = c[0]
			var col := Color.YELLOW if c[1] == best else Color(1, 1, 1, 0.35)
			DebugDraw3D.draw_arrow(Vector3(o.x, 0.3, o.y), Vector3(q.x, 0.3, q.y), col, 0.5)
	DebugDraw2D.set_text(
		"score", "%d - %d  (%.1f')" % [sim.st.goals[0], sim.st.goals[1], sim.minute()]
	)
	DebugDraw2D.set_text(
		"phase",
		"%s / %s" % [MatchSim.Phase.keys()[sim.phase[0]], MatchSim.Phase.keys()[sim.phase[1]]]
	)


func _capture(out: String) -> void:
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	print("캡처: ", ProjectSettings.globalize_path(out))
	get_tree().quit()
