class_name Grimoire
extends Control
## Qaxlok's Pocket Grimoire: a leather book with tabs, opened from the book button (top right),
## the B key, or the Y / Triangle button on a controller.
## Bag (gems, plants, herbs, finds) · Spells · Quests · Friends · Lore · Map (with Qaxlok on it).

const LEATHER := Color("#6a3520")
const PAGE := Color("#f6e7c3")
const INK := Color("#3b2513")
const FADED := Color("#8a6a48")
const RED := Color("#a0302a")
const TABS := ["Bag", "Spells", "Quests", "Friends", "Lore", "Map"]

var main: Node            # main.gd: world, player, the quest list
var tab := "Bag"
var _book: PanelContainer
var _tabs: HBoxContainer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _map_tex: ImageTexture

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close())
	add_child(dim)
	_book = PanelContainer.new()
	_book.add_theme_stylebox_override("panel", _box(PAGE, 18, LEATHER, 14))
	_book.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_book)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_book.add_child(col)
	var title := Label.new()
	title.text = "Pocket Grimoire"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", LEATHER)
	col.add_child(title)
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 6)
	col.add_child(_tabs)
	for t in TABS:
		var b := Button.new()
		b.text = t
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func(): show_tab(t))
		_tabs.add_child(b)
	var rule := ColorRect.new()
	rule.color = Color(LEATHER, 0.35)
	rule.custom_minimum_size = Vector2(0, 2)
	col.add_child(rule)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body)
	var close_b := Button.new()
	close_b.text = "Close"
	close_b.add_theme_font_size_override("font_size", 22)
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_b.custom_minimum_size = Vector2(160, 0)
	close_b.pressed.connect(close)
	for st in ["normal", "hover", "pressed", "focus"]:
		close_b.add_theme_stylebox_override(st, _box(LEATHER if st != "hover" else LEATHER.lightened(0.15), 10, LEATHER, 2))
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close_b.add_theme_color_override(fc, PAGE)
	col.add_child(close_b)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var vs := get_viewport_rect().size
	var w := minf(760.0, vs.x - 32.0)
	var h := minf(620.0, vs.y - 32.0)
	_book.custom_minimum_size = Vector2(w, h)
	_book.size = Vector2(w, h)
	_book.position = (vs - Vector2(w, h)) * 0.5

func open(which := "") -> void:
	if which != "":
		tab = which
	visible = true
	if main and main.player:
		main.player.locked = true
	show_tab(tab)
	_fit()

func close() -> void:
	visible = false
	if main and main.player and not main.talking:
		main.player.locked = false

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed("ui_cancel") or (e is InputEventKey and e.pressed and e.physical_keycode == KEY_B):
		close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_focus_next") or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		show_tab(TABS[(TABS.find(tab) + 1) % TABS.size()])
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_LEFT_SHOULDER:
		show_tab(TABS[(TABS.find(tab) + TABS.size() - 1) % TABS.size()])
		get_viewport().set_input_as_handled()

func show_tab(t: String) -> void:
	tab = t
	for b in _tabs.get_children():
		var on: bool = (b as Button).text == t
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, _box(LEATHER if on else Color("#e8d3a4"), 10, LEATHER, 2))
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, PAGE if on else INK)
	for c in _body.get_children():
		c.queue_free()
	_scroll.scroll_vertical = 0
	call("_tab_" + t.to_lower())

# ---------------------------------------------------------------- pages
func _tab_bag() -> void:
	var d: Dictionary = Save.data
	_note("%d gems in your pouch · %d plants gathered" % [int(d["gems"]), int(d["plants"])])
	var bag: Dictionary = d.get("bag", {})
	if bag.is_empty():
		_para("Your bag is empty. Gather herbs with the sickle, and open chests as you go.", FADED)
		return
	_head("Things")
	var keys := bag.keys()
	keys.sort()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	for k in keys:
		var l := _label("%s  ×%d" % [String(k).capitalize(), int(bag[k])], 20, INK, false)
		grid.add_child(l)
	_body.add_child(grid)

func _tab_spells() -> void:
	_head("Mend")
	_para("Point your staff at anything broken (a pot, a barrel, a gate, a fallen shrine) and press A. It knits back together as if it never broke.")
	_head("Light")
	_para("A mended wizard shrine can be lit. Press A at it again, and it glows warmly for any wizard passing by.")
	_head("More spells")
	_para("Somewhere beyond the village, wands are waiting: stone, leaf and more. Each one will be written here when you find it.", FADED)

