extends "res://tests/test_runner.gd"
## The room kit shows what the rules say, on every level after every turn:
##
##   godot --headless --path godot -s res://tests/run_kit.gd

const MAX_MATERIALS := 12

var _main: Main


func label() -> String:
	return "KIT"


func still_running() -> bool:
	return _main != null and not _main.is_node_ready()


func run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	if not _main.is_node_ready():
		await _main.ready
	_main.vault_view.instant = true
	# This test is about the kit alone, as Phase 2 built it: one light, no lamps.
	_main.quality.set_tier(LookPresets.FLAT)
	for level in _main.session.level_count():
		_main.session.start_level(level)
		_check_picture("level %d" % (level + 1))
		for axis in VaultTypes.AXES:
			for layer in VaultTypes.GRID_SIZE:
				for clockwise: bool in [true, false]:
					_main.session.start_level(level)
					_main.session.play(VaultMove.rotate(axis, layer, clockwise))
					_check_picture("level %d after %s%d %s" % [level + 1, axis, layer, clockwise])
	_test_turns_on_top_of_each_other()
	_test_room_marks()
	_test_exit_room()
	_test_materials()
	_test_lighting()
	_test_textures()


func _check_picture(when: String) -> void:
	var view := _main.session.view
	var wanted: Dictionary[String, bool] = {}
	for pair in view.open_doorways:
		wanted["%s%s" % pair] = true
	var shown: Dictionary[String, bool] = {}
	for pair in _main.vault_view.shown_doorways():
		pair.sort()
		shown["%s%s" % pair] = true
	var missing := wanted.keys().filter(func(pair: String) -> bool: return not shown.has(pair))
	var extra := shown.keys().filter(func(pair: String) -> bool: return not wanted.has(pair))
	check(missing.is_empty() and extra.is_empty(), "%s: doorways missing %s, extra %s" % [when, missing, extra])

	for room_view in _main.vault_view.room_views():
		var cell := Vector3i((room_view.position / Layout.ROOM_PITCH).round()) + Vector3i.ONE
		var looks := room_view.posed_looks()
		var wrong := ""
		for direction in VaultTypes.DIRECTIONS:
			if looks.get(direction) != _wanted_look(view, cell, direction):
				wrong = direction
		check(wrong == "", "%s: room %s looks wrong on %s" % [when, cell, wrong])


## Worked out from the rules, without asking the presentation.
func _wanted_look(view: GameView, cell: Vector3i, direction: String) -> RoomView.Look:
	if view.state.room_at(cell).faces[direction] != VaultTypes.DOOR:
		return RoomView.Look.WALL
	var next: Vector3i = cell + VaultTypes.DIRECTION_VECTOR[direction]
	var is_open := view.open_doorways.any(func(pair: Array) -> bool: return pair == [cell, next] or pair == [next, cell])
	return RoomView.Look.OPEN if is_open else RoomView.Look.CLOSED


## Rooms keep the way they were turned, so errors could pile up.
func _test_turns_on_top_of_each_other() -> void:
	_main.session.start_level(0)
	var state := _main.session.view.state.copy()
	state.set_guards([] as Array[VaultGuard])
	_main.session.start_from(GameView.describe(state))
	for i in 40:
		_main.session.play(VaultMove.rotate(VaultTypes.AXES[i % 3], (i * 2) % 3, i % 4 != 0))
		_check_picture("turn %d in a row" % (i + 1))


## Rooms keep their marks wherever they go. Each room carries a tag through the
## rules, so the state itself says where it came from.
func _test_room_marks() -> void:
	_main.session.start_level(0)
	var state := _main.session.view.state.copy()
	var rooms: Dictionary[String, VaultRoom] = {}
	for key in state.rooms:
		rooms[key] = state.rooms[key].copy()
		rooms[key].room_type = str(VaultTypes.key_to_coord(key).y)
	state.set_rooms(rooms)
	state.set_guards([] as Array[VaultGuard])
	_main.session.start_from(GameView.describe(state))
	for i in 20:
		_main.session.play(VaultMove.rotate(VaultTypes.AXES[i % 3], (i * 2) % 3, i % 4 != 0))
		for room_view in _main.vault_view.room_views():
			var cell := Vector3i((room_view.position / Layout.ROOM_PITCH).round()) + Vector3i.ONE
			var started_on := int(_main.session.view.state.room_at(cell).room_type)
			check(room_view.pattern == started_on, "turn %d: room %s wears marks %d, not %d" % [i + 1, cell, room_view.pattern, started_on])


func _test_exit_room() -> void:
	for level in _main.session.level_count():
		_main.session.start_level(level)
		var at: Vector3 = _main.vault_view._exit_floor.position
		var cell := Vector3i((at / Layout.ROOM_PITCH).round()) + Vector3i.ONE
		check(cell == _main.session.view.state.exit_position, "level %d: the exit room is %s" % [level + 1, cell])
		check(_main.vault_view._exit_floor.visible, "level %d: the exit room is marked" % (level + 1))


func _test_materials() -> void:
	var materials: Dictionary[Material, bool] = {}
	var pieces: Array[Node] = []
	for room_view in _main.vault_view.room_views():
		pieces.append_array(room_view.find_children("*", "MeshInstance3D", true, false))
	var connectors: Array[Node] = []
	connectors.append_array(_main.vault_view.find_children("*", "KitConnector", true, false))
	connectors.append_array(_main.vault_view.get_children().filter(func(node: Node) -> bool: return node is KitConnector))
	for connector in connectors:
		pieces.append_array(connector.find_children("*", "MeshInstance3D", true, false))
	for piece: MeshInstance3D in pieces:
		check(piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "see-through walls cast no shadow")
		for surface in piece.mesh.get_surface_count():
			var material := piece.get_active_material(surface)
			check(material is ShaderMaterial, "a kit surface has no kit material")
			materials[material] = true
	check(materials.size() >= 5 and materials.size() <= MAX_MATERIALS, "the vault uses %d materials" % materials.size())
	print("KIT materials in use: %d" % materials.size())


func _test_lighting() -> void:
	var lights := _main.find_children("*", "Light3D", true, false)
	check(lights.size() == 1, "one light, not %d" % lights.size())


func _test_textures() -> void:
	for material: ShaderMaterial in [KitMaterials.panel(), KitMaterials.trim(), KitMaterials.door_frame(), KitMaterials.gasket()]:
		for map: String in ["albedo_map", "normal_map", "roughness_map"]:
			var texture := material.get_shader_parameter(map) as CompressedTexture2D
			check(texture != null and texture.get_width() == 1024, "%s is a 1K texture" % map)
			if texture != null:
				var image := texture.get_image()
				check(image.is_compressed() and image.has_mipmaps(), "%s is compressed, with mipmaps" % texture.resource_path)
