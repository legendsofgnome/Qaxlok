// The village ground, cel-shaded like everything else but painted by world position:
// grass gets two scales of brushy light-and-dark patches, and path tiles (vertex alpha) turn into
// laid stones with a ragged edge where they meet the grass.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform sampler2D brush : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D stones : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D stones_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 grass_dark : source_color = vec3(0.36, 0.58, 0.25);
uniform vec3 grass_light : source_color = vec3(0.62, 0.78, 0.36);
uniform vec3 path_tint : source_color = vec3(1.0, 0.93, 0.8);
uniform float shadow_floor = 0.42;
uniform float band_softness = 0.16;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = texture(clouds, p * 0.035).r;
	float mid = texture(brush, p * 0.16 + vec2(big * 0.3)).r;
	float fine = texture(brush, p * 0.7).r;
	vec3 base = COLOR.rgb;
	// brushy patches: lighten and darken the tile colour, and tilt it toward the two grass greens
	float v = big * 0.5 + mid * 0.35 + fine * 0.15;
	vec3 g = base * mix(0.78, 1.18, v);
	g = mix(g, mix(grass_dark, grass_light, v), 0.25);
	// path: laid stones, with a ragged edge broken up by the brush texture
	float edge = smoothstep(0.35, 0.65, COLOR.a + (mid - 0.5) * 0.5);
	vec3 st = texture(stones, p * 0.45).rgb * path_tint;
	vec3 c = mix(g, mix(base, st, 0.75), edge);
	ALBEDO = c;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(stones_n, p * 0.45).rgb, edge);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, band_softness, ndl) * 0.55 + smoothstep(0.38, 0.38 + band_softness, ndl) * 0.45;
	lit = mix(shadow_floor * 0.35, 1.0, lit * ATTENUATION);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
