shader_type spatial;
// 코믹 스타일 화면 외곽선: 깊이·노멀 차이로 잉크 선을 그린다. 카메라 앞 전체화면 사각형에 씌움.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform float thickness = 2.0;
uniform vec4 ink : source_color = vec4(0.07, 0.05, 0.08, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = thickness / VIEWPORT_SIZE;
	float d = lin_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 n = texture(normal_tex, SCREEN_UV).xyz * 2.0 - 1.0;
	vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	float inv[4];
	float edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 uv = clamp(SCREEN_UV + offs[i], vec2(0.0), vec2(1.0));
		inv[i] = 1.0 / lin_depth(uv, INV_PROJECTION_MATRIX);
		vec3 nn = texture(normal_tex, uv).xyz * 2.0 - 1.0;
		edge = max(edge, step(0.6, 1.0 - dot(n, nn)));
	}
	// 평면은 화면에서 1/깊이가 직선으로 변하므로 2차 차분이 0. 비스듬한 먼 땅에는 선이 안 생긴다.
	float c = 1.0 / d;
	float lap = abs(inv[0] + inv[1] - 2.0 * c) + abs(inv[2] + inv[3] - 2.0 * c);
	edge = max(edge, step(0.08 * c, lap));
	ALBEDO = ink.rgb;
	ALPHA = edge * ink.a * (1.0 - smoothstep(40.0, 90.0, d));  // 원경은 선을 흐리게
}
