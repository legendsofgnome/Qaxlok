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
static var _outline_color: ShaderMaterial
static var _outline_uv2: ShaderMaterial
static func outline_uv2() -> ShaderMaterial:
	if _outline_uv2 == null:
		_outline_uv2 = ShaderMaterial.new()
		_outline_uv2.shader = load("res://shaders/ink.gdshader")
		_outline_uv2.set_shader_parameter("ink_color", OUTLINE_COLOR)
		_outline_uv2.set_shader_parameter("use_uv2_normal", true)
	return _outline_uv2
## Ink for textured kit models, whose smoothed normals are packed into the vertex colour.
static func outline_color() -> ShaderMaterial:
	if _outline_color == null:
		_outline_color = ShaderMaterial.new()
		_outline_color.shader = load("res://shaders/ink.gdshader")
		_outline_color.set_shader_parameter("ink_color", OUTLINE_COLOR)
		_outline_color.set_shader_parameter("use_color_normal", true)
	return _outline_color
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
## mode: "" (game exports / OBJ packs), "kit" (smoothed normals in COLOR), "nature" (own vertex shading, normals in UV2)
static func apply_to_model(root: Node, ink: bool = true, mode: String = "") -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var base := Color.WHITE
			var tex: Texture2D = null
			var nrm: Texture2D = null
			var cut := 0.0
			var two_sided := false
			if src is BaseMaterial3D:
				var bm := src as BaseMaterial3D
				base = bm.albedo_color
				tex = bm.albedo_texture
				if bm.normal_enabled:
					nrm = bm.normal_texture
				if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					cut = bm.alpha_scissor_threshold
				two_sided = bm.cull_mode == BaseMaterial3D.CULL_DISABLED
				if bm.resource_name.contains("Glass"):
					base = Color("#34465a")       # the kit's window glass is a loud blue; a dusky pane reads better
			if tex != null:
				mi.set_surface_override_material(i, mat_tex(base, tex, cut, ink and cut == 0.0, two_sided and cut > 0.0, nrm, mode))
			else:
				mi.set_surface_override_material(i, mat(base, ink, true, 0.0, true))

## A toon material that paints with a texture (pack models). `cut` > 0 for cut-out leaves.
static func mat_tex(c: Color, tex: Texture2D, cut: float = 0.0, ink: bool = true, two_sided: bool = false, nrm: Texture2D = null, mode: String = "kit") -> ShaderMaterial:
	var key := "tex|%s|%s|%s|%s|%s|%s|%s" % [c.to_html(), _tid(tex), cut, ink, two_sided, _tid(nrm), mode]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader_two_sided() if two_sided else shader()
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("use_texture", true)
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("alpha_cut", cut)
	if nrm != null:
		m.set_shader_parameter("use_normal_map", true)
		m.set_shader_parameter("normal_tex", nrm)
	if mode == "nature":
		m.set_shader_parameter("use_vertex_color", true)
		m.set_shader_parameter("shadow_floor", 0.55)
	if ink:
		m.next_pass = outline_uv2() if mode == "nature" else outline_color()
	_cache[key] = m
	return m

static var _shader2: Shader
static func shader_two_sided() -> Shader:
	if _shader2 == null:
		_shader2 = Shader.new()
		_shader2.code = shader().code.replace("cull_back", "cull_disabled")
	return _shader2

static func _tid(t: Texture2D) -> String:
	if t == null:
		return "-"
	return t.resource_path if t.resource_path != "" else str(t.get_instance_id())

## A world-painted (triplanar) textured toon material, for walls and other plain shapes.
static func mat_tri(tex_path: String, nrm_path: String, scale: float, tint := Color.WHITE, ink := true) -> ShaderMaterial:
	var key := "tri|%s|%s|%s|%s|%s" % [tex_path, nrm_path, scale, tint.to_html(), ink]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("albedo", tint)
	m.set_shader_parameter("use_texture", true)
	m.set_shader_parameter("triplanar", true)
	m.set_shader_parameter("tri_scale", scale)
	m.set_shader_parameter("albedo_tex", load(tex_path))
	if nrm_path != "":
		m.set_shader_parameter("use_normal_map", true)
		m.set_shader_parameter("normal_tex", load(nrm_path))
	if ink:
		m.next_pass = outline(false)
	_cache[key] = m
	return m
