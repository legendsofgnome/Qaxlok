// Ink outline: the mesh drawn again, pushed out along its normals and showing only its inside faces,
// so a dark line shows round every shape. The line keeps about the same width on screen near and far.
// Models exported from the browser game carry smoothed normals in TANGENT (use_smooth_normal),
// so their hard-edged faces don't split open at the corners.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, skip_vertex_transform;

uniform vec4 ink_color : source_color = vec4(0.16, 0.10, 0.07, 1.0);
uniform float width = 0.012;        // world units at 1 m from the camera
uniform float max_width = 0.09;     // never fatter than this, however far away
uniform bool use_smooth_normal = false;   // smoothed normal kept in TANGENT (models exported from the game, OBJ packs)
uniform bool use_color_normal = false;    // ... or packed into COLOR (textured kits, whose TANGENT is needed for normal maps)

void vertex() {
	vec3 n = use_smooth_normal ? TANGENT : NORMAL;
	if (use_color_normal) {
		n = normalize(COLOR.rgb * 2.0 - 1.0);
	}
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
	float d = -vp.z;
	float w = min(width * (1.0 + d * 0.35), max_width);
	vp.xyz += vn * w;
	VERTEX = vp.xyz;
	NORMAL = vn;
}

void fragment() {
	ALBEDO = ink_color.rgb;
}
