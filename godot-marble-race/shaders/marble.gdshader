shader_type spatial;

// 原创弹珠材质：unshaded 空间着色器，内置假想主光 + 高光 + 边缘光 + 程序化旋涡。
// 用途：GL Compatibility 下引擎直射光在本机不生效，弹珠仍需要可读的球面明暗与滚动感。
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec4 base_color : source_color = vec4(0.90, 0.68, 0.32, 1.0);
uniform vec4 accent_color : source_color = vec4(0.45, 0.20, 0.38, 1.0);
uniform vec4 band_color : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform float band_width = 0.0;
uniform float swirl_strength = 0.72;
uniform float gloss = 0.65;
uniform vec3 sun_dir_world = vec3(-0.48, 0.62, 0.62);

varying vec3 v_view_normal;
varying vec3 v_view_pos;

void vertex() {
    v_view_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
    v_view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec3 n = normalize(v_view_normal);
    vec3 sun_view = normalize((VIEW_MATRIX * vec4(sun_dir_world, 0.0)).xyz);
    vec3 view_dir = normalize(-v_view_pos);
    float diff = clamp(dot(n, sun_view), 0.0, 1.0);
    float rim = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), 2.5);
    float spec = pow(clamp(dot(reflect(-sun_view, n), view_dir), 0.0, 1.0), 30.0);
    float swirl = sin(UV.x * 20.0 + sin(UV.y * 9.0) * 1.9 + 0.6);
    float mask = smoothstep(-0.25, 0.75, swirl) * swirl_strength;
    vec3 col = mix(base_color.rgb, accent_color.rgb, mask);
    float band = 1.0 - smoothstep(band_width, band_width + 0.025, abs(UV.y - 0.5));
    col = mix(col, band_color.rgb, band * step(0.001, band_width));
    col *= 0.52 + 0.62 * diff;
    col += vec3(1.0, 0.93, 0.78) * spec * gloss;
    col += band_color.rgb * rim * 0.22;
    ALBEDO = col;
}
