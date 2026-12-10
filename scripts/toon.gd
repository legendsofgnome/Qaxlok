class_name Toon
## Shared materials: flat cel-shaded colours with an ink outline (an inverted hull drawn as a second pass).

const OUTLINE_COLOR := Color(0.16, 0.10, 0.07)
static var _shader: Shader
static var _cache := {}
static var _outline: ShaderMaterial

static func shader() -> Shader:
	if _shader == null:
		_shader = load("res://shaders/toon.gdshader")
	return _shader

static var _outline_smooth: ShaderMaterial
static func outline(smooth: bool = false) -> ShaderMaterial:
	if smooth and _outline_smooth != null:
		return _outline_smooth
	if not smooth and _outline != null:
		return _outline
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ink.gdshader")
	m.set_shader_parameter("ink_color", OUTLINE_COLOR)
	m.set_shader_parameter("use_smooth_normal", smooth)
	if smooth:
		_outline_smooth = m
	else:
		_outline = m
	return m

## A flat colour material. `ink` adds the outline pass; `glow` makes it shine at night.
static func mat(c: Color, ink: bool = true, vertex_color: bool = false, glow: float = 0.0, model: bool = false) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s" % [c.to_html(), ink, vertex_color, glow, model]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	if glow > 0.0:
		m.set_shader_parameter("emission_color", c * glow)
	if ink:
		m.next_pass = outline(model)
	_cache[key] = m
	return m

static func hex(s: String) -> Color:
	return Color.html(s)

## Give every mesh in an imported model (e.g. a .glb from Nomad Sculpt) the toon look,
## keeping its vertex paint and the colour of its own material.
static func apply_to_model(root: Node, ink: bool = true) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var base := Color.WHITE
			var tex: Texture2D = null
			var cut := 0.0
			var two_sided := false
			if src is BaseMaterial3D:
				var bm := src as BaseMaterial3D
				base = bm.albedo_color
				tex = bm.albedo_texture
				if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					cut = bm.alpha_scissor_threshold
				two_sided = bm.cull_mode == BaseMaterial3D.CULL_DISABLED
			if tex != null:
				mi.set_surface_override_material(i, mat_tex(base, tex, cut, ink and cut == 0.0, two_sided and cut > 0.0))
			else:
				mi.set_surface_override_material(i, mat(base, ink, true, 0.0, true))

## A toon material that paints with a texture (pack models). `cut` > 0 for cut-out leaves.
static func mat_tex(c: Color, tex: Texture2D, cut: float = 0.0, ink: bool = true, two_sided: bool = false) -> ShaderMaterial:
	var key := "tex|%s|%s|%s|%s|%s" % [c.to_html(), tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id()), cut, ink, two_sided]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader_two_sided() if two_sided else shader()
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("use_texture", true)
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("alpha_cut", cut)
	if ink:
		m.next_pass = outline(true)
	_cache[key] = m
	return m

static var _shader2: Shader
static func shader_two_sided() -> Shader:
	if _shader2 == null:
		_shader2 = Shader.new()
		_shader2.code = shader().code.replace("cull_back", "cull_disabled")
	return _shader2
