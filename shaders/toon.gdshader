// Flat painted cel shading: one flat colour per surface (optionally times the
// mesh's vertex colours, e.g. vertex paint from Nomad Sculpt, or a pack model's
// painted texture), lit in two soft bands, with a gentle rim light. No bumps.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform bool use_texture = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform bool use_normal_map = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength = 1.0;
uniform bool triplanar = false;          // paint by world position (walls, ground pieces): no UVs needed
uniform float tri_scale = 0.5;           // texture repeats per metre
uniform float alpha_cut = 0.0;          // > 0: cut out pixels below this alpha (leaves, vines)
uniform float tex_flatten : hint_range(0.0, 1.0) = 0.08;   // pulls painted detail toward its average, for a flatter cel look
uniform float band_softness : hint_range(0.01, 0.5) = 0.16;
uniform float shadow_floor : hint_range(0.0, 1.0) = 0.42;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.12;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 tri_uv() {
	vec3 a = abs(wnrm);
	if (a.y >= a.x && a.y >= a.z) return wpos.xz * tri_scale;
	if (a.x >= a.z) return vec2(wpos.z, -wpos.y) * tri_scale;
	return vec2(wpos.x, -wpos.y) * tri_scale;
}

void fragment() {
	vec3 c = albedo.rgb;
	if (use_vertex_color) {
		c *= COLOR.rgb;
	}
	if (use_texture) {
		vec2 uv = triplanar ? tri_uv() : UV;
		vec4 t = texture(albedo_tex, uv);
		vec3 avg = textureLod(albedo_tex, uv, 6.0).rgb;
		if (use_normal_map) {
			NORMAL_MAP = texture(normal_tex, uv).rgb;
			NORMAL_MAP_DEPTH = normal_strength;
		}
		c *= mix(t.rgb, avg, tex_flatten);
		if (alpha_cut > 0.0) {
			ALPHA = t.a;
			ALPHA_SCISSOR_THRESHOLD = alpha_cut;
		}
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = emission_color.rgb + rim_color.rgb * c * rim_amount * smoothstep(0.55, 0.85, fres);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, band_softness, ndl) * 0.55 + smoothstep(0.38, 0.38 + band_softness, ndl) * 0.45;
	lit = mix(shadow_floor * 0.35, 1.0, lit * ATTENUATION);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
