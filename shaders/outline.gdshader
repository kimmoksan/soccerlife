shader_type spatial;
// 뒤집힌 껍데기 방식 외곽선
render_mode unshaded, cull_front;
uniform vec4 outline_color : source_color = vec4(0.12, 0.12, 0.18, 1.0);
uniform float thickness = 0.12;
uniform bool box = false;        // 늘린 박스(MultiMesh 건물): 면마다 월드 기준 같은 두께
uniform bool use_color = false;  // 인스턴스 색을 어둡게 해서 외곽선 색으로 (SD 스타일)

void vertex() {
	// shortcut: 원점 중심 볼록 도형용(박스 모서리 틈 방지), Tripo 모델 들어오면 NORMAL 기반으로 바꿀 것
	if (box) {
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += sign(VERTEX) * thickness / vec3(length(m[0]), length(m[1]), length(m[2]));
	} else {
		VERTEX += normalize(VERTEX) * thickness;
	}
}

void fragment() {
	ALBEDO = use_color ? COLOR.rgb * 0.4 : outline_color.rgb;
}