func _tab_quests() -> void:
	var lines: Array = main.quest_lines if main else []
	if lines.is_empty():
		_para("Nothing to do just now.", FADED)
	for q in lines:
		var done: bool = q[1]
		var l := _label(("✓  " if done else "•  ") + String(q[0]), 22, FADED if done else INK)
		_body.add_child(l)
	_para("")
	_para("Moffy says: “Talk to everyone. People love telling wizards their problems.”", FADED)

func _tab_friends() -> void:
	var talked: Array = Save.data["talked"]
	var names: Array = []
	if main:
		for it in main.world.npcs:
			names.append(it.label)
	names.sort()
	_note("%d of %d villagers greeted" % [mini(talked.size(), names.size()), names.size()])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	for n in names:
		var met: bool = talked.has(n)
		grid.add_child(_label(("✓  " if met else "?  ") + (n if met else "Someone you haven’t met"), 20, INK if met else FADED, false))
	_body.add_child(grid)

func _tab_lore() -> void:
	_head("The village")
	_para("A small gnome village by a slow river: cottages, an old wizard’s tower with a weather-vane, an apothecary’s windmill up the lane, and a meadow where the lantern festival is held.")
	_head("Moffy")
	_para("A large blue butterfly. Extremely blue, by her own account. She decided to come along, because somebody has to.")
	_head("Wizard shrines")
	_para("Old stones left by wizards long ago. Mended and lit, they remember you, and you can travel between them.")
	_head("Nome")
	_para("Somewhere south, past mountains, plains and a dark forest, the Wall of Nome keeps the gnomes safe. Or it used to.", FADED)

func _tab_map() -> void:
	if main == null:
		return
	var w: World = main.world
	if _map_tex == null:
		var img := Image.create(w.W, w.H, false, Image.FORMAT_RGB8)
		for z in w.H:
			for x in w.W:
				var t := w.tile(x, z)
				var c: Color = {"w": Color("#5f9ec8"), "p": Color("#c9ad78"), "s": Color("#dcc896"), "m": Color("#86a860")}.get(t, Color("#9cbf6e"))
				img.set_pixel(x, z, c)
		for o in w.objects:
			var x := int(float(o["x"]))
			var z := int(float(o["z"]))
			if x < 0 or z < 0 or x >= w.W or z >= w.H:
				continue
			var c := Color(0, 0, 0, 0)
			match String(o["t"]):
				"hut", "guardhouse", "tower", "windmill", "festtent":
					c = Color("#8a4a2c")
				"tree", "appletree", "giantoak":
					c = Color("#4f7f3a")
				"wall":
					c = Color("#8d8578")
			if c.a > 0:
				var big := 1 if String(o["t"]) in ["hut", "guardhouse", "tower", "windmill", "festtent"] else 0
				for dz in range(-big, big + 1):
					for dx in range(-big, big + 1):
						if x + dx >= 0 and z + dz >= 0 and x + dx < w.W and z + dz < w.H:
							img.set_pixel(x + dx, z + dz, c)
		_map_tex = ImageTexture.create_from_image(img)
	var map := MapView.new()
	map.tex = _map_tex
	map.world = w
	map.player = main.player
	map.custom_minimum_size = Vector2(0, 330)
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(map)
	_para("Brown: houses · Dark green: trees · Grey: walls · The star is you.", FADED)

# ---------------------------------------------------------------- bits
func _label(t: String, size: int, c: Color, wrap := true) -> Label:
	var l := Label.new()
	l.text = t
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

func _head(t: String) -> void:
	_body.add_child(_label(t, 24, RED))

func _para(t: String, c := INK) -> void:
	var l := _label(t, 19, c)
	l.custom_minimum_size = Vector2(_book.custom_minimum_size.x - 70, 0)
	_body.add_child(l)

func _note(t: String) -> void:
	_body.add_child(_label(t, 19, FADED))

func _box(c: Color, radius: int, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

class MapView extends Control:
	var tex: Texture2D
	var world: World
	var player: Node3D
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if tex == null:
			return
		var ar := float(world.W) / float(world.H)
		var w := minf(size.x, size.y * ar)
		var h := w / ar
		var r := Rect2((size.x - w) * 0.5, (size.y - h) * 0.5, w, h)
		draw_rect(r.grow(4), Color("#6a3520"))
		draw_texture_rect(tex, r, false)
		if player:
			var p := r.position + Vector2(player.global_position.x / world.W * w, player.global_position.z / world.H * h)
			var pts := PackedVector2Array()
			for i in 10:
				var a := i * TAU / 10.0 - PI / 2
				pts.append(p + Vector2(cos(a), sin(a)) * (13.0 if i % 2 == 0 else 6.0))
			draw_colored_polygon(pts, Color("#ffd36a"))
			pts.append(pts[0])
			draw_polyline(pts, Color("#2c4a86"), 2.0)
