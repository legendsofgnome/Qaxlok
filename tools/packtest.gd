extends SceneTree
## Renders pack pieces from a few sides so their facing can be checked: godot -s res://tools/packtest.gd -- <outdir> <what>
var root3: Node3D
var cam: Camera3D
var shots := []
var k := -1
var wait := 0
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root3 = Node3D.new()
	get_root().add_child(root3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a8c8e8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b9c8e0")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	root3.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	root3.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	g.mesh = pm
	g.material_override = Toon.mat(Color("#79b04f"), false)
	root3.add_child(g)
	cam = Camera3D.new()
	root3.add_child(cam)
	var what := args[1]
	var thing: Node3D
	if what == "cottage":
		thing = Props.cottage(0)
	elif what == "cottage1":
		thing = Props.cottage(1)
	elif what == "lineup":
		thing = Node3D.new()
		var names := ["Qaxlok", "Chipper", "Gerry", "Hecubah", "Dingleberry", "Chugglass", "Boomer", "Marchande", "Gurtrood", "Poky"]
		for i in names.size():
			var gm := Gnome.make(names[i], "#c0623a", "#d9483a")
			gm.position = Vector3((i - 4.5) * 0.75, 0, 0)
			thing.add_child(gm)
		var w := Props.wall()
		w.position = Vector3(-4.6, 0, -1.2)
		thing.add_child(w)
	elif what == "tower":
		thing = Props.stone_tower()
	else:
		thing = Props.pack("snm", what.substr(4)) if what.begins_with("snm:") else Props.pack("mvk", what)
	root3.add_child(thing)
	var c := Vector3(0, 1.0, 0)
	var r := float(args[2]) if args.size() > 2 else 6.0
	for a in [0.0, PI / 2, PI, -PI / 2, 0.6]:
		shots.append([c + Vector3(sin(a) * r, r * 0.45, cos(a) * r), c, "%s_%d" % [what.replace(":", "_"), shots.size()]])

func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			get_root().get_texture().get_image().save_png(out.path_join(shots[k][2] + ".png"))
		return false
	k += 1
	if k >= shots.size():
		return true
	cam.look_at_from_position(shots[k][0], shots[k][1])
	wait = 8
	return false
