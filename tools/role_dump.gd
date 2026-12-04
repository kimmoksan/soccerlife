extends SceneTree
## 역할 69개 파라미터 출력 (헤드리스). tools/run_godot.ps1 --headless --path . -s tools/role_dump.gd


func _initialize() -> void:
	for r in MatchTactics.role_p:
		var p: Array = MatchTactics.role_p[r]
		print("%-16s %s" % [r, " ".join(p.map(func(x): return "%.2f" % x))])
	quit()
