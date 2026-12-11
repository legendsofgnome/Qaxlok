class_name Shots
extends Node
## For the cloud build only: run with `-- --shots=<folder>` and the game puts the camera at a few
## places around the map, saves a picture of each, and quits. Lets the pictures be checked without
## opening Godot.

var main: Node
var dir := ""
var views: Array = []
var i := -1
var wait := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.substr(8)
	DirAccess.make_dir_recursive_absolute(dir)
	var w: World = main.world
	views.append({"name": "01_start", "at": w.spawn, "yaw": w.spawn_r + PI, "pitch": 0.42, "dist": 5.2})
	for want in [["02_villager", "gnome", 1.6, 4.0], ["03_shrine", "shrine", 1.8, 5.5], ["04_house", "hut", 2.6, 7.0],
			["05_windmill", "windmill", 4.0, 12.0], ["06_tent", "festtent", 9.0, 8.0], ["07_bridge", "bridge", 2.5, 7.0],
			["09_oak", "giantoak", 5.0, 13.0], ["10_gate", "gatearch", 3.5, 9.0]]:
		for o in w.objects:
			if o["t"] == want[1]:
				var p := Vector3(float(o["x"]), 0, float(o["z"]))
				var yaw := _open_yaw(w, p, want[2] + want[3])
				var dir := Vector3(sin(yaw), 0, cos(yaw))
				views.append({"name": want[0], "at": p + dir * want[2], "yaw": yaw, "pitch": 0.3, "dist": want[3]})
				break
	var mid := Vector3(w.W * 0.5, 0, w.H * 0.5)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.substr(8)
	views.append({"name": "08_wide", "at": mid, "yaw": 0.3, "pitch": 0.85, "dist": 34.0})
	views.append({"name": "11_moffy", "at": main.player.global_position, "yaw": 2.6, "pitch": 0.2, "dist": 3.6, "frames": 200})
	views.append({"name": "12_book_bag", "at": main.player.global_position, "yaw": 2.6, "pitch": 0.3, "dist": 5.0, "book": "Bag"})
	views.append({"name": "13_book_map", "at": main.player.global_position, "yaw": 2.6, "pitch": 0.3, "dist": 5.0, "book": "Map"})
	views.append({"name": "14_book_friends", "at": main.player.global_position, "yaw": 2.6, "pitch": 0.3, "dist": 5.0, "book": "Friends"})
	if only != "":
		views = views.filter(func(v): return only.split(",").has(v["name"]))
	_next()

## The direction to look at `p` from with the fewest trees in the way.
func _open_yaw(w: World, p: Vector3, reach: float) -> float:
	var best := 0.0
	var best_score := -1e9
	for k in 16:
		var yaw := k * TAU / 16.0
		var dir := Vector3(sin(yaw), 0, cos(yaw))
		var score := 0.0
		for o in w.objects:
			if not (o["t"] in ["tree", "appletree", "talltree", "giantoak", "hut", "windmill", "tower", "wall"]):
				continue
			var q := Vector3(float(o["x"]), 0, float(o["z"]))
			for f in [0.45, 0.7, 1.0]:
				var d: float = (p + dir * reach * float(f)).distance_to(q)
				if d < 2.2:
					score -= 2.2 - d
		var cx := p.x + dir.x * reach
		var cz := p.z + dir.z * reach
		if cx < 1 or cz < 1 or cx > w.W - 1 or cz > w.H - 1:
			score -= 5.0
		if score > best_score:
			best_score = score
			best = yaw
	return best

func _next() -> void:
	i += 1
	if i >= views.size():
		get_tree().quit()
		return
	var v: Dictionary = views[i]
	var w: World = main.world
	var p: Vector3 = v["at"]
	main.player.global_position = p + Vector3(0, w.height_at(p.x, p.z) + 0.3, 0)
	main.player.rotation.y = v["yaw"]
	main.rig.yaw = v["yaw"]
	main.rig.pitch = v["pitch"]
	main.rig.dist = v["dist"]
	main.rig.global_position = main.player.global_position + Vector3(0, 0.9, 0)
	if v.has("book"):
		Save.bag_add("rosepuff", 3)
		Save.bag_add("mintleaf", 2)
		Save.bag_add("sunpetal", 1)
		main.book.open(v["book"])
	elif main.book.visible:
		main.book.close()
	wait = int(v.get("frames", 45))

func _process(_d: float) -> void:
	if i < 0 or i >= views.size():
		return
	main.rig._manual = 0.0
	wait -= 1
	if wait == 0:
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join(views[i]["name"] + ".png"))
		_next()
