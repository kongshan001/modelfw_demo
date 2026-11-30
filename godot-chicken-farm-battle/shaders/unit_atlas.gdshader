shader_type canvas_item;

// 咯咯农场 · 逐实例图集：x=类型行，y=帧，z=受击闪白，w=保留
uniform sampler2D atlas : filter_linear;
uniform int cols = 4;
uniform int rows = 5;
uniform float flash_amount = 0.85;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	int type_i = int(v_custom.x + 0.5);
	int frame_i = int(v_custom.y + 0.5);
	vec2 cell = vec2(1.0 / float(cols), 1.0 / float(rows));
	vec2 uv = UV;
	if (uv.x < 0.002 || uv.x > 0.998 || uv.y < 0.002 || uv.y > 0.998) {
		discard;
	}
	vec2 auv = vec2(float(frame_i) * cell.x + uv.x * cell.x,
			float(type_i) * cell.y + uv.y * cell.y);
	vec4 c = texture(atlas, auv);
	if (c.a < 0.04) {
		discard;
	}
	vec3 col = mix(c.rgb, vec3(1.0), clamp(v_custom.z, 0.0, 1.0) * flash_amount);
	COLOR = vec4(col * COLOR.rgb, c.a * COLOR.a);
}
