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
static func apply_to_model(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var base := Color.WHITE
			var src := mi.mesh.surface_get_material(i)
			if src is BaseMaterial3D:
				base = (src as BaseMaterial3D).albedo_color
			mi.set_surface_override_material(i, mat(base, true, true, 0.0, true))
