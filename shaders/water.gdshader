// Cel-shaded water for the river and pond.
// - colour by depth: teal shallows at the banks, deeper blue in the middle (from a depth map baked from
//   the ground heights, so it needs no depth buffer, which older Macs/iPads may lack)
// - a white foam line that breathes along every bank, broken up by moving noise
// - flowing ripples (two drifting noise layers) that bend the light into soft bands,
//   sharp sun glints on the ripple crests, and a sky-coloured sheen at glancing angles
// - small swells moving across the surface
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_disabled, shadows_disabled;

uniform sampler2D shore : filter_linear, repeat_disable;   // water depth: 0 at the waterline, 1 at the river bed
uniform vec2 map_size = vec2(136.0, 58.0);
uniform vec3 shallow : source_color = vec3(0.36, 0.74, 0.74);
uniform vec3 deep : source_color = vec3(0.13, 0.40, 0.62);
uniform vec3 sky : source_color = vec3(0.78, 0.90, 0.98);
uniform vec3 foam : source_color = vec3(0.97, 0.99, 1.0);
uniform vec2 flow = vec2(0.35, 0.12);
uniform float shallow_alpha = 0.55;
uniform float deep_alpha = 0.9;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float ripples(vec2 p, float t) {
	return noise(p * 1.3 + flow * t) * 0.6 + noise(p * 2.9 - flow.yx * t * 1.4 + 7.3) * 0.4;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	VERTEX.y += (sin(wpos.x * 0.9 + t * 1.3) + sin(wpos.z * 1.3 - t * 1.1)) * 0.012;
	wpos.y = VERTEX.y;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float open = texture(shore, p / map_size).r;
	float d = smoothstep(0.05, 0.9, open);

	// ripple normal from the drifting noise
	float e = 0.08;
	float h0 = ripples(p, t);
	float hx = ripples(p + vec2(e, 0.0), t);
	float hz = ripples(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3((h0 - hx) * 1.6, 1.0, (h0 - hz) * 1.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec3 c = mix(shallow, deep, d);
	// soft light/dark ripple bands
	float band = smoothstep(0.45, 0.55, h0);
	c *= mix(0.92, 1.06, band);
	// sky sheen at glancing angles
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	c = mix(c, sky, fres * 0.35);
	// foam line along the banks, breathing in and out, torn by noise
	float breathe = sin(t * 1.2 + p.x * 0.3 + p.y * 0.2) * 0.05;
	float tear = noise(p * 3.5 + vec2(t * 0.4, -t * 0.3));
	float edge = 1.0 - smoothstep(0.05 + breathe * 0.4, 0.11 + breathe * 0.4, open + (tear - 0.5) * 0.06);
	float line2 = smoothstep(0.02, 0.0, abs(open - (0.2 + breathe)) - 0.01) * step(0.5, tear);
	float f = max(edge, line2 * 0.8);
	c = mix(c, foam, f);
	// sun glints on the crests
	float glint = step(0.82, h0) * step(0.6, noise(p * 6.0 + t * 0.8));
	c = mix(c, vec3(1.0), glint * (1.0 - f) * 0.85);

	ALBEDO = c;
	EMISSION = c * 0.08;
	ROUGHNESS = 1.0;
	ALPHA = clamp(mix(shallow_alpha, deep_alpha, d) + f * 0.5 + glint * 0.3, 0.0, 1.0);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = mix(0.62, 1.0, smoothstep(0.1, 0.3, ndl));
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
