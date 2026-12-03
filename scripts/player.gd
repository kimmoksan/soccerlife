extends CharacterBody3D
## 3인칭: 카메라가 보는 방향 기준 WASD 이동, Shift 달리기

const SPEED := 5.0
var cam_yaw := 0.0  # main.gd 가 매 프레임 카메라 방향을 넣어준다


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw)
	var speed := SPEED * (1.7 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= 30.0 * delta
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 12.0 * delta)
	move_and_slide()
