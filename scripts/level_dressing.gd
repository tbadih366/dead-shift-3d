extends Node3D
## Convenience store built with real CC0 PBR textures and Kenney GLB models.

const STORE_W := 14.0
const STORE_D := 18.0
const WALL_H := 3.2
const FRONT_Z := STORE_D * 0.5
const COUNTER_Y := 0.92
const WALL_THICK := 0.22
const WALL_HALF := WALL_THICK * 0.5

const TEX_BASE := "res://assets/textures/cc0/"
const FURNITURE_BASE := "res://assets/models/kenney_furniture-kit/Models/GLTF format/"
const FURNITURE_OBJ_BASE := "res://assets/models/kenney_furniture-kit/Models/OBJ format/"
const FOOD_BASE := "res://assets/models/kenney_food-kit/Models/GLB format/"
const FOOD_OBJ_BASE := "res://assets/models/kenney_food-kit/Models/OBJ format/"
const CAR_BASE := "res://assets/models/kenney_car-kit/Models/OBJ format/"
const NATURE_BASE := "res://assets/models/kenney_nature-kit/Models/GLTF format/"
const NATURE_OBJ_BASE := "res://assets/models/kenney_nature-kit/Models/OBJ format/"

var stocking_marker: Node3D
var stockroom_marker: Node3D
var stockroom_door_marker: Node3D
var counter_marker: Node3D
var customer_target: Node3D
var customer_spawn_a: Node3D
var customer_spawn_b: Node3D
var intro_outside_marker: Node3D
var intro_inside_marker: Node3D
var escape_car_camera_marker: Node3D
var escape_car_look_marker: Node3D
var ending_choice_counter: Node3D
var ending_choice_stockroom: Node3D
var ending_choice_exit: Node3D
var ending_hint_counter: MeshInstance3D
var ending_hint_stock: MeshInstance3D
var ending_hint_exit: MeshInstance3D
var stock_clue_marker_a: Node3D
var stock_clue_marker_b: Node3D
var stock_clue_marker_c: Node3D
var breaker_marker: Node3D
var sword_marker: Node3D
var flicker_lights: Array[OmniLight3D] = []
var stockroom_door: Node3D
var _stockroom_door_closed_pos := Vector3.ZERO
var _stockroom_door_opened := false
var _stockroom_door_blocker: StaticBody3D
var front_door_glass: MeshInstance3D
var front_door_blocker: StaticBody3D
var _front_door_closed_pos := Vector3.ZERO
var _front_door_opened := false
var trauma_kit_mesh: MeshInstance3D
var _trauma_kit_taken := false
var restock_supply_tote: Node3D
var _restock_supply_taken := false
var guide_target: Node3D
var guide_beacon: MeshInstance3D
var guide_light: OmniLight3D

var _tex_cache := {}
var _model_cache := {}
var _guide_time := 0.0
var _window_stalker: Node3D
var _escape_car_scene: Node3D
var _escape_car_stalker: Node3D
var _tree_card_tex: Texture2D
var _burn_restock_done := false
var _power_blackout := false
var _pierce_piece_idx := 0
var _rain_particles: GPUParticles3D
var _blackout_amb_tick := 0.0
var _blackout_rng := RandomNumberGenerator.new()
var _stalker_active := false
var _escape_car_stalker_active := false
var _stockroom_window_center := Vector3.ZERO
var _breaker_panel_door: MeshInstance3D
var _breaker_switches: Array[MeshInstance3D] = []
var _breaker_reset_index := 0
var easter_sword_pickup: Node3D
var _easter_sword_taken := false
var _breakable_nodes: Array[Node3D] = []
var _viz_overlay_root: Node3D
var _viz_enabled := false

func get_stockroom_window_look_point() -> Vector3:
	# Eye-height point on the stockroom window plane for cutscene glances.
	if _stockroom_window_center == Vector3.ZERO:
		return Vector3(5.05, 1.55, -9.34)
	return _stockroom_window_center + Vector3(0.0, 0.42, 0.0)

func _ready() -> void:
	_build_starfield()
	_build_shell()
	_build_pierced_side_walls()
	_build_exterior()
	_build_parking_lot()
	_build_road()
	_build_checkout()
	_build_aisles()
	_build_coolers()
	_build_interior_dress_props()
	_build_medical_wall_displays()
	_build_stockroom()
	_build_break_in_aftermath()
	_build_storefront()
	_build_side_windows()
	_build_ceiling_lights()
	_build_grime()
	_build_store_signs()
	_build_interior_detail_props()
	_build_stockroom_atmosphere()
	_build_markers()
	_build_stockroom_clue_visuals()
	_build_easter_egg_sword()
	_build_escape_car_scene()
	_build_guide_beacon()

func _process(delta: float) -> void:
	if _power_blackout:
		_blackout_amb_tick -= delta
		if _blackout_amb_tick <= 0.0:
			_blackout_amb_tick = 1.5 + _blackout_rng.randf() * 2.4
			var dlg := _dialogue_layer()
			if dlg != null:
				dlg.play_blackout_tick()
	if guide_target == null or guide_beacon == null:
		return
	_guide_time += delta
	var pulse := 0.8 + 0.18 * (sin(_guide_time * 3.0) * 0.5 + 0.5)
	guide_beacon.global_position = guide_target.global_position + Vector3(0, 0.03, 0)
	guide_beacon.scale = Vector3(pulse, 1.0, pulse)
	guide_beacon.rotation.y += delta * 1.8
	if guide_light != null:
		guide_light.global_position = guide_beacon.global_position + Vector3(0, 0.16, 0)
	# Safety: never leave the watcher stuck on-screen between scripted beats.
	if _window_stalker != null and not _stalker_active and _window_stalker.visible:
		_window_stalker.visible = false
		_window_stalker.scale = Vector3.ONE
	if _escape_car_stalker != null and not _escape_car_stalker_active and _escape_car_stalker.visible:
		_escape_car_stalker.visible = false
		_escape_car_stalker.scale = Vector3.ONE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_F9:
			_toggle_runtime_visualizer()

# ─── TEXTURE LOADING ───

func _load_tex(folder: String, suffix: String) -> ImageTexture:
	var key := folder + suffix
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path: String = TEX_BASE + folder + "/" + folder + "-JPG_" + suffix + ".jpg"
	var img := Image.new()
	var err := img.load(ProjectSettings.globalize_path(path))
	if err != OK:
		push_warning("Texture missing: %s" % path)
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func _make_pbr(folder: String, uv_scale := Vector3(1, 1, 1), tint := Color.WHITE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = tint
	var color_tex := _load_tex(folder, "Color")
	if color_tex:
		mat.albedo_texture = color_tex
	var normal_tex := _load_tex(folder, "NormalGL")
	if normal_tex:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
	var rough_tex := _load_tex(folder, "Roughness")
	if rough_tex:
		mat.roughness_texture = rough_tex
	mat.uv1_scale = uv_scale
	return mat

func _floor_mat() -> StandardMaterial3D:
	# Use a warmer worn-vinyl style floor so it avoids the flat gray-box look.
	var mat := _make_pbr("WoodFloor051_1K", Vector3(5.5, 5.5, 1), Color(0.78, 0.74, 0.68))
	mat.roughness = 0.62
	mat.metallic = 0.02
	# Prevent crawling/flicker while moving the camera across the floor.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func _wall_mat() -> StandardMaterial3D:
	return _make_pbr("PaintedPlaster017_1K", Vector3(4.5, 2.8, 1), Color(0.96, 0.96, 0.98))

func _ceiling_mat() -> StandardMaterial3D:
	return _make_pbr("Plaster001_1K", Vector3(4, 4, 1))

func _metal_mat() -> StandardMaterial3D:
	var mat := _make_pbr("Metal032_1K", Vector3(1, 1, 1))
	mat.metallic = 0.4
	return mat

func _asphalt_mat() -> StandardMaterial3D:
	return _make_pbr("Asphalt025C_1K", Vector3(4, 4, 1))

func _concrete_mat() -> StandardMaterial3D:
	return _make_pbr("Concrete034_1K", Vector3(2, 2, 1))

func _wood_mat() -> StandardMaterial3D:
	return _make_pbr("WoodFloor051_1K", Vector3(2, 2, 1))

func _counter_mat() -> StandardMaterial3D:
	var mat := _make_pbr("WoodFloor051_1K", Vector3(3.2, 2.0, 1), Color(0.75, 0.72, 0.68))
	mat.metallic = 0.04
	mat.roughness = 0.58
	return mat

func _shelf_mat() -> StandardMaterial3D:
	var mat := _make_pbr("WoodFloor051_1K", Vector3(1.5, 1.5, 1), Color(0.58, 0.56, 0.53))
	mat.metallic = 0.06
	mat.roughness = 0.48
	return mat

func _dark_metal_mat() -> StandardMaterial3D:
	var mat := _make_pbr("Metal032_1K", Vector3(0.6, 0.6, 1), Color(0.18, 0.2, 0.24))
	mat.metallic = 0.3
	return mat

func _accent_wall_mat() -> StandardMaterial3D:
	return _make_pbr("PaintedPlaster017_1K", Vector3(5.5, 3.2, 1), Color(0.74, 0.77, 0.82))

func _door_frame_mat() -> StandardMaterial3D:
	var mat := _make_pbr("Metal032_1K", Vector3(1.6, 1.6, 1), Color(0.24, 0.27, 0.32))
	mat.metallic = 0.45
	mat.roughness = 0.35
	return mat

func _outside_void_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.045, 0.05, 0.065)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m

# ─── MODEL LOADING ───

func _load_glb(base: String, filename: String) -> Resource:
	var request_key := base + filename
	if _model_cache.has(request_key):
		return _model_cache[request_key]
	var candidates := _model_candidate_paths(base, filename)
	for path in candidates:
		if not ResourceLoader.exists(path):
			continue
		var res := load(path)
		if res != null:
			_model_cache[request_key] = res
			return res
	push_warning("Model missing (all variants): %s" % request_key)
	return null

func _model_candidate_paths(base: String, filename: String) -> Array[String]:
	var out: Array[String] = []
	var ext := filename.get_extension().to_lower()
	var stem := filename
	if not ext.is_empty():
		stem = filename.substr(0, filename.length() - ext.length() - 1)
	var exts: Array[String] = []
	# Prefer Godot-native scene/GLTF pipelines first; OBJ is a late fallback.
	var preferred_exts := ["tscn", "glb", "gltf", "dae", "fbx", "obj"]
	if ext.is_empty():
		exts = preferred_exts
	else:
		exts = [ext]
		for e in preferred_exts:
			exts.append(e)
	exts = _dedupe_string_array(exts)
	var bases := [base]
	# Try sibling format folders so installed assets are used even if one specific
	# folder/extension variant is unavailable.
	if base.find("GLTF format/") != -1:
		bases.append(base.replace("GLTF format/", "GLB format/"))
		bases.append(base.replace("GLTF format/", "OBJ format/"))
		bases.append(base.replace("GLTF format/", "DAE format/"))
		bases.append(base.replace("GLTF format/", "FBX format/"))
	elif base.find("GLB format/") != -1:
		bases.append(base.replace("GLB format/", "GLTF format/"))
		bases.append(base.replace("GLB format/", "OBJ format/"))
		bases.append(base.replace("GLB format/", "DAE format/"))
		bases.append(base.replace("GLB format/", "FBX format/"))
	elif base.find("OBJ format/") != -1:
		bases.append(base.replace("OBJ format/", "GLB format/"))
		bases.append(base.replace("OBJ format/", "GLTF format/"))
		bases.append(base.replace("OBJ format/", "DAE format/"))
		bases.append(base.replace("OBJ format/", "FBX format/"))
	bases = _dedupe_string_array(bases)
	for b in bases:
		for e in exts:
			out.append("%s%s.%s" % [b, stem, e])
	return _dedupe_string_array(out)

func _dedupe_string_array(items: Array) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for item in items:
		var s := String(item)
		if seen.has(s):
			continue
		seen[s] = true
		out.append(s)
	return out

func _wall_inner_x_right() -> float:
	return STORE_W * 0.5 - WALL_HALF

func _wall_inner_x_left() -> float:
	return -STORE_W * 0.5 + WALL_HALF

func _wall_inner_z_front() -> float:
	return FRONT_Z - WALL_HALF

func _wall_inner_z_back() -> float:
	return -STORE_D * 0.5 + WALL_HALF

func _dialogue_layer() -> DialoguePanel:
	var p := get_parent()
	if p == null:
		return null
	return p.get_node_or_null("DialogueLayer") as DialoguePanel

func _world_environment() -> WorldEnvironment:
	var p := get_parent()
	if p == null:
		return null
	return p.get_node_or_null("WorldEnvironment") as WorldEnvironment

func _intervals_overlap(a0: float, a1: float, b0: float, b1: float) -> bool:
	return a0 < b1 and a1 > b0

func _dedupe_sorted_edges(edges: Array) -> Array:
	var out: Array = []
	for v in edges:
		var vf := float(v)
		if out.is_empty() or absf(float(out[-1]) - vf) > 0.02:
			out.append(vf)
	return out

func _rect_overlaps_hole_z_y(z0: float, z1: float, y0: float, y1: float, h: Dictionary) -> bool:
	var hz0: float = float(h["z"]) - float(h["zh"])
	var hz1: float = float(h["z"]) + float(h["zh"])
	var hy0: float = float(h["y"]) - float(h["yh"])
	var hy1: float = float(h["y"]) + float(h["yh"])
	return _intervals_overlap(z0, z1, hz0, hz1) and _intervals_overlap(y0, y1, hy0, hy1)

func _rect_overlaps_hole_x_y(x0: float, x1: float, y0: float, y1: float, h: Dictionary) -> bool:
	var hx0: float = float(h["x"]) - float(h["xh"])
	var hx1: float = float(h["x"]) + float(h["xh"])
	var hy0: float = float(h["y"]) - float(h["yh"])
	var hy1: float = float(h["y"]) + float(h["yh"])
	return _intervals_overlap(x0, x1, hx0, hx1) and _intervals_overlap(y0, y1, hy0, hy1)

func _front_holes_in_span(all_holes: Array, xa: float, xb: float) -> Array:
	var out: Array = []
	for h in all_holes:
		var hx0: float = float(h["x"]) - float(h["xh"])
		var hx1: float = float(h["x"]) + float(h["xh"])
		if _intervals_overlap(xa, xb, hx0, hx1):
			out.append(h)
	return out

func _next_pierce_name(base: String) -> String:
	_pierce_piece_idx += 1
	return "%s_%d" % [base, _pierce_piece_idx]

## Vertical wall at constant x, thickness dx; holes are (z,y) AABBs (world).
func _add_pierced_wall_sheet_z_y(
	prefix: String,
	center_x: float,
	dx: float,
	z_lo: float,
	z_hi: float,
	y_lo: float,
	y_hi: float,
	holes: Array,
	mat: Material
) -> void:
	var z_edges: Array = [z_lo]
	var y_edges: Array = [y_lo]
	for h in holes:
		z_edges.append(float(h["z"]) - float(h["zh"]))
		z_edges.append(float(h["z"]) + float(h["zh"]))
		y_edges.append(float(h["y"]) - float(h["yh"]))
		y_edges.append(float(h["y"]) + float(h["yh"]))
	z_edges.append(z_hi)
	y_edges.append(y_hi)
	z_edges.sort()
	y_edges.sort()
	z_edges = _dedupe_sorted_edges(z_edges)
	y_edges = _dedupe_sorted_edges(y_edges)
	var zi := 0
	while zi < z_edges.size() - 1:
		var z0: float = z_edges[zi]
		var z1: float = z_edges[zi + 1]
		var dz: float = z1 - z0
		if dz < 0.04:
			zi += 1
			continue
		var yj := 0
		while yj < y_edges.size() - 1:
			var y0: float = y_edges[yj]
			var y1: float = y_edges[yj + 1]
			var dy: float = y1 - y0
			if dy < 0.04:
				yj += 1
				continue
			var clear := true
			for h in holes:
				if _rect_overlaps_hole_z_y(z0, z1, y0, y1, h):
					clear = false
					break
			if clear:
				var cz: float = (z0 + z1) * 0.5
				var cy: float = (y0 + y1) * 0.5
				_add_box(_next_pierce_name(prefix), Vector3(dx, dy, dz), Vector3(center_x, cy, cz), mat)
			yj += 1
		zi += 1

## Front/back style wall: constant z, thickness dz; holes are (x,y) AABBs (world).
func _add_pierced_wall_sheet_x_y(
	prefix: String,
	center_z: float,
	dz: float,
	x_lo: float,
	x_hi: float,
	y_lo: float,
	y_hi: float,
	holes: Array,
	mat: Material
) -> void:
	var x_edges: Array = [x_lo]
	var y_edges: Array = [y_lo]
	for h in holes:
		x_edges.append(float(h["x"]) - float(h["xh"]))
		x_edges.append(float(h["x"]) + float(h["xh"]))
		y_edges.append(float(h["y"]) - float(h["yh"]))
		y_edges.append(float(h["y"]) + float(h["yh"]))
	x_edges.append(x_hi)
	y_edges.append(y_hi)
	x_edges.sort()
	y_edges.sort()
	x_edges = _dedupe_sorted_edges(x_edges)
	y_edges = _dedupe_sorted_edges(y_edges)
	var xi := 0
	while xi < x_edges.size() - 1:
		var x0: float = x_edges[xi]
		var x1: float = x_edges[xi + 1]
		var dx: float = x1 - x0
		if dx < 0.04:
			xi += 1
			continue
		var yj := 0
		while yj < y_edges.size() - 1:
			var y0: float = y_edges[yj]
			var y1: float = y_edges[yj + 1]
			var dy: float = y1 - y0
			if dy < 0.04:
				yj += 1
				continue
			var clear := true
			for h in holes:
				if _rect_overlaps_hole_x_y(x0, x1, y0, y1, h):
					clear = false
					break
			if clear:
				var cx: float = (x0 + x1) * 0.5
				var cy: float = (y0 + y1) * 0.5
				_add_box(_next_pierce_name(prefix), Vector3(dx, dy, dz), Vector3(cx, cy, center_z), mat)
			yj += 1
		xi += 1

func _side_wall_z_bounds() -> Vector2:
	var span: float = STORE_D + 0.4
	return Vector2(-span * 0.5, span * 0.5)

func _build_pierced_side_walls() -> void:
	# Side walls are pierced where windows exist so glass actually looks outside.
	var right_holes: Array = []
	for zc in [4.6, 1.8, -1.2]:
		right_holes.append({"z": zc, "y": 1.72, "zh": 1.12, "yh": 0.78})
	var left_holes: Array = []
	for zc in [3.8, 1.0, -2.0]:
		left_holes.append({"z": zc, "y": 1.72, "zh": 1.12, "yh": 0.78})
	var side_bounds := _side_wall_z_bounds()
	_add_pierced_wall_sheet_z_y(
		"RightWall", STORE_W * 0.5, WALL_THICK,
		side_bounds.x, side_bounds.y, 0.0, WALL_H,
		right_holes, _accent_wall_mat()
	)
	_add_pierced_wall_sheet_z_y(
		"LeftWall", -STORE_W * 0.5, WALL_THICK,
		side_bounds.x, side_bounds.y, 0.0, WALL_H,
		left_holes, _accent_wall_mat()
	)

func _place_model(base: String, filename: String, pos: Vector3, rot_y := 0.0, scl := 1.0, ground_snap := true) -> Node3D:
	var res := _load_glb(base, filename)
	if res == null:
		var alt_base := _paired_model_base(base)
		if not alt_base.is_empty():
			res = _load_glb(alt_base, filename)
	if res == null:
		return null
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate()
		inst.position = pos
		inst.rotation_degrees.y = rot_y
		inst.scale = Vector3(scl, scl, scl)
		_apply_vhs_filter(inst)
		if inst is Node3D:
			_stabilize_imported_scale(inst as Node3D, base)
		# Auto-ground floor props so missing/odd pivots do not float (skip for wall-mounted models).
		if ground_snap and inst is Node3D and pos.y <= 0.06:
			_snap_node_min_y(inst as Node3D, pos.y)
		add_child(inst)
		return inst
	if res is Mesh:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = res as Mesh
		mesh_inst.position = pos
		mesh_inst.rotation_degrees.y = rot_y
		mesh_inst.scale = Vector3(scl, scl, scl)
		_apply_vhs_filter(mesh_inst)
		_stabilize_imported_scale(mesh_inst, base)
		if ground_snap and pos.y <= 0.06:
			_snap_node_min_y(mesh_inst, pos.y)
		add_child(mesh_inst)
		return mesh_inst
	return null

func _place_model_from_candidates(base: String, filenames: Array[String], pos: Vector3, rot_y := 0.0, scl := 1.0, ground_snap := true) -> Node3D:
	for name in filenames:
		var placed := _place_model(base, name, pos, rot_y, scl, ground_snap)
		if placed != null:
			return placed
	return null

func _paired_model_base(base: String) -> String:
	if base == FOOD_BASE:
		return FOOD_OBJ_BASE
	if base == FOOD_OBJ_BASE:
		return FOOD_BASE
	if base == NATURE_BASE:
		return NATURE_OBJ_BASE
	if base == NATURE_OBJ_BASE:
		return NATURE_BASE
	if base == FURNITURE_BASE:
		return FURNITURE_OBJ_BASE
	if base == FURNITURE_OBJ_BASE:
		return FURNITURE_BASE
	return ""

func _stabilize_imported_scale(node: Node3D, base: String) -> void:
	# Normalize extreme import scales so assets from mixed formats don't appear gigantic/tiny.
	var bounds: Variant = _collect_bounds(node, Transform3D.IDENTITY)
	if bounds == null:
		return
	var size: Vector3 = (bounds as AABB).size
	var max_dim := maxf(size.x, maxf(size.y, size.z))
	if max_dim <= 0.0001:
		return
	var target_max := 2.2
	if base == FOOD_BASE or base == FOOD_OBJ_BASE:
		target_max = 0.28
	elif base == NATURE_BASE or base == NATURE_OBJ_BASE:
		target_max = 6.0
	elif base == CAR_BASE:
		target_max = 3.8
	if max_dim > target_max * 3.5:
		var k := target_max / max_dim
		node.scale *= Vector3.ONE * k
	elif max_dim < target_max * 0.12:
		var k2 := target_max / max_dim
		node.scale *= Vector3.ONE * k2

func _collect_bounds(node: Node3D, xf: Transform3D) -> Variant:
	var merged_set := false
	var merged := AABB()
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var local: AABB = mi.mesh.get_aabb()
			var world: Transform3D = xf * mi.transform
			var corners: Array[Vector3] = [
				Vector3(local.position.x, local.position.y, local.position.z),
				Vector3(local.position.x + local.size.x, local.position.y, local.position.z),
				Vector3(local.position.x, local.position.y + local.size.y, local.position.z),
				Vector3(local.position.x, local.position.y, local.position.z + local.size.z),
				Vector3(local.position.x + local.size.x, local.position.y + local.size.y, local.position.z),
				Vector3(local.position.x + local.size.x, local.position.y, local.position.z + local.size.z),
				Vector3(local.position.x, local.position.y + local.size.y, local.position.z + local.size.z),
				Vector3(local.position.x + local.size.x, local.position.y + local.size.y, local.position.z + local.size.z),
			]
			for c in corners:
				var wc: Vector3 = world * c
				if not merged_set:
					merged = AABB(wc, Vector3.ZERO)
					merged_set = true
				else:
					merged = merged.expand(wc)
	for child in node.get_children():
		if child is Node3D:
			var cb: Variant = _collect_bounds(child as Node3D, xf * node.transform)
			if cb == null:
				continue
			var box := cb as AABB
			if not merged_set:
				merged = box
				merged_set = true
			else:
				merged = merged.merge(box)
	if not merged_set:
		return null
	return merged

func _apply_vhs_filter(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null:
			for i in range(mesh_node.mesh.get_surface_count()):
				var mat := mesh_node.get_active_material(i)
				if mat is StandardMaterial3D:
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for child in node.get_children():
		_apply_vhs_filter(child)

func _make_item_fallback(pos: Vector3, hint: String, rot_y: float, scl: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	root.scale = Vector3(scl, scl, scl)
	var mesh_inst := MeshInstance3D.new()
	var hash := hint.hash() & 0x7FFFFFFF
	var shape_type := hash % 8
	var size_jitter := 0.85 + float(hash % 17) * 0.02
	match shape_type:
		0: # Tall bottle
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.025 * size_jitter
			cyl.bottom_radius = 0.035 * size_jitter
			cyl.height = 0.22 * size_jitter
			mesh_inst.mesh = cyl
		1: # Short soda can
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.032 * size_jitter
			cyl.bottom_radius = 0.032 * size_jitter
			cyl.height = 0.11 * size_jitter
			mesh_inst.mesh = cyl
		2: # Wide jar / peanut butter
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.04 * size_jitter
			cyl.bottom_radius = 0.042 * size_jitter
			cyl.height = 0.13 * size_jitter
			mesh_inst.mesh = cyl
		3: # Flat cereal box / carton
			var bx := BoxMesh.new()
			bx.size = Vector3(0.1, 0.17, 0.04) * size_jitter
			mesh_inst.mesh = bx
		4: # Small box (tea, medicine)
			var bx := BoxMesh.new()
			bx.size = Vector3(0.07, 0.1, 0.05) * size_jitter
			mesh_inst.mesh = bx
		5: # Fruit sphere
			var sph := SphereMesh.new()
			sph.radius = 0.04 * size_jitter
			sph.height = 0.08 * size_jitter
			mesh_inst.mesh = sph
		6: # Tube / cylinder on its side
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.018 * size_jitter
			cyl.bottom_radius = 0.018 * size_jitter
			cyl.height = 0.12 * size_jitter
			mesh_inst.mesh = cyl
			mesh_inst.rotation_degrees.z = 90.0
		_: # Squat can (tuna-style)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.042 * size_jitter
			cyl.bottom_radius = 0.042 * size_jitter
			cyl.height = 0.055 * size_jitter
			mesh_inst.mesh = cyl
	var product_colors: Array[Color] = [
		Color(0.82, 0.18, 0.14), Color(0.16, 0.42, 0.72), Color(0.18, 0.62, 0.28),
		Color(0.88, 0.72, 0.12), Color(0.62, 0.14, 0.52), Color(0.92, 0.48, 0.12),
		Color(0.22, 0.56, 0.58), Color(0.72, 0.32, 0.18), Color(0.35, 0.35, 0.68),
		Color(0.85, 0.82, 0.72), Color(0.58, 0.72, 0.28), Color(0.92, 0.28, 0.36),
	]
	var base_color: Color = product_colors[hash % product_colors.size()]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_color
	mat.roughness = 0.72
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mesh_inst.material_override = mat
	# Keep fallback items resting on surfaces instead of centered through them.
	if mesh_inst.mesh != null:
		var fb_aabb := mesh_inst.mesh.get_aabb()
		mesh_inst.position.y -= fb_aabb.position.y
	root.add_child(mesh_inst)
	if shape_type <= 2 or shape_type == 7:
		var label_band := MeshInstance3D.new()
		var band := CylinderMesh.new()
		var r: float = 0.037 if shape_type <= 2 else 0.044
		band.top_radius = (r + 0.002) * size_jitter
		band.bottom_radius = (r + 0.002) * size_jitter
		band.height = 0.035 * size_jitter
		label_band.mesh = band
		label_band.position.y = -0.01 * size_jitter
		if shape_type == 6:
			label_band.rotation_degrees.z = 90.0
		var label_mat := StandardMaterial3D.new()
		var label_colors: Array[Color] = [
			Color(0.95, 0.95, 0.92), Color(0.92, 0.88, 0.15), Color(0.9, 0.22, 0.18),
			Color(0.18, 0.35, 0.72), Color(0.12, 0.55, 0.22),
		]
		label_mat.albedo_color = label_colors[(hash / 8) % label_colors.size()]
		label_mat.roughness = 0.6
		label_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		label_band.material_override = label_mat
		root.add_child(label_band)
	add_child(root)
	return root

func _snap_node_min_y(node: Node3D, target_y: float) -> void:
	var min_y := _collect_min_y(node, Transform3D.IDENTITY)
	if min_y == INF:
		return
	node.position.y += target_y - min_y

func _collect_min_y(node: Node, xf: Transform3D) -> float:
	var current_xf := xf
	if node is Node3D:
		current_xf = xf * (node as Node3D).transform
	var min_y := INF
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var a := mi.mesh.get_aabb()
			var p := a.position
			var s := a.size
			var corners := [
				Vector3(p.x, p.y, p.z),
				Vector3(p.x + s.x, p.y, p.z),
				Vector3(p.x, p.y, p.z + s.z),
				Vector3(p.x + s.x, p.y, p.z + s.z),
				Vector3(p.x, p.y + s.y, p.z),
				Vector3(p.x + s.x, p.y + s.y, p.z),
				Vector3(p.x, p.y + s.y, p.z + s.z),
				Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
			]
			for c in corners:
				var world_point: Vector3 = current_xf * c
				min_y = minf(min_y, world_point.y)
	for child in node.get_children():
		min_y = minf(min_y, _collect_min_y(child, current_xf))
	return min_y

# ─── STARFIELD ───

func _build_starfield() -> void:
	var image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.005, 0.005, 0.015, 1.0))
	for i in range(500):
		var sx := (i * 127 + 53) % 512
		var sy := (i * 311 + 17) % 512
		var b := 0.3 + float(i % 7) * 0.1
		image.set_pixel(sx, sy, Color(b, b * 0.96, b * 0.9, 1.0))
		if i < 80 and sx < 511 and sy < 511:
			image.set_pixel(sx + 1, sy, Color(b * 0.4, b * 0.4, b * 0.35, 1.0))
			image.set_pixel(sx, sy + 1, Color(b * 0.4, b * 0.4, b * 0.35, 1.0))
	var sky := MeshInstance3D.new()
	sky.name = "StarSky"
	var mesh := SphereMesh.new()
	mesh.radius = 120.0
	mesh.height = 240.0
	sky.mesh = mesh
	sky.position = Vector3(0, -10, 42.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.albedo_texture = ImageTexture.create_from_image(image)
	sky.material_override = mat
	add_child(sky)
	# Crescent moon
	var moon := MeshInstance3D.new()
	moon.name = "Moon"
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 3.2
	moon_mesh.height = 6.4
	moon.mesh = moon_mesh
	moon.position = Vector3(-38.0, 58.0, 72.0)
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.82, 0.84, 0.78)
	moon_mat.emission_enabled = true
	moon_mat.emission = Color(0.65, 0.68, 0.6)
	moon_mat.emission_energy_multiplier = 0.8
	moon.material_override = moon_mat
	add_child(moon)

# ─── STORE SHELL ───

func _build_shell() -> void:
	_add_box("Floor", Vector3(STORE_W, 0.2, STORE_D), Vector3(0, -0.1, 0), _floor_mat())
	_add_box("Ceiling", Vector3(STORE_W, 0.16, STORE_D), Vector3(0, WALL_H, 0), _ceiling_mat())

	# Single back wall with one stockroom window cutout.
	var back_holes: Array = [
		{"x": 5.0, "y": 1.62, "xh": 0.82, "yh": 0.76},
	]
	_add_pierced_wall_sheet_x_y(
		"BackWall", -STORE_D * 0.5, WALL_THICK,
		-STORE_W * 0.5, STORE_W * 0.5, 0.0, WALL_H,
		back_holes, _wall_mat()
	)
	# Left/right walls are pierced in _build_pierced_side_walls.
	# Front facade wall is pierced in _build_storefront so display windows are openings, not decals on brick.

	var door_gap := 1.6
	var door_center_x := -3.0
	var half_gap := door_gap * 0.5
	var left_wall_end := -STORE_W * 0.5
	var right_wall_end := STORE_W * 0.5
	var left_section_w := (door_center_x - half_gap) - left_wall_end
	var left_section_cx := left_wall_end + left_section_w * 0.5
	var right_section_w := right_wall_end - (door_center_x + half_gap)
	var right_section_cx := (door_center_x + half_gap) + right_section_w * 0.5

	_add_box("FrontDoorHeader", Vector3(door_gap + 0.3, 0.7, 0.22), Vector3(door_center_x, WALL_H - 0.35, FRONT_Z), _wall_mat())

	_add_box("WallLinerBack", Vector3(STORE_W - 0.5, WALL_H, 0.03), Vector3(0, WALL_H * 0.5, -STORE_D * 0.5 + 0.22), _accent_wall_mat())

	# Material breakup strips prevent flat "one texture everywhere" look.
	_add_box("WallStripeBack", Vector3(STORE_W - 0.8, 0.22, 0.05), Vector3(0, 2.45, -STORE_D * 0.5 + 0.28), _door_frame_mat())
	_add_box("BaseTrimBack", Vector3(STORE_W - 0.6, 0.1, 0.06), Vector3(0, 0.05, -STORE_D * 0.5 + 0.28), _door_frame_mat())
	_add_box("BaseTrimLeft", Vector3(0.06, 0.1, STORE_D - 0.6), Vector3(-STORE_W * 0.5 + 0.28, 0.05, 0), _door_frame_mat())
	_add_box("BaseTrimRight", Vector3(0.06, 0.1, STORE_D - 0.6), Vector3(STORE_W * 0.5 - 0.28, 0.05, 0), _door_frame_mat())

# ─── STOREFRONT (WINDOWS + FRONT DOOR) ───

func _build_storefront() -> void:
	var door_center_x := -3.0
	var door_gap := 1.6
	var half_gap := door_gap * 0.5
	var left_wall_end := -STORE_W * 0.5
	var right_wall_end := STORE_W * 0.5
	var left_section_w := (door_center_x - half_gap) - left_wall_end
	var left_section_cx := left_wall_end + left_section_w * 0.5
	var right_section_w := right_wall_end - (door_center_x + half_gap)
	var right_section_cx := (door_center_x + half_gap) + right_section_w * 0.5
	var x_lo_l := left_section_cx - left_section_w * 0.5
	var x_hi_l := left_section_cx + left_section_w * 0.5
	var x_lo_r := right_section_cx - right_section_w * 0.5
	var x_hi_r := right_section_cx + right_section_w * 0.5
	# Real openings through the front facade (same layout as glass below).
	var front_holes: Array = [
		{"x": -5.8, "y": 1.4, "xh": 0.84, "yh": 1.14},
		{"x": -1.2, "y": 1.4, "xh": 0.58, "yh": 1.14},
		{"x": 0.5, "y": 1.4, "xh": 1.58, "yh": 1.14},
		{"x": 3.1, "y": 1.4, "xh": 0.58, "yh": 1.14},
		{"x": 4.5, "y": 1.4, "xh": 1.28, "yh": 1.14},
	]
	_add_pierced_wall_sheet_x_y("FWL", FRONT_Z, WALL_THICK, x_lo_l, x_hi_l, 0.0, WALL_H, _front_holes_in_span(front_holes, x_lo_l, x_hi_l), _wall_mat())
	_add_pierced_wall_sheet_x_y("FWR", FRONT_Z, WALL_THICK, x_lo_r, x_hi_r, 0.0, WALL_H, _front_holes_in_span(front_holes, x_lo_r, x_hi_r), _wall_mat())
	# Glass must sit just *inside* the store from the inner wall face (not buried in the masonry).
	var z_glass := _wall_inner_z_front() - 0.04

	_add_window(Vector3(-5.8, 1.4, z_glass), Vector2(1.6, 2.2))
	_add_window(Vector3(-1.2, 1.4, z_glass), Vector2(1.0, 2.2))
	_add_window(Vector3(0.5, 1.4, z_glass), Vector2(3.0, 2.2))
	_add_window(Vector3(3.1, 1.4, z_glass), Vector2(1.0, 2.2))
	_add_window(Vector3(4.5, 1.4, z_glass), Vector2(2.4, 2.2))

	var z_frame := z_glass - 0.055
	_add_window_frame(Vector3(-5.8, 1.4, z_frame), Vector2(1.7, 2.3))
	_add_window_frame(Vector3(-1.2, 1.4, z_frame), Vector2(1.1, 2.3))
	_add_window_frame(Vector3(0.5, 1.4, z_frame), Vector2(3.1, 2.3))
	_add_window_frame(Vector3(3.1, 1.4, z_frame), Vector2(1.1, 2.3))
	_add_window_frame(Vector3(4.5, 1.4, z_frame), Vector2(2.5, 2.3))

	front_door_glass = MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(1.4, 2.3, 0.06)
	front_door_glass.mesh = door_mesh
	front_door_glass.position = Vector3(door_center_x, 1.25, z_glass + 0.02)
	_front_door_closed_pos = front_door_glass.position
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.86, 0.9, 0.96, 0.08)
	glass_mat.roughness = 0.05
	glass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	front_door_glass.material_override = glass_mat
	add_child(front_door_glass)

	_add_box("DoorFrameL", Vector3(0.08, 2.5, 0.1), Vector3(door_center_x - 0.75, 1.25, z_glass + 0.01), _dark_metal_mat())
	_add_box("DoorFrameR", Vector3(0.08, 2.5, 0.1), Vector3(door_center_x + 0.75, 1.25, z_glass + 0.01), _dark_metal_mat())

	front_door_blocker = _add_collision_box("DoorBlocker", Vector3(1.4, 2.3, 0.16), Vector3(door_center_x, 1.25, z_glass + 0.02))

	# Marquee sits on the *outer* facade so it never reads as a random bar through the glass.
	var z_facade_out := FRONT_Z + WALL_HALF + 0.04
	_add_box("StoreMarquee", Vector3(5.0, 0.5, 0.08), Vector3(0.0, 2.86, z_facade_out), _make_emissive_panel("MARQUEE", Color(0.68, 0.86, 0.8)))

	_add_rain_weather()

# ─── EXTERIOR ───

func _build_exterior() -> void:
	# Ground strips are non-overlapping in Z (plus small Y steps) so looking through the glass
	# does not get asphalt/concrete Z-fighting at grazing angles.
	var y_sw := -0.088
	# Front sidewalk ends before parking Z so the two slabs never occupy the same XZ band.
	_add_box("Sidewalk", Vector3(20.0, 0.12, 3.1), Vector3(0, y_sw, FRONT_Z + 2.45), _concrete_mat())
	_add_box("SidewalkLeft", Vector3(4.0, 0.12, STORE_D + 6.0), Vector3(-STORE_W * 0.5 - 2.0, y_sw - 0.018, 0), _concrete_mat())
	_add_box("SidewalkRight", Vector3(4.0, 0.12, STORE_D + 6.0), Vector3(STORE_W * 0.5 + 2.0, y_sw - 0.018, 0), _concrete_mat())

	for pole_x in [-5.0, 5.0]:
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.08
		cyl.height = 5.0
		pole.mesh = cyl
		pole.position = Vector3(pole_x, 2.5, FRONT_Z + 5.5)
		pole.material_override = _dark_metal_mat()
		add_child(pole)

		var lamp_head := MeshInstance3D.new()
		var head_box := BoxMesh.new()
		head_box.size = Vector3(0.5, 0.14, 0.25)
		lamp_head.mesh = head_box
		lamp_head.position = Vector3(pole_x, 4.8, FRONT_Z + 5.3)
		lamp_head.material_override = _dark_metal_mat()
		add_child(lamp_head)

		var lamp := OmniLight3D.new()
		lamp.position = Vector3(pole_x, 4.6, FRONT_Z + 5.0)
		lamp.omni_range = 18.0
		lamp.light_energy = 1.5
		lamp.light_color = Color(1.0, 0.92, 0.76)
		add_child(lamp)

	_add_box("Dumpster", Vector3(2.0, 1.2, 1.0), Vector3(STORE_W * 0.5 - 1.0, 0.6, -STORE_D * 0.5 - 1.5), _dark_metal_mat())
	_build_easter_egg(Vector3(STORE_W * 0.5 - 0.4, 0.0, -STORE_D * 0.5 - 2.6))

	# Sidewalk bench
	_add_box("BenchSeat", Vector3(1.4, 0.06, 0.4), Vector3(3.5, 0.44, FRONT_Z + 2.2), _wood_mat())
	_add_box("BenchBack", Vector3(1.4, 0.5, 0.06), Vector3(3.5, 0.7, FRONT_Z + 2.0), _wood_mat())
	_add_box("BenchLegL", Vector3(0.06, 0.44, 0.06), Vector3(2.85, 0.22, FRONT_Z + 2.2), _dark_metal_mat())
	_add_box("BenchLegR", Vector3(0.06, 0.44, 0.06), Vector3(4.15, 0.22, FRONT_Z + 2.2), _dark_metal_mat())
	# Sidewalk trash can
	var trash_can := MeshInstance3D.new()
	var tc_mesh := CylinderMesh.new()
	tc_mesh.top_radius = 0.24
	tc_mesh.bottom_radius = 0.2
	tc_mesh.height = 0.7
	trash_can.mesh = tc_mesh
	trash_can.position = Vector3(-4.5, 0.35, FRONT_Z + 2.5)
	trash_can.material_override = _dark_metal_mat()
	add_child(trash_can)
	_add_collision_box("TrashCanCol", Vector3(0.5, 0.7, 0.5), Vector3(-4.5, 0.35, FRONT_Z + 2.5))

	_add_tree_line(-10.0, FRONT_Z + 12.0, 8)
	_add_tree_line(8.0, FRONT_Z + 13.0, 5)

	_add_box("FenceLeft", Vector3(0.06, 1.4, 8.0), Vector3(-STORE_W * 0.5 - 4.5, 0.7, FRONT_Z + 6.0), _dark_metal_mat())
	_add_box("FenceRight", Vector3(0.06, 1.4, 8.0), Vector3(STORE_W * 0.5 + 4.5, 0.7, FRONT_Z + 6.0), _dark_metal_mat())
	_add_box("FenceBack", Vector3(20.0, 1.4, 0.06), Vector3(0, 0.7, FRONT_Z + 10.0), _dark_metal_mat())

	_build_perimeter_exterior()

	_add_collision_box("WorldBoundLeft", Vector3(0.2, 6.0, 40.0), Vector3(-16.0, 3.0, 5.0))
	_add_collision_box("WorldBoundRight", Vector3(0.2, 6.0, 40.0), Vector3(16.0, 3.0, 5.0))
	_add_collision_box("WorldBoundFront", Vector3(36.0, 6.0, 0.2), Vector3(0, 3.0, FRONT_Z + 14.0))
	_add_collision_box("WorldBoundBack", Vector3(36.0, 6.0, 0.2), Vector3(0, 3.0, -STORE_D * 0.5 - 4.0))
	_add_collision_box("StoreExitLock", Vector3(2.0, 2.6, 0.2), Vector3(-3.0, 1.3, FRONT_Z - 0.14))

func _build_perimeter_exterior() -> void:
	# Slightly lower than inner parking slab so coplanar overlap never shares the same depth.
	var y_road := -0.112
	var pad_x := 20.0
	var pad_z := 20.0
	var half_w := STORE_W * 0.5 + pad_x
	var half_d := STORE_D * 0.5 + pad_z
	var seg_x := half_w * 2.0 + 12.0
	var seg_z := half_d * 2.0 + 12.0
	var band := 9.0
	_add_box("PerimRoadFront", Vector3(seg_x, 0.12, band), Vector3(0.0, y_road, half_d + band * 0.5 - 1.5), _asphalt_mat())
	_add_box("PerimRoadBack", Vector3(seg_x, 0.12, band), Vector3(0.0, y_road, -half_d - band * 0.5 + 1.5), _asphalt_mat())
	_add_box("PerimRoadLeft", Vector3(band, 0.12, seg_z), Vector3(-half_w - band * 0.5 + 1.5, y_road, 0.0), _asphalt_mat())
	_add_box("PerimRoadRight", Vector3(band, 0.12, seg_z), Vector3(half_w + band * 0.5 - 1.5, y_road, 0.0), _asphalt_mat())
	# Tight street loop hugging the store footprint so "street all around base" is always visible.
	var tight_y := y_road + 0.01
	var tight_b := 4.2
	var near_w := STORE_W * 0.5 + 7.0
	var near_d := STORE_D * 0.5 + 7.0
	_add_box("StreetLoopFront", Vector3(near_w * 2.0, 0.1, tight_b), Vector3(0.0, tight_y, near_d + tight_b * 0.5), _asphalt_mat())
	_add_box("StreetLoopBack", Vector3(near_w * 2.0, 0.1, tight_b), Vector3(0.0, tight_y, -near_d - tight_b * 0.5), _asphalt_mat())
	_add_box("StreetLoopLeft", Vector3(tight_b, 0.1, near_d * 2.0), Vector3(-near_w - tight_b * 0.5, tight_y, 0.0), _asphalt_mat())
	_add_box("StreetLoopRight", Vector3(tight_b, 0.1, near_d * 2.0), Vector3(near_w + tight_b * 0.5, tight_y, 0.0), _asphalt_mat())
	# Infinite-ground illusion: layered far slabs so the world never hard-ends.
	_add_box("FarGroundA", Vector3(220.0, 0.2, 220.0), Vector3(0.0, y_road - 0.03, 0.0), _asphalt_mat())
	_add_box("FarGroundB", Vector3(340.0, 0.2, 340.0), Vector3(0.0, y_road - 0.055, 0.0), _outside_void_mat())
	_add_box("FarGroundC", Vector3(520.0, 0.2, 520.0), Vector3(0.0, y_road - 0.08, 0.0), _outside_void_mat())

	_add_tree_ring(0.0, 2.2, 15.5, 14, 2.0)
	_add_tree_ring(0.0, 0.0, 22.5, 20, 16.0)
	_add_tree_ring(0.0, -0.5, 30.0, 26, 33.0)
	_add_tree_ring(0.0, -1.0, 37.0, 30, 59.0)
	_add_tree_ring(0.0, -1.8, 44.0, 36, 91.0)
	_add_tree_ring(0.0, -2.2, 52.0, 42, 133.0)
	_add_tree_ring(0.0, -2.8, 61.0, 50, 167.0)
	_add_tree_ring(0.0, -3.6, 72.0, 62, 211.0)
	_add_tree_ring(0.0, -4.8, 86.0, 78, 271.0)
	_add_tree_ring(0.0, -6.2, 102.0, 92, 341.0)
	# Removed alpha haze rings: they could sort through window sightlines as dark panels.

func _build_parking_lot() -> void:
	var y_park := -0.102
	# Starts just past front sidewalk (see _build_exterior) so Z bands never overlap.
	var z_pk := FRONT_Z + 6.6
	_add_box("ParkingLot", Vector3(22.0, 0.11, 5.45), Vector3(0, y_park, z_pk), _asphalt_mat())
	for spot in range(7):
		var sx := -6.0 + float(spot) * 2.4
		_add_box("PLine_%d" % spot, Vector3(0.06, 0.018, 3.0), Vector3(sx, y_park + 0.058, z_pk), _make_paint(Color(0.85, 0.75, 0.2)))
	# Use real installed car-kit assets so the lot reads like an actual place.
	var car_a := _place_model_from_candidates(CAR_BASE, ["sedan-sports.obj", "sedan.obj"], Vector3(-5.4, 0.0, FRONT_Z + 5.45), 184.0, 1.02)
	var car_b := _place_model_from_candidates(CAR_BASE, ["suv-luxury.obj", "suv.obj"], Vector3(1.8, 0.0, FRONT_Z + 5.65), 172.0, 1.02)
	var car_c := _place_model_from_candidates(CAR_BASE, ["taxi.obj", "hatchback.obj", "sedan.obj"], Vector3(5.6, 0.0, FRONT_Z + 5.5), 198.0, 1.0)
	if car_a != null:
		_snap_node_min_y(car_a, 0.0)
	if car_b != null:
		_snap_node_min_y(car_b, 0.0)
	if car_c != null:
		_snap_node_min_y(car_c, 0.0)

func _silhouette_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.04, 0.045, 0.06, 1.0)
	m.roughness = 0.92
	m.metallic = 0.18
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m

func _add_creep_vehicle(node_name: String, pos: Vector3, rot_y_deg: float, scl: float) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees.y = rot_y_deg
	root.scale = Vector3(scl, scl, scl)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.85, 0.42, 4.35)
	body.mesh = bm
	body.position = Vector3(0, 0.36, 0.05)
	body.material_override = _silhouette_mat()
	root.add_child(body)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.68, 0.52, 2.05)
	cab.mesh = cm
	cab.position = Vector3(0, 0.92, -0.32)
	cab.material_override = _silhouette_mat()
	root.add_child(cab)
	var glint := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.55, 0.22, 1.05)
	glint.mesh = gm
	glint.position = Vector3(0, 0.98, -0.28)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.12, 0.18, 0.22, 0.55)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.emission_enabled = true
	gmat.emission = Color(0.25, 0.42, 0.55)
	gmat.emission_energy_multiplier = 0.35
	gmat.roughness = 0.12
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glint.material_override = gmat
	root.add_child(glint)
	var rim := MeshInstance3D.new()
	var rmx := BoxMesh.new()
	rmx.size = Vector3(2.05, 0.08, 4.55)
	rim.mesh = rmx
	rim.position = Vector3(0, 0.12, 0.05)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.02, 0.02, 0.03, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.08, 0.02, 0.02)
	rmat.emission_energy_multiplier = 0.12
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rim.material_override = rmat
	root.add_child(rim)
	add_child(root)

func _add_counter_monitor_glow(monitor_node: Node3D) -> void:
	var screen := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.62, 0.38)
	screen.mesh = pm
	screen.position = Vector3(0.0, 0.46, -0.035)
	screen.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	var sm := StandardMaterial3D.new()
	sm.emission_enabled = true
	sm.emission = Color(0.38, 0.64, 0.9)
	sm.emission_energy_multiplier = 0.75
	sm.albedo_color = Color(0.18, 0.34, 0.5, 0.95)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.08
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	screen.material_override = sm
	monitor_node.add_child(screen)

func _add_counter_monitor_fallback(pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.name = "CounterMonitorFallback"
	root.position = pos
	root.rotation_degrees.y = rot_y
	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.72, 0.5, 0.06)
	frame.mesh = fm
	frame.position = Vector3(0.0, 0.48, 0.0)
	frame.material_override = _make_paint(Color(0.08, 0.1, 0.12))
	root.add_child(frame)
	var screen := MeshInstance3D.new()
	var smesh := PlaneMesh.new()
	smesh.size = Vector2(0.62, 0.38)
	screen.mesh = smesh
	screen.position = Vector3(0.0, 0.49, -0.031)
	screen.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	var smat := StandardMaterial3D.new()
	smat.emission_enabled = true
	smat.emission = Color(0.32, 0.6, 0.88)
	smat.emission_energy_multiplier = 0.8
	smat.albedo_color = Color(0.2, 0.35, 0.52)
	smat.roughness = 0.06
	screen.material_override = smat
	root.add_child(screen)
	var stand := MeshInstance3D.new()
	var st := BoxMesh.new()
	st.size = Vector3(0.08, 0.2, 0.05)
	stand.mesh = st
	stand.position = Vector3(0.0, 0.22, 0.0)
	stand.material_override = _make_paint(Color(0.1, 0.12, 0.16))
	root.add_child(stand)
	add_child(root)

func _build_road() -> void:
	var y_rd := -0.118
	var z_rd := FRONT_Z + 14.125
	_add_box("Road", Vector3(30.0, 0.1, 9.5), Vector3(0, y_rd, z_rd), _asphalt_mat())
	_add_box("Curb", Vector3(22.0, 0.14, 0.22), Vector3(0, -0.074, FRONT_Z + 3.88), _concrete_mat())
	_add_box("LaneDivA", Vector3(5.0, 0.015, 0.12), Vector3(-5.0, y_rd + 0.052, z_rd), _make_paint(Color(0.82, 0.72, 0.2)))
	_add_box("LaneDivB", Vector3(5.0, 0.015, 0.12), Vector3(5.0, y_rd + 0.052, z_rd), _make_paint(Color(0.82, 0.72, 0.2)))

# ─── CHECKOUT (L-shaped counter, gap on left) ───

func _build_checkout() -> void:
	_add_box("CounterFront", Vector3(4.0, COUNTER_Y, 0.6), Vector3(0.5, COUNTER_Y * 0.5, 5.5), _counter_mat())
	_add_box("CounterSide", Vector3(0.6, COUNTER_Y, 2.4), Vector3(-1.7, COUNTER_Y * 0.5, 4.5), _counter_mat())

	_add_box("CounterTop", Vector3(4.1, 0.04, 0.65), Vector3(0.5, COUNTER_Y + 0.02, 5.5), _wood_mat())
	_add_box("CounterTopSide", Vector3(0.65, 0.04, 2.5), Vector3(-1.7, COUNTER_Y + 0.02, 4.5), _wood_mat())

	var counter_screen := _place_model(FURNITURE_OBJ_BASE, "computerScreen.obj", Vector3(0.02, COUNTER_Y + 0.04, 5.31), 180.0, 1.16)
	if counter_screen != null:
		_snap_node_min_y(counter_screen, COUNTER_Y + 0.04)
		_add_counter_monitor_glow(counter_screen)
	var counter_keyboard := _place_model(FURNITURE_OBJ_BASE, "computerKeyboard.obj", Vector3(0.38, COUNTER_Y + 0.04, 5.57), 180.0, 1.0)
	if counter_keyboard != null:
		_snap_node_min_y(counter_keyboard, COUNTER_Y + 0.04)

	_add_box("BackShelf", Vector3(3.6, 2.0, 0.28), Vector3(0.5, 1.0, 4.0), _shelf_mat())

	_build_trauma_kit()

func _build_interior_dress_props() -> void:
	# Swap out empty-feel zones with real props and clutter.
	_place_model(FURNITURE_OBJ_BASE, "bookcaseOpen.obj", Vector3(-6.2, 0.0, 4.5), 180.0, 0.9)
	_place_model(FURNITURE_OBJ_BASE, "cardboardBoxOpen.obj", Vector3(-2.3, 0.0, 4.0), 165.0, 1.1)
	_place_model(FURNITURE_OBJ_BASE, "cardboardBoxOpen.obj", Vector3(-5.9, 0.0, -3.6), 20.0, 1.6)
	_place_model(FURNITURE_OBJ_BASE, "cardboardBoxClosed.obj", Vector3(-5.45, 0.0, -3.05), -15.0, 1.4)

func _build_trauma_kit() -> void:
	trauma_kit_mesh = MeshInstance3D.new()
	trauma_kit_mesh.name = "TraumaKit"
	var kit_mesh := BoxMesh.new()
	kit_mesh.size = Vector3(0.38, 0.14, 0.24)
	trauma_kit_mesh.mesh = kit_mesh
	# Keep the kit visibly on the counter so the objective reads correctly.
	trauma_kit_mesh.position = Vector3(-0.8, COUNTER_Y + 0.08, 4.85)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.15, 0.12)
	mat.roughness = 0.75
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	trauma_kit_mesh.material_override = mat
	add_child(trauma_kit_mesh)

# ─── AISLES (middle shelf focus) ───

func _build_aisles() -> void:
	# Keep side aisles present for realism; objective marker still targets center aisle.
	_add_gondola("AisleA", Vector3(-2.8, 0.0, 0.0), 4.4, 0.72, 0)
	_add_gondola("AisleB", Vector3(2.2, 0.0, 0.0), 4.4, 0.72, 40)
	_add_gondola("AisleCenter", Vector3(-0.2, 0.0, -2.1), 3.8, 0.7, 88)
	_add_wall_rack("LeftRack", Vector3(-STORE_W * 0.5 + 0.45, 0.0, -6.6), 2.2, false, 120)
	_add_wall_rack("RightRack", Vector3(STORE_W * 0.5 - 0.45, 0.0, -6.6), 2.2, true, 160)

func _build_side_windows() -> void:
	# Side windows line up with pierced side-wall openings.
	var inner_r := _wall_inner_x_right()
	var inner_l := _wall_inner_x_left()
	for win_z in [4.6, 1.8, -1.2]:
		_add_side_window(Vector3(inner_r - 0.03, 1.72, win_z), Vector2(2.2, 1.5))
	for win_z in [3.8, 1.0, -2.0]:
		_add_side_window(Vector3(inner_l + 0.03, 1.72, win_z), Vector2(2.2, 1.5))

# ─── COOLERS (back wall) ───

func _build_coolers() -> void:
	for i in range(4):
		var x := -4.0 + float(i) * 2.6
		_place_model(FURNITURE_BASE, "kitchenFridge.glb", Vector3(x, 0.0, -STORE_D * 0.5 + 0.6), 0.0, 1.4)

	_add_box("CoolerSign", Vector3(8.0, 0.4, 0.06), Vector3(-1.0, 2.5, -STORE_D * 0.5 + 0.3), _make_emissive_panel("COLD DRINKS & DAIRY", Color(0.4, 0.75, 0.95)))
	# Frost strip along cooler base for condensation look
	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = Color(0.78, 0.85, 0.92, 0.35)
	frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_mat.roughness = 0.15
	frost_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_add_visual_box("FrostStrip", Vector3(9.0, 0.08, 0.04), Vector3(-1.0, 0.04, -STORE_D * 0.5 + 0.75), frost_mat)
	# Cooler interior glow strips between units
	for ci in range(3):
		var glow := MeshInstance3D.new()
		var glow_mesh := BoxMesh.new()
		glow_mesh.size = Vector3(0.03, 1.6, 0.03)
		glow.mesh = glow_mesh
		glow.position = Vector3(-2.7 + float(ci) * 2.6, 0.9, -STORE_D * 0.5 + 0.55)
		var glow_mat := StandardMaterial3D.new()
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(0.45, 0.65, 0.85)
		glow_mat.emission_energy_multiplier = 0.4
		glow_mat.albedo_color = Color(0.3, 0.45, 0.6)
		glow.material_override = glow_mat
		add_child(glow)
	# Cooler glass doors and metallic separators for a real-store look.
	for i in range(4):
		var x := -4.0 + float(i) * 2.6
		var door := MeshInstance3D.new()
		var door_mesh := BoxMesh.new()
		door_mesh.size = Vector3(1.0, 2.0, 0.02)
		door.mesh = door_mesh
		door.position = Vector3(x, 1.02, -STORE_D * 0.5 + 1.32)
		var door_mat := StandardMaterial3D.new()
		door_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		door_mat.albedo_color = Color(0.76, 0.86, 0.94, 0.2)
		door_mat.roughness = 0.04
		door_mat.metallic = 0.05
		door_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		door_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		door_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		door.material_override = door_mat
		add_child(door)
		_add_box("CoolerDoorFrame_%d" % i, Vector3(1.06, 2.08, 0.03), Vector3(x, 1.04, -STORE_D * 0.5 + 1.34), _dark_metal_mat())

func _build_medical_wall_displays() -> void:
	# Interior detail: wall-mounted medical poster panels only.
	_add_medical_poster(Vector3(6.7, 1.85, 2.2), Vector2(1.1, 1.4), Color(0.85, 0.96, 1.0), "BURN CARE")
	_add_medical_poster(Vector3(6.7, 1.85, 0.35), Vector2(1.1, 1.4), Color(0.98, 0.9, 0.9), "EMERGENCY")
	_add_medical_poster(Vector3(6.7, 1.85, -1.5), Vector2(1.1, 1.4), Color(0.9, 0.95, 0.86), "FIRST AID")

func restock_burn_care_display() -> void:
	if _burn_restock_done:
		return
	_burn_restock_done = true
	# Fill middle gondola shelf (not wall/window shelf).
	var restock_items: Array[String] = [
		"carton.obj", "can-small.obj", "can.obj", "soda-bottle.obj", "carton.obj",
	]
	for i in range(restock_items.size()):
		var z := -2.72 + float(i) * 0.38
		var y := 0.62
		var x := -0.02
		var item := restock_items[i]
		var placed := _place_model(FOOD_OBJ_BASE, item, Vector3(x, y, z), 90.0 + float((i * 11) % 23), 0.7)
		if placed != null:
			_snap_node_min_y(placed, y)
	_add_decal(Vector3(-0.02, 0.62, -1.96), Vector2(0.42, 0.1), Color(0.95, 0.95, 0.95, 0.24), Vector3(-90, 0, 0))

func _restock_back_counter_shelf() -> void:
	var shelf_items: Array[String] = [
		"can.obj", "carton.obj", "soda-bottle.obj", "bottle-oil.obj",
		"can-small.obj", "soda-can.obj", "bag.obj", "carton.obj",
	]
	# Keep this shelf readable and semi-empty (real store back counter, not fully packed display).
	for row in range(2):
		for col in range(3):
			var idx := row * 4 + col
			if (row == 0 and col == 1) or (row == 1 and col == 2):
				continue
			var item := shelf_items[idx % shelf_items.size()]
			var p := Vector3(-0.75 + float(col) * 0.48, 0.42 + float(row) * 0.58, 4.12)
			var placed := _place_model(FOOD_OBJ_BASE, item, p, float(17 * idx % 360), 0.72 + float(idx % 2) * 0.05)
			if placed != null:
				_snap_node_min_y(placed, p.y)
			if placed == null:
				_add_visual_box(
					"BackShelfFill_%d_%d" % [row, col],
					Vector3(0.09, 0.11, 0.06),
					p,
					_make_paint(Color(0.82, 0.88, 0.92) if idx % 2 == 0 else Color(0.88, 0.82, 0.76))
				)

# ─── STOCKROOM ───

func _build_stockroom() -> void:
	# Re-open a clean stockroom entrance with a wide pass-through.
	_add_box("StockDividerLeft", Vector3(0.95, WALL_H, 0.22), Vector3(1.35, WALL_H * 0.5, -5.5), _wall_mat())
	_add_box("StockDividerRight", Vector3(3.3, WALL_H, 0.22), Vector3(4.62, WALL_H * 0.5, -5.5), _wall_mat())
	_add_box("StockLeftWall", Vector3(0.22, WALL_H, 4.0), Vector3(0.85, WALL_H * 0.5, -7.3), _wall_mat())
	_add_box("StockRightWall", Vector3(0.22, WALL_H, 4.0), Vector3(6.15, WALL_H * 0.5, -7.3), _wall_mat())
	_add_box("StockCeiling", Vector3(5.5, 0.14, 4.0), Vector3(3.5, WALL_H, -7.3), _ceiling_mat())
	stockroom_door = null
	_stockroom_door_blocker = null
	_add_box("StockDoorFrame_L", Vector3(0.08, 2.5, 0.08), Vector3(1.85, 1.25, -5.38), _dark_metal_mat())
	_add_box("StockDoorFrame_R", Vector3(0.08, 2.5, 0.08), Vector3(3.15, 1.25, -5.38), _dark_metal_mat())
	_add_box("StockDoorLintel", Vector3(1.34, 0.09, 0.09), Vector3(2.5, 2.45, -5.38), _door_frame_mat())
	# Build an actual sliding stockroom door so the "open door" objective has a real state change.
	var stock_door := MeshInstance3D.new()
	stock_door.name = "StockDoor"
	var stock_door_mesh := BoxMesh.new()
	stock_door_mesh.size = Vector3(1.22, 2.22, 0.07)
	stock_door.mesh = stock_door_mesh
	stock_door.position = Vector3(2.5, 1.11, -5.42)
	_stockroom_door_closed_pos = stock_door.position
	var stock_door_mat := StandardMaterial3D.new()
	stock_door_mat.albedo_color = Color(0.32, 0.35, 0.4)
	stock_door_mat.roughness = 0.42
	stock_door_mat.metallic = 0.34
	stock_door_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	stock_door.material_override = stock_door_mat
	add_child(stock_door)
	stockroom_door = stock_door
	_stockroom_door_opened = false
	_stockroom_door_blocker = _add_collision_box("StockDoorBlocker", Vector3(1.22, 2.2, 0.14), _stockroom_door_closed_pos)

	# Keep stockroom flush using the shell back wall only; add actual back window glass/frame.
	var z_glass := _wall_inner_z_back() + 0.035
	_stockroom_window_center = Vector3(5.0, 1.62, z_glass)
	_add_window(_stockroom_window_center, Vector2(1.6, 1.45))
	_add_window_frame(_stockroom_window_center + Vector3(0.0, 0.0, -0.05), Vector2(1.72, 1.56))

	var stock_box_closed := _place_model(FURNITURE_BASE, "cardboardBoxClosed.glb", Vector3(2.3, 0.0, -8.0), 12.0, 1.1)
	if stock_box_closed != null:
		_snap_node_min_y(stock_box_closed, 0.0)
		_make_loose_prop_dynamic(stock_box_closed, 1.4)
	var stock_box_open := _place_model(FURNITURE_BASE, "cardboardBoxOpen.glb", Vector3(3.4, 0.0, -7.5), -8.0, 1.0)
	if stock_box_open != null:
		_snap_node_min_y(stock_box_open, 0.0)
		_make_loose_prop_dynamic(stock_box_open, 1.1)

	var stock_light := OmniLight3D.new()
	stock_light.position = Vector3(3.5, 2.5, -7.3)
	stock_light.omni_range = 7.0
	stock_light.light_energy = 1.0
	stock_light.light_color = Color(0.68, 0.76, 0.88)
	add_child(stock_light)
	flicker_lights.append(stock_light)
	_build_restock_supply_tote()

func _build_restock_supply_tote() -> void:
	var tote := Node3D.new()
	tote.name = "RestockSupplyTote"
	tote.position = Vector3(3.15, 0.0, -6.15)
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.52, 0.26, 0.34)
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.14, 0.0)
	body.material_override = _make_paint(Color(0.16, 0.2, 0.26))
	tote.add_child(body)
	var lid := MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.5, 0.03, 0.32)
	lid.mesh = lid_mesh
	lid.position = Vector3(0.0, 0.285, 0.0)
	lid.material_override = _make_paint(Color(0.22, 0.28, 0.36))
	tote.add_child(lid)
	var mark := MeshInstance3D.new()
	var mark_mesh := BoxMesh.new()
	mark_mesh.size = Vector3(0.16, 0.08, 0.01)
	mark.mesh = mark_mesh
	mark.position = Vector3(0.0, 0.16, 0.176)
	mark.material_override = _make_paint(Color(0.8, 0.14, 0.1))
	tote.add_child(mark)
	add_child(tote)
	restock_supply_tote = tote
	_restock_supply_taken = false

func pickup_restock_supply() -> void:
	if _restock_supply_taken or restock_supply_tote == null:
		return
	_restock_supply_taken = true
	var tw := create_tween()
	tw.tween_property(restock_supply_tote, "position", restock_supply_tote.position + Vector3(0.0, 0.2, 0.0), 0.12)
	tw.tween_property(restock_supply_tote, "scale", Vector3(0.92, 0.92, 0.92), 0.1)
	await tw.finished
	restock_supply_tote.visible = false

func _build_break_in_aftermath() -> void:
	# Keep aftermath restrained and readable.
	var aft_box_open := _place_model(FURNITURE_BASE, "cardboardBoxOpen.glb", Vector3(4.0, 0.0, -7.3), 24.0, 1.0)
	if aft_box_open != null:
		_snap_node_min_y(aft_box_open, 0.0)
		_make_loose_prop_dynamic(aft_box_open, 1.2)
	var aft_box_closed := _place_model(FURNITURE_BASE, "cardboardBoxClosed.glb", Vector3(4.9, 0.0, -8.7), -12.0, 1.0)
	if aft_box_closed != null:
		_snap_node_min_y(aft_box_closed, 0.0)
		_make_loose_prop_dynamic(aft_box_closed, 1.2)
	var aft_can := _place_model(FOOD_BASE, "can-small.glb", Vector3(4.45, 0.03, -8.25), 12.0, 0.9)
	if aft_can != null:
		_snap_node_min_y(aft_can, 0.03)
		_make_loose_prop_dynamic(aft_can, 0.35)
	var aft_mug := _place_model(FOOD_BASE, "mug.glb", Vector3(4.85, 0.03, -8.65), -30.0, 0.9)
	if aft_mug != null:
		_snap_node_min_y(aft_mug, 0.03)
		_make_loose_prop_dynamic(aft_mug, 0.45)
	var aft_oil := _place_model(FOOD_BASE, "bottle-oil.glb", Vector3(2.2, 0.03, -7.95), 110.0, 0.95)
	if aft_oil != null:
		_snap_node_min_y(aft_oil, 0.03)
		_make_loose_prop_dynamic(aft_oil, 0.5)
	for si in range(4):
		var sx := 4.62 + float(si % 2) * 0.18
		var sz := -8.92 + float(si / 2) * 0.18
		var shard := _add_visual_box("StockDebris_%d" % si, Vector3(0.05, 0.03, 0.03), Vector3(sx, 0.02, sz), _make_paint(Color(0.7, 0.8, 0.9)))
		_make_loose_prop_dynamic(shard, 0.12)

# ─── CEILING LIGHTS ───

func _build_ceiling_lights() -> void:
	# Front zone: warmer and brighter to silhouette arrivals at the door.
	for x in [-4.8, -1.8, 1.2]:
		_add_light_fixture(Vector3(x, WALL_H - 0.08, 5.8), Color(1.0, 0.9, 0.72), 2.1, 1.05, false)
	# Aisles: colder and dimmer for tension and readability.
	for x in [-3.5, 0.0, 3.5]:
		_add_light_fixture(Vector3(x, WALL_H - 0.08, 1.2), Color(0.8, 0.88, 0.95), 1.45, 0.66, true)
		_add_light_fixture(Vector3(x, WALL_H - 0.08, -3.3), Color(0.76, 0.86, 0.94), 1.35, 0.58, true)

func _add_light_fixture(pos: Vector3, tone: Color, emission_energy: float, light_energy: float, can_flicker: bool) -> void:
	var fixture := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.4, 0.04, 0.36)
	fixture.mesh = mesh
	fixture.position = pos
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = tone
	mat.emission_energy_multiplier = emission_energy
	mat.albedo_color = tone * 0.92
	fixture.material_override = mat
	add_child(fixture)

	var light := OmniLight3D.new()
	light.position = fixture.position + Vector3(0, -0.2, 0)
	light.omni_range = 9.0
	light.light_energy = light_energy
	light.light_color = tone
	add_child(light)
	if can_flicker:
		flicker_lights.append(light)

# ─── GRIME ───

func _build_grime() -> void:
	# Entrance area — tracked-in dirt and scuff marks
	_add_decal(Vector3(-1.0, 0.01, 5.2), Vector2(1.5, 0.4), Color(0.14, 0.12, 0.1, 0.18))
	_add_decal(Vector3(-3.2, 0.01, 7.6), Vector2(1.8, 1.2), Color(0.1, 0.09, 0.08, 0.22))
	_add_decal(Vector3(-2.8, 0.01, 6.8), Vector2(0.7, 0.35), Color(0.12, 0.1, 0.08, 0.3))
	# Coffee stain near checkout
	_add_decal(Vector3(1.2, 0.01, 5.6), Vector2(0.35, 0.3), Color(0.18, 0.1, 0.05, 0.4))
	_add_decal(Vector3(1.35, 0.01, 5.45), Vector2(0.15, 0.12), Color(0.2, 0.12, 0.06, 0.35))
	# Aisle scuff marks
	_add_decal(Vector3(-2.6, 0.01, -0.5), Vector2(0.6, 0.15), Color(0.08, 0.08, 0.08, 0.25))
	_add_decal(Vector3(2.4, 0.01, 1.2), Vector2(0.5, 0.12), Color(0.08, 0.08, 0.08, 0.22))
	_add_decal(Vector3(0.0, 0.01, -1.8), Vector2(0.7, 0.18), Color(0.06, 0.06, 0.06, 0.2))
	# Floor crack near coolers
	_add_visual_box("CoolerCrackA", Vector3(1.6, 0.01, 0.04), Vector3(-2.0, 0.006, -7.5), _make_paint(Color(0.04, 0.04, 0.04)))
	_add_visual_box("CoolerCrackB", Vector3(0.04, 0.01, 0.6), Vector3(-1.6, 0.006, -7.35), _make_paint(Color(0.04, 0.04, 0.04)))
	# Blood near stockroom transition
	_add_visual_box("StockTransitionBloodA", Vector3(0.9, 0.012, 0.3), Vector3(2.5, 0.006, -5.0), _make_paint(Color(0.25, 0.04, 0.03)))
	_add_visual_box("StockTransitionBloodB", Vector3(0.22, 0.012, 0.18), Vector3(1.8, 0.006, -4.6), _make_paint(Color(0.3, 0.04, 0.03)))
	# Water stain from cooler leak
	_add_decal(Vector3(-3.5, 0.01, -8.2), Vector2(0.6, 0.4), Color(0.15, 0.18, 0.2, 0.14))
	# Old yellowed stain near wall
	_add_decal(Vector3(5.8, 0.01, -2.0), Vector2(0.5, 0.4), Color(0.22, 0.18, 0.08, 0.18))

# ─── STORE SIGNS & LABELS ───

func _build_store_signs() -> void:
	# Use physical sign cards instead of floaty Label3D text.
	_add_box("StaffSignPanel", Vector3(0.9, 0.28, 0.05), Vector3(2.5, 2.25, -5.12), _make_emissive_panel("STAFF", Color(0.72, 0.2, 0.18)))
	var z_facade_out := FRONT_Z + WALL_HALF + 0.04
	_add_box("OpenSignPanel", Vector3(0.7, 0.35, 0.07), Vector3(-5.3, 1.8, z_facade_out), _make_emissive_panel("OPEN", Color(0.15, 0.65, 0.28)))

	# Aisle sign cards mounted over cooler bays.
	for i in range(4):
		_add_box("AisleSign_%d" % i, Vector3(1.5, 0.2, 0.02), Vector3(-4.2 + float(i) * 2.8, 2.1, -STORE_D * 0.5 + 0.33), _make_paint(Color(0.26, 0.3, 0.36)))

	# Remove floating dollar labels; use tiny shelf-edge card strips instead.
	for gi in range(3):
		var gx: float = -2.8 if gi == 0 else (2.2 if gi == 1 else -0.2)
		for shelf_i in range(2):
			_add_box(
				"ShelfEdgeCard_%d_%d" % [gi, shelf_i],
				Vector3(0.2, 0.03, 0.006),
				Vector3(gx + 0.35, 0.24 + float(shelf_i) * 0.38, -0.58 + float(gi) * 0.4),
				_make_paint(Color(0.86, 0.82, 0.62))
			)

# ─── INTERIOR DETAIL PROPS ───

func _build_interior_detail_props() -> void:
	# Wall clock above checkout
	var clock_face := MeshInstance3D.new()
	var clock_mesh := CylinderMesh.new()
	clock_mesh.top_radius = 0.22
	clock_mesh.bottom_radius = 0.22
	clock_mesh.height = 0.04
	clock_face.mesh = clock_mesh
	clock_face.position = Vector3(0.5, 2.55, 3.82)
	clock_face.rotation_degrees = Vector3(90, 0, 0)
	var clock_mat := StandardMaterial3D.new()
	clock_mat.albedo_color = Color(0.92, 0.92, 0.88)
	clock_mat.roughness = 0.4
	clock_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	clock_face.material_override = clock_mat
	add_child(clock_face)
	var clock_rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.19
	rim_mesh.outer_radius = 0.23
	clock_rim.mesh = rim_mesh
	clock_rim.position = Vector3(0.5, 2.55, 3.82)
	clock_rim.rotation_degrees = Vector3(90, 0, 0)
	clock_rim.material_override = _dark_metal_mat()
	add_child(clock_rim)
	_add_box("ClockFaceMark", Vector3(0.14, 0.01, 0.03), Vector3(0.5, 2.55, 3.79), _make_paint(Color(0.18, 0.18, 0.2)))

	# "WET FLOOR" sign — triangular fold-out
	_add_box("WetFloorBase", Vector3(0.3, 0.45, 0.04), Vector3(-0.4, 0.22, 2.4), _make_paint(Color(0.92, 0.82, 0.12)))
	_add_box("WetFloorSide", Vector3(0.04, 0.45, 0.2), Vector3(-0.26, 0.22, 2.4), _make_paint(Color(0.92, 0.82, 0.12)))
	_add_box("WetFloorStripe", Vector3(0.2, 0.08, 0.01), Vector3(-0.4, 0.28, 2.42), _make_paint(Color(0.1, 0.1, 0.1)))

	# Floor mat near front door
	_add_box("FloorMat", Vector3(1.6, 0.02, 0.9), Vector3(-3.0, 0.01, FRONT_Z - 0.6), _make_paint(Color(0.08, 0.08, 0.1)))
	# Smashable inside props for sword easter egg.
	var smash_a := _add_box("SmashCrateA", Vector3(0.34, 0.34, 0.34), Vector3(3.1, 0.17, -3.8), _make_paint(Color(0.42, 0.28, 0.16)))
	var smash_b := _add_box("SmashCrateB", Vector3(0.28, 0.28, 0.28), Vector3(3.5, 0.14, -3.55), _make_paint(Color(0.46, 0.3, 0.18)))
	var smash_c := _add_box("SmashCanStack", Vector3(0.2, 0.42, 0.2), Vector3(-1.8, 0.21, 1.5), _make_paint(Color(0.6, 0.62, 0.66)))
	_make_loose_prop_dynamic(smash_a, 1.8)
	_make_loose_prop_dynamic(smash_b, 1.5)
	_make_loose_prop_dynamic(smash_c, 0.9)
	_register_breakable(smash_a)
	_register_breakable(smash_b)
	_register_breakable(smash_c)

	# Bulletin board on left wall
	_add_box("BulletinBoard", Vector3(0.04, 0.7, 0.9), Vector3(-STORE_W * 0.5 + 0.28, 1.65, 3.0), _make_paint(Color(0.4, 0.28, 0.15)))
	_add_box("BulletinFrame", Vector3(0.02, 0.74, 0.94), Vector3(-STORE_W * 0.5 + 0.3, 1.65, 3.0), _dark_metal_mat())
	for note_i in range(4):
		var note := MeshInstance3D.new()
		var note_mesh := PlaneMesh.new()
		note_mesh.size = Vector2(0.12 + float(note_i % 2) * 0.04, 0.1 + float(note_i % 3) * 0.03)
		note.mesh = note_mesh
		note.rotation_degrees = Vector3(0, 90, float(note_i * 8 - 12))
		var nz := 2.7 + float(note_i) * 0.18
		note.position = Vector3(-STORE_W * 0.5 + 0.26, 1.55 + float(note_i % 2) * 0.2, nz)
		var note_colors: Array[Color] = [Color(0.95, 0.92, 0.55), Color(0.55, 0.85, 0.95), Color(0.95, 0.65, 0.55), Color(0.75, 0.95, 0.65)]
		var nmat := StandardMaterial3D.new()
		nmat.albedo_color = note_colors[note_i]
		nmat.roughness = 0.85
		nmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		note.material_override = nmat
		add_child(note)

# ─── STOCKROOM ATMOSPHERE ───

func _build_stockroom_atmosphere() -> void:
	# Red emergency light in stockroom ceiling
	var emergency_fixture := MeshInstance3D.new()
	var ef_mesh := BoxMesh.new()
	ef_mesh.size = Vector3(0.15, 0.06, 0.15)
	emergency_fixture.mesh = ef_mesh
	emergency_fixture.position = Vector3(2.0, WALL_H - 0.08, -7.8)
	var ef_mat := StandardMaterial3D.new()
	ef_mat.emission_enabled = true
	ef_mat.emission = Color(0.85, 0.08, 0.05)
	ef_mat.emission_energy_multiplier = 1.4
	ef_mat.albedo_color = Color(0.6, 0.05, 0.03)
	emergency_fixture.material_override = ef_mat
	add_child(emergency_fixture)
	var emergency_light := OmniLight3D.new()
	emergency_light.position = Vector3(2.0, WALL_H - 0.2, -7.8)
	emergency_light.omni_range = 4.5
	emergency_light.light_energy = 0.35
	emergency_light.light_color = Color(0.9, 0.12, 0.08)
	add_child(emergency_light)
	flicker_lights.append(emergency_light)

	# Keep floor clean/flush to avoid panel-like artifacts in stockroom.

	# Removed extra ceiling pipes that could read as dark bars.

	# Breaker panel on stockroom wall: real visible parts with stateful switches.
	_place_model(FURNITURE_OBJ_BASE, "paneling.obj", Vector3(1.02, 0.0, -6.7), 90.0, 0.72, false)
	_add_visual_box("BreakerPanel", Vector3(0.56, 0.72, 0.06), Vector3(1.05, 1.42, -6.7), _dark_metal_mat())
	_breaker_panel_door = _add_visual_box("BreakerDoor", Vector3(0.48, 0.62, 0.03), Vector3(1.05, 1.42, -6.66), _make_paint(Color(0.22, 0.23, 0.27)))
	_breaker_switches.clear()
	_breaker_switches.append(_add_visual_box("BreakerSwitchA", Vector3(0.05, 0.14, 0.02), Vector3(0.94, 1.47, -6.63), _make_paint(Color(0.82, 0.1, 0.08))))
	_breaker_switches.append(_add_visual_box("BreakerSwitchB", Vector3(0.05, 0.14, 0.02), Vector3(1.05, 1.47, -6.63), _make_paint(Color(0.84, 0.82, 0.2))))
	_breaker_switches.append(_add_visual_box("BreakerSwitchC", Vector3(0.05, 0.14, 0.02), Vector3(1.16, 1.47, -6.63), _make_paint(Color(0.2, 0.8, 0.26))))
	_add_visual_box("BreakerWarningStripe", Vector3(0.34, 0.06, 0.01), Vector3(1.05, 1.71, -6.62), _make_paint(Color(0.9, 0.24, 0.14)))
	_add_collision_box("BreakerPanelCol", Vector3(0.62, 0.8, 0.2), Vector3(1.05, 1.42, -6.66))
	reset_breaker_sequence()

# ─── MARKERS ───

func _build_markers() -> void:
	# First task now targets the middle gondola shelf.
	stocking_marker = _mk_marker(Vector3(-0.2, 0.0, -2.05))
	# Keep this slightly forward so first-task progression never gets blocked by door collision.
	stockroom_marker = _mk_marker(Vector3(2.5, 0.0, -4.05))
	# Dedicated handle marker so the "open stockroom door" interaction lines up with the physical door.
	stockroom_door_marker = _mk_marker(Vector3(2.5, 0.0, -5.12))
	stock_clue_marker_a = _mk_marker(Vector3(5.0, 0.0, -8.9))
	stock_clue_marker_b = _mk_marker(Vector3(2.1, 0.0, -8.0))
	stock_clue_marker_c = _mk_marker(Vector3(4.3, 0.0, -7.1))
	# Marker sits at breaker panel face, not mid-room.
	breaker_marker = _mk_marker(Vector3(1.35, 0.0, -6.7))
	# Keep sword at the side of stockroom entrance, not centered in the doorway.
	sword_marker = _mk_marker(Vector3(0.96, 0.0, -5.96))
	# Counter marker stays behind the register; customer marker is clearly in front of the counter.
	counter_marker = _mk_marker(Vector3(-1.15, 0.0, 5.05))
	customer_target = _mk_marker(Vector3(-2.45, 0.0, 6.65))
	customer_spawn_a = _mk_marker(Vector3(-3.05, 0.0, FRONT_Z - 0.18))
	customer_spawn_b = _mk_marker(Vector3(-2.75, 0.0, FRONT_Z - 0.45))
	intro_outside_marker = _mk_marker(Vector3(-3.1, 0.0, 8.2))
	intro_inside_marker = _mk_marker(Vector3(-2.85, 0.0, 4.8))
	# A dedicated cutscene pocket outside the store avoids clipping the player into the real parked car meshes.
	escape_car_camera_marker = _mk_marker(Vector3(-8.35, 0.0, FRONT_Z + 3.65))
	escape_car_look_marker = _mk_marker(Vector3(-8.35, 0.0, FRONT_Z + 6.7))
	ending_choice_counter = _mk_marker(Vector3(-0.5, 0.0, 5.3))
	ending_choice_stockroom = _mk_marker(Vector3(2.5, 0.0, -4.8))
	ending_choice_exit = _mk_marker(Vector3(-3.0, 0.0, FRONT_Z - 0.5))
	# Glowing floor tiles so the three endings are obvious without reading a wall of text.
	var mat_counter := StandardMaterial3D.new()
	mat_counter.albedo_color = Color(0.92, 0.48, 0.2, 0.62)
	mat_counter.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_counter.emission_enabled = true
	mat_counter.emission = Color(0.88, 0.35, 0.12)
	mat_counter.emission_energy_multiplier = 0.65
	mat_counter.roughness = 0.55
	ending_hint_counter = _add_visual_box(
		"EndingHintCounter", Vector3(1.35, 0.03, 1.35), ending_choice_counter.position + Vector3(0, 0.02, 0), mat_counter
	)
	var mat_stock := StandardMaterial3D.new()
	mat_stock.albedo_color = Color(0.22, 0.42, 0.92, 0.62)
	mat_stock.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_stock.emission_enabled = true
	mat_stock.emission = Color(0.18, 0.38, 0.95)
	mat_stock.emission_energy_multiplier = 0.62
	mat_stock.roughness = 0.55
	ending_hint_stock = _add_visual_box(
		"EndingHintStock", Vector3(1.35, 0.03, 1.35), ending_choice_stockroom.position + Vector3(0, 0.02, 0), mat_stock
	)
	var mat_exit := StandardMaterial3D.new()
	mat_exit.albedo_color = Color(0.28, 0.88, 0.42, 0.62)
	mat_exit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_exit.emission_enabled = true
	mat_exit.emission = Color(0.2, 0.82, 0.38)
	mat_exit.emission_energy_multiplier = 0.58
	mat_exit.roughness = 0.55
	ending_hint_exit = _add_visual_box(
		"EndingHintExit", Vector3(1.35, 0.03, 1.35), ending_choice_exit.position + Vector3(0, 0.02, 0), mat_exit
	)
	set_ending_choice_hints_visible(false)

func _build_stockroom_clue_visuals() -> void:
	# Clues are simple, normal-size props only.
	var fy := 0.03
	# Clue A
	_add_clue_blood_pool(stock_clue_marker_a.position + Vector3(0.05, fy, 0.03), 0.2)
	var shard_a := _add_visual_box("ClueShardA", Vector3(0.08, 0.05, 0.05), stock_clue_marker_a.position + Vector3(0.08, 0.03, 0.06), _make_paint(Color(0.72, 0.82, 0.92)))
	_make_loose_prop_dynamic(shard_a, 0.25)
	# Clue B
	var clue_crate := _add_visual_box("ClueCrateB", Vector3(0.16, 0.14, 0.14), stock_clue_marker_b.position + Vector3(0.07, 0.07, -0.04), _make_paint(Color(0.4, 0.26, 0.16)))
	_make_loose_prop_dynamic(clue_crate, 0.8)
	var clue_can := _add_visual_box("ClueCanB", Vector3(0.05, 0.08, 0.05), stock_clue_marker_b.position + Vector3(-0.04, 0.04, 0.08), _make_paint(Color(0.58, 0.6, 0.64)))
	_make_loose_prop_dynamic(clue_can, 0.3)
	# Clue C
	_add_visual_box("ClueMountC", Vector3(0.26, 0.045, 0.18), stock_clue_marker_c.position + Vector3(0.05, 0.022, 0.06), _dark_metal_mat())
	var chain_c := _add_visual_box("ClueChainC", Vector3(0.12, 0.03, 0.02), stock_clue_marker_c.position + Vector3(-0.04, 0.025, -0.03), _make_paint(Color(0.55, 0.55, 0.58)))
	_make_loose_prop_dynamic(chain_c, 0.35)
	_add_clue_blood_pool(stock_clue_marker_c.position + Vector3(-0.05, fy, 0.02), 0.16)
	_add_visual_box("ClueTagA", Vector3(0.08, 0.02, 0.08), stock_clue_marker_a.position + Vector3(-0.16, 0.01, -0.12), _make_paint(Color(0.92, 0.78, 0.18)))
	_add_visual_box("ClueTagB", Vector3(0.08, 0.02, 0.08), stock_clue_marker_b.position + Vector3(-0.18, 0.01, 0.12), _make_paint(Color(0.92, 0.78, 0.18)))
	_add_visual_box("ClueTagC", Vector3(0.08, 0.02, 0.08), stock_clue_marker_c.position + Vector3(0.16, 0.01, 0.12), _make_paint(Color(0.92, 0.78, 0.18)))

func _build_easter_egg_sword() -> void:
	var root := Node3D.new()
	root.name = "EasterSwordPickup"
	root.position = Vector3(0.96, 0.04, -5.96)
	root.rotation_degrees = Vector3(0.0, -78.0, 12.0)
	# Blade
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 1.05, 0.03)
	blade.mesh = bm
	blade.position = Vector3(0.0, 0.52, 0.0)
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.78, 0.83, 0.92)
	blade_mat.roughness = 0.24
	blade_mat.metallic = 0.7
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(0.08, 0.12, 0.16)
	blade_mat.emission_energy_multiplier = 0.22
	blade.material_override = blade_mat
	root.add_child(blade)
	var tip := MeshInstance3D.new()
	var tip_mesh := BoxMesh.new()
	tip_mesh.size = Vector3(0.03, 0.12, 0.02)
	tip.mesh = tip_mesh
	tip.position = Vector3(0.0, 1.1, 0.0)
	tip.rotation_degrees.x = 24.0
	tip.material_override = blade_mat
	root.add_child(tip)
	# Hilt
	var hilt := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.2, 0.05, 0.05)
	hilt.mesh = hm
	hilt.position = Vector3(0.0, 0.02, 0.0)
	hilt.material_override = _dark_metal_mat()
	root.add_child(hilt)
	# Glow nub so players can find it in low light.
	var gem := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.03
	gm.height = 0.06
	gem.mesh = gm
	gem.position = Vector3(0.0, -0.06, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.1, 0.85, 0.68)
	gmat.emission_enabled = true
	gmat.emission = Color(0.1, 0.88, 0.7)
	gmat.emission_energy_multiplier = 1.4
	gmat.roughness = 0.4
	gem.material_override = gmat
	root.add_child(gem)
	add_child(root)
	easter_sword_pickup = root
	_easter_sword_taken = false

func pickup_easter_sword() -> void:
	if _easter_sword_taken or easter_sword_pickup == null:
		return
	_easter_sword_taken = true
	var tw := create_tween()
	tw.tween_property(easter_sword_pickup, "position", easter_sword_pickup.position + Vector3(0.0, 0.35, 0.0), 0.12)
	tw.parallel().tween_property(easter_sword_pickup, "scale", Vector3(0.02, 0.02, 0.02), 0.12)
	await tw.finished
	easter_sword_pickup.visible = false

func has_easter_sword() -> bool:
	return _easter_sword_taken

func try_sword_hit(origin: Vector3, direction: Vector3) -> bool:
	var dir := direction.normalized()
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + dir * 5.0)
	ray.collide_with_areas = false
	ray.collide_with_bodies = true
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		var collider := hit.get("collider") as Node
		if collider != null:
			var hit_node := collider as Node3D
			if hit_node != null:
				# Break registered props cleanly; otherwise nudge dynamic bodies.
				for b in _breakable_nodes:
					if b == null or not is_instance_valid(b):
						continue
					if b == hit_node or b.is_ancestor_of(hit_node) or hit_node.is_ancestor_of(b):
						var twb := create_tween()
						twb.tween_property(b, "scale", Vector3(0.01, 0.01, 0.01), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
						twb.tween_callback(b.queue_free)
						_spawn_sword_hit_debris(hit.get("position", hit_node.global_position), dir)
						return true
				if collider is RigidBody3D:
					var rb := collider as RigidBody3D
					rb.apply_impulse(dir * 2.8 + Vector3.UP * 1.0)
					_spawn_sword_hit_debris(hit.get("position", rb.global_position), dir)
					return true

	var best: Node3D
	var best_score := -INF
	for n in _breakable_nodes:
		if n == null or not is_instance_valid(n) or not n.visible:
			continue
		var to := n.global_position - origin
		var dist := to.length()
		if dist > 7.0:
			continue
		var dot := dir.dot(to.normalized())
		if dot < 0.62:
			continue
		var score := dot * 3.5 - dist * 0.1
		if score > best_score:
			best_score = score
			best = n
	if best == null:
		return false
	var tw := create_tween()
	tw.tween_property(best, "scale", Vector3(0.01, 0.01, 0.01), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(best.queue_free)
	_spawn_sword_hit_debris(best.global_position, dir)
	return true

func _register_breakable(node: Node3D) -> void:
	if node == null:
		return
	_breakable_nodes.append(node)

func _spawn_sword_hit_debris(pos: Vector3, direction: Vector3) -> void:
	var body := RigidBody3D.new()
	body.position = pos + Vector3(0.0, 0.2, 0.0)
	body.mass = 0.35
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 0.08)
	mesh.mesh = bm
	mesh.material_override = _make_paint(Color(0.46, 0.44, 0.42))
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.08, 0.08, 0.08)
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body.linear_velocity = direction.normalized() * 3.2 + Vector3(0.0, 2.4, 0.0)
	var ttl := get_tree().create_timer(2.4)
	ttl.timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.queue_free()
	)

func _toggle_runtime_visualizer() -> void:
	_viz_enabled = not _viz_enabled
	if not _viz_enabled:
		if _viz_overlay_root != null:
			_viz_overlay_root.queue_free()
			_viz_overlay_root = null
		return
	_build_runtime_visualizer_overlay()

func _build_runtime_visualizer_overlay() -> void:
	if _viz_overlay_root != null:
		_viz_overlay_root.queue_free()
	_viz_overlay_root = Node3D.new()
	_viz_overlay_root.name = "RuntimeVisualizerOverlay"
	add_child(_viz_overlay_root)
	for child in get_children():
		if not (child is MeshInstance3D):
			continue
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var aabb := mi.mesh.get_aabb()
		var size := aabb.size
		# Highlight suspicious thin geometry that can read as black rectangles.
		if size.y > 0.03 and size.z > 0.03:
			continue
		var marker := MeshInstance3D.new()
		var marker_mesh := BoxMesh.new()
		marker_mesh.size = Vector3(maxf(size.x, 0.08), maxf(size.y, 0.08), maxf(size.z, 0.08))
		marker.mesh = marker_mesh
		marker.global_position = mi.global_position
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.2, 0.15, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		marker.material_override = mat
		_viz_overlay_root.add_child(marker)

func _mk_marker(pos: Vector3) -> Node3D:
	var m := Node3D.new()
	m.position = pos
	add_child(m)
	return m

# ─── GUIDE BEACON ───

func _build_guide_beacon() -> void:
	guide_beacon = MeshInstance3D.new()
	guide_beacon.visible = false
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.35
	mesh.bottom_radius = 0.35
	mesh.height = 0.06
	guide_beacon.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.5, 0.82)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.5)
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.22
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guide_beacon.material_override = mat
	add_child(guide_beacon)

	guide_light = OmniLight3D.new()
	guide_light.visible = false
	guide_light.omni_range = 6.0
	guide_light.light_energy = 1.5
	guide_light.light_color = Color(1.0, 0.9, 0.68)
	add_child(guide_light)

	var beacon_pillar := MeshInstance3D.new()
	beacon_pillar.name = "GuidePillar"
	beacon_pillar.visible = false
	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = 0.05
	pillar_mesh.bottom_radius = 0.05
	pillar_mesh.height = 1.35
	beacon_pillar.mesh = pillar_mesh
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(1.0, 0.88, 0.5, 0.42)
	pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar_mat.emission_enabled = true
	pillar_mat.emission = Color(1.0, 0.82, 0.45)
	pillar_mat.emission_energy_multiplier = 0.9
	beacon_pillar.material_override = pillar_mat
	guide_beacon.add_child(beacon_pillar)

func set_guide_target(target: Node3D) -> void:
	guide_target = target
	var vis := target != null
	if guide_beacon != null:
		guide_beacon.visible = vis
		var gmat := guide_beacon.material_override as StandardMaterial3D
		if gmat != null:
			if _power_blackout and target == breaker_marker:
				gmat.albedo_color = Color(0.95, 0.24, 0.2, 0.88)
				gmat.emission = Color(0.95, 0.2, 0.16)
				gmat.emission_energy_multiplier = 1.25
			else:
				gmat.albedo_color = Color(1.0, 0.82, 0.5, 0.82)
				gmat.emission = Color(1.0, 0.82, 0.5)
				gmat.emission_energy_multiplier = 0.85
		var pillar := guide_beacon.get_node_or_null("GuidePillar")
		if pillar != null:
			# Vertical pillar + low light reads as a random dark column in the narrow stock hall.
			var stock_hall := vis and target != null and target.global_position.z < -4.2
			pillar.visible = vis and not stock_hall
			var pmesh := pillar as MeshInstance3D
			if pmesh != null:
				var pmat := pmesh.material_override as StandardMaterial3D
				if pmat != null:
					if _power_blackout and target == breaker_marker:
						pmat.albedo_color = Color(0.9, 0.2, 0.18, 0.55)
						pmat.emission = Color(0.95, 0.2, 0.18)
						pmat.emission_energy_multiplier = 1.15
					else:
						pmat.albedo_color = Color(1.0, 0.88, 0.5, 0.42)
						pmat.emission = Color(1.0, 0.82, 0.45)
						pmat.emission_energy_multiplier = 0.9
	if guide_light != null:
		guide_light.visible = vis
		if _power_blackout and target == breaker_marker:
			guide_light.light_color = Color(1.0, 0.28, 0.2)
			guide_light.light_energy = 3.1
			guide_light.omni_range = 8.4
		else:
			guide_light.light_color = Color(1.0, 0.9, 0.68)
			guide_light.light_energy = 1.5
			guide_light.omni_range = 6.0

func clear_guide_target() -> void:
	set_guide_target(null)

func set_ending_choice_hints_visible(active: bool) -> void:
	for hint in [ending_hint_counter, ending_hint_stock, ending_hint_exit]:
		if hint != null:
			hint.visible = active

func set_power_blackout(active: bool) -> void:
	_power_blackout = active
	if active:
		reset_breaker_sequence()
	for light in flicker_lights:
		if is_instance_valid(light):
			light.visible = not active
	var dlg := _dialogue_layer()
	if dlg != null:
		if active:
			dlg.set_horror_post(true)
			dlg.play_blackout_sting()
		else:
			dlg.set_horror_post(false)
			dlg.set_tape_profile("mild")
	var we := _world_environment()
	if we != null and we.has_method("set_blackout_mode"):
		we.set_blackout_mode(active)
	if _rain_particles != null:
		_rain_particles.local_coords = false
		if active:
			_rain_particles.amount = 380
			_rain_particles.speed_scale = 0.55
			(_rain_particles.process_material as ParticleProcessMaterial).color = Color(0.45, 0.5, 0.58, 0.18)
		else:
			_rain_particles.amount = 720
			_rain_particles.speed_scale = 1.0
			(_rain_particles.process_material as ParticleProcessMaterial).color = Color(0.7, 0.78, 0.88, 0.35)
	if active:
		_blackout_amb_tick = 0.35
		if guide_target != null:
			set_guide_target(guide_target)
	else:
		for light in flicker_lights:
			if is_instance_valid(light):
				light.visible = true
		if guide_target != null:
			set_guide_target(guide_target)

func reset_breaker_sequence() -> void:
	_breaker_reset_index = 0
	for i in range(_breaker_switches.size()):
		var sw := _breaker_switches[i]
		if sw == null:
			continue
		sw.rotation_degrees.x = 0.0
		sw.position.y = 1.47
		sw.material_override = _make_paint(Color(0.38, 0.08, 0.08))
	if _breaker_panel_door != null:
		_breaker_panel_door.rotation_degrees = Vector3.ZERO

func advance_breaker_reset_step() -> int:
	# Returns remaining flips required after this interaction.
	if _breaker_reset_index >= 3:
		return 0
	var idx := _breaker_reset_index
	var sw := _breaker_switches[idx] if idx < _breaker_switches.size() else null
	if sw != null:
		sw.rotation_degrees.x = -24.0
		sw.position.y = 1.43
		sw.material_override = _make_paint(Color(0.2, 0.84, 0.28))
	_breaker_reset_index += 1
	if _breaker_reset_index >= 3 and _breaker_panel_door != null:
		_breaker_panel_door.rotation_degrees.y = -22.0
	return maxi(0, 3 - _breaker_reset_index)

# ─── DOOR OPERATIONS ───

func open_front_door() -> void:
	if front_door_glass == null or _front_door_opened:
		return
	_front_door_opened = true
	var open_pos := _front_door_closed_pos + Vector3(1.6, 0.0, 0.0)
	var tween := create_tween()
	tween.tween_property(front_door_glass, "position", open_pos, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if front_door_blocker:
		tween.parallel().tween_property(front_door_blocker, "position", open_pos, 0.42)
	await tween.finished

func close_front_door() -> void:
	if front_door_glass == null or not _front_door_opened:
		return
	var tween := create_tween()
	tween.tween_property(front_door_glass, "position", _front_door_closed_pos, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if front_door_blocker:
		tween.parallel().tween_property(front_door_blocker, "position", _front_door_closed_pos, 0.28)
	await tween.finished
	_front_door_opened = false

func unlock_front_door() -> void:
	var lock := get_node_or_null("StoreExitLock")
	if lock:
		lock.queue_free()

func open_stockroom_door() -> void:
	if stockroom_door == null or _stockroom_door_opened:
		return
	_stockroom_door_opened = true
	var open_pos := _stockroom_door_closed_pos + Vector3(1.35, 0.0, 0.0)
	var tween := create_tween()
	tween.tween_property(stockroom_door, "position", open_pos, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(stockroom_door, "rotation_degrees:y", -2.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _stockroom_door_blocker:
		tween.parallel().tween_property(_stockroom_door_blocker, "position", open_pos, 0.7)
	await tween.finished

func pickup_trauma_kit() -> void:
	if trauma_kit_mesh == null or _trauma_kit_taken:
		return
	_trauma_kit_taken = true
	var tween := create_tween()
	tween.tween_property(trauma_kit_mesh, "position", trauma_kit_mesh.position + Vector3(0.0, 0.3, 0.0), 0.16)
	tween.tween_property(trauma_kit_mesh, "scale", Vector3(0.01, 0.01, 0.01), 0.16)
	await tween.finished
	trauma_kit_mesh.visible = false

func pulse_lights() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_msec()
	# First quick flicker
	for light in flicker_lights:
		light.visible = false
	await get_tree().create_timer(0.05 + rng.randf_range(0.0, 0.04)).timeout
	for light in flicker_lights:
		light.visible = true
	await get_tree().create_timer(0.03 + rng.randf_range(0.0, 0.03)).timeout
	# Second flicker — only some lights come back
	for light in flicker_lights:
		light.visible = rng.randf() > 0.6
	await get_tree().create_timer(0.08 + rng.randf_range(0.0, 0.06)).timeout
	# Brief total darkness for tension
	for light in flicker_lights:
		light.visible = false
	await get_tree().create_timer(0.18 + rng.randf_range(0.0, 0.22)).timeout
	# Stagger recovery — lights return one by one
	for light in flicker_lights:
		light.visible = true
		await get_tree().create_timer(0.02 + rng.randf_range(0.0, 0.03)).timeout
	# Dim some lights to half energy briefly
	var dimmed: Array[OmniLight3D] = []
	for light in flicker_lights:
		if rng.randf() > 0.5:
			dimmed.append(light)
			light.light_energy *= 0.4
	await get_tree().create_timer(0.12 + rng.randf_range(0.0, 0.08)).timeout
	for light in dimmed:
		if is_instance_valid(light):
			light.light_energy /= 0.4

# ─── HELPERS ───

func _add_box(node_name: String, size: Vector3, pos: Vector3, material: Material) -> Node3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	var mesh_inst := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh_inst.mesh = bm
	mesh_inst.material_override = material
	body.add_child(mesh_inst)
	add_child(body)
	return body

func _add_clue_blood_pool(center: Vector3, radius: float) -> void:
	var pool := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 0.88
	cyl.height = 0.06
	pool.mesh = cyl
	pool.position = center + Vector3(0, 0.03, 0)
	pool.rotation_degrees = Vector3(90, float((int(center.x * 31) ^ int(center.z * 17)) % 360), 0)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.46, 0.06, 0.05, 0.95)
	pm.roughness = 0.88
	pm.metallic = 0.02
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pool.material_override = pm
	add_child(pool)

func _add_visual_box(node_name: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mesh_inst.mesh = bm
	mesh_inst.position = pos
	mesh_inst.material_override = material
	add_child(mesh_inst)
	return mesh_inst

func _add_child_visual_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mesh_inst.mesh = bm
	mesh_inst.position = pos
	mesh_inst.material_override = material
	parent.add_child(mesh_inst)
	return mesh_inst

func _add_collision_box(node_name: String, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	add_child(body)
	return body

func _make_loose_prop_dynamic(prop: Node3D, mass := 1.0) -> void:
	if prop == null:
		return
	var bounds_var: Variant = _collect_bounds(prop, Transform3D.IDENTITY)
	if bounds_var == null:
		return
	var bounds := bounds_var as AABB
	if bounds.size.length() <= 0.001:
		return
	var world_tf := prop.global_transform
	var parent := prop.get_parent()
	if parent != null:
		parent.remove_child(prop)
	var body := RigidBody3D.new()
	body.name = "%s_RB" % prop.name
	body.global_transform = world_tf
	body.mass = mass
	body.gravity_scale = 1.0
	body.linear_damp = 1.4
	body.angular_damp = 2.2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size
	shape.shape = box
	shape.position = bounds.position + bounds.size * 0.5
	body.add_child(shape)
	body.add_child(prop)
	if prop is Node3D:
		(prop as Node3D).transform = Transform3D.IDENTITY
	add_child(body)

func _add_side_window(pos: Vector3, size: Vector2) -> void:
	var on_right := pos.x > 0.0
	var offset_x := -0.018 if on_right else 0.018
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.012, size.y, size.x)
	glass.mesh = gm
	glass.position = pos + Vector3(offset_x, 0.0, 0.0)
	var glass_mat := StandardMaterial3D.new()
	# Semi-transparent glass for proper window readability.
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.86, 0.9, 0.96, 0.08)
	glass_mat.roughness = 0.05
	glass_mat.metallic = 0.0
	glass_mat.emission_enabled = false
	glass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	glass.material_override = glass_mat
	add_child(glass)
	var fm := _make_paint(Color(0.44, 0.48, 0.54))
	# Keep only thin top/bottom trim to avoid residual dark rectangle artifacts.
	_add_box("SWinT_%s" % str(pos), Vector3(0.04, 0.03, size.x + 0.05), pos + Vector3(offset_x, size.y * 0.5 + 0.018, 0.0), fm)
	_add_box("SWinB_%s" % str(pos), Vector3(0.04, 0.03, size.x + 0.05), pos + Vector3(offset_x, -size.y * 0.5 - 0.018, 0.0), fm)

func _add_window(pos: Vector3, size: Vector2) -> void:
	var pane := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, 0.012)
	pane.mesh = mesh
	pane.position = pos
	var mat := StandardMaterial3D.new()
	# Semi-transparent front glass.
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.88, 0.92, 0.98, 0.09)
	mat.roughness = 0.05
	mat.emission_enabled = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	pane.material_override = mat
	add_child(pane)

func _add_window_frame(pos: Vector3, size: Vector2) -> void:
	_add_box("WinFrame_T_%s" % str(pos), Vector3(size.x + 0.06, 0.05, 0.1), Vector3(pos.x, pos.y + size.y * 0.5, pos.z), _dark_metal_mat())
	_add_box("WinFrame_B_%s" % str(pos), Vector3(size.x + 0.06, 0.05, 0.1), Vector3(pos.x, pos.y - size.y * 0.5, pos.z), _dark_metal_mat())
	_add_box("WinFrame_L_%s" % str(pos), Vector3(0.05, size.y + 0.06, 0.1), Vector3(pos.x - size.x * 0.5, pos.y, pos.z), _dark_metal_mat())
	_add_box("WinFrame_R_%s" % str(pos), Vector3(0.05, size.y + 0.06, 0.1), Vector3(pos.x + size.x * 0.5, pos.y, pos.z), _dark_metal_mat())

func _add_decal(pos: Vector3, size: Vector2, color: Color, rot_deg := Vector3(-90, 0, 0)) -> void:
	var stain := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	stain.mesh = mesh
	# Lift floor decals slightly to avoid z-fighting flicker with the floor mesh.
	var final_pos := pos
	if rot_deg.x <= -89.0 and absf(rot_deg.y) < 1.0 and absf(rot_deg.z) < 1.0:
		final_pos.y += 0.02
	stain.position = final_pos
	stain.rotation_degrees = rot_deg
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.render_priority = 1
	stain.material_override = mat
	add_child(stain)

func _add_medical_poster(pos: Vector3, size: Vector2, tint: Color, title: String) -> void:
	var poster := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	poster.mesh = pm
	poster.position = pos
	poster.rotation_degrees = Vector3(0, 90, 0)
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	for y in range(256):
		for x in range(256):
			if x < 12 or x > 244 or y < 12 or y > 244:
				img.set_pixel(x, y, Color(0.1, 0.12, 0.14, 1))
			elif y > 48 and y < 60:
				img.set_pixel(x, y, Color(0.22, 0.35, 0.48, 1))
			elif y > 74 and y < 82 and x > 28 and x < 220:
				img.set_pixel(x, y, Color(0.4, 0.48, 0.56, 1))
			elif y > 108 and y < 116 and x > 28 and x < 220:
				img.set_pixel(x, y, Color(0.4, 0.48, 0.56, 1))
			elif y > 142 and y < 150 and x > 28 and x < 220:
				img.set_pixel(x, y, Color(0.4, 0.48, 0.56, 1))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.88
	poster.material_override = mat
	add_child(poster)

func _add_gondola(node_name: String, pos: Vector3, length: float, depth: float, seed_base: int) -> void:
	for pi in range(4):
		var pz := -length * 0.5 + float(pi) * (length / 3.0)
		_add_box("%sPost%d" % [node_name, pi], Vector3(0.04, 1.7, 0.04), pos + Vector3(0, 0.85, pz), _shelf_mat())
	var spine := MeshInstance3D.new()
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.02, 1.7, length)
	spine.mesh = sp_mesh
	spine.position = pos + Vector3(0, 0.85, 0)
	spine.material_override = _shelf_mat()
	add_child(spine)
	# Thin lip on each shelf edge instead of tall opaque panels
	for layer in range(3):
		var y := 0.22 + float(layer) * 0.38
		_add_box("%sShelf%d" % [node_name, layer], Vector3(depth, 0.04, length), pos + Vector3(0, y, 0), _shelf_mat())
		var lip := MeshInstance3D.new()
		var lip_mesh := BoxMesh.new()
		lip_mesh.size = Vector3(depth + 0.04, 0.03, length)
		lip.mesh = lip_mesh
		lip.position = pos + Vector3(0, y + 0.035, 0)
		lip.material_override = _shelf_mat()
		add_child(lip)
		for side in [-1, 1]:
			for slot in range(4):
				# Start shift with empty aisles; first-task restock only fills the burn-care shelf.
				continue

func _add_wall_rack(node_name: String, pos: Vector3, length: float, right_side: bool, seed_base: int) -> void:
	var x_off := -0.15 if right_side else 0.15
	_add_box("%sBack" % node_name, Vector3(0.04, 1.8, length), pos + Vector3(0, 0.9, 0), _shelf_mat())
	for layer in range(3):
		var y := 0.22 + float(layer) * 0.38
		_add_box("%sShelf%d" % [node_name, layer], Vector3(0.32, 0.04, length), pos + Vector3(x_off, y, 0), _shelf_mat())
		for slot in range(4):
			# Start shift with empty wall racks.
			continue

func _place_food_item(pos: Vector3, seed: int) -> void:
	var foods: Array[String] = [
		"can-small.obj", "can.obj", "soda-can.obj", "carton.obj",
		"can-small.obj", "can.obj", "carton.obj", "soda-can.obj",
	]
	var idx := seed % foods.size()
	var filename: String = foods[idx]
	var placed := _place_model(FOOD_OBJ_BASE, filename, pos + Vector3(0.0, 0.02, 0.0), float(seed * 19 % 360), 0.46 + float(seed % 2) * 0.05)
	if placed != null:
		# Prevent floating/phasing shelf props by snapping each item onto the shelf plane.
		_snap_node_min_y(placed, pos.y + 0.02)
		return

func _add_tree_line(start_x: float, z: float, count: int) -> void:
	var tree_models: Array[String] = [
		"tree_pineTallD_detailed.obj",
		"tree_simple.obj",
		"tree_tall.obj",
		"tree_thin.obj",
		"tree_small.obj",
		"tree_plateau.obj",
		"tree_pineRoundD.obj",
		"tree_pineDefaultB.obj",
	]
	for i in range(count):
		var x := start_x + float(i) * 2.5
		var tree_z := z + sin(float(i) * 1.8) * 0.5
		var tree_scale := 1.25 + float(i % 3) * 0.15
		var filename := tree_models[i % tree_models.size()]
		var inst := _place_model_from_candidates(
			NATURE_BASE,
			[filename, "tree_tall.obj", "tree_simple.obj", "tree_small.obj"],
			Vector3(x, 0.0, tree_z),
			float((i * 47) % 360),
			tree_scale
		)
		if inst != null and i % 2 == 0:
			_register_breakable(inst)

func _add_tree_ring(cx: float, cz: float, radius: float, count: int, phase: float) -> void:
	var tree_models: Array[String] = [
		"tree_pineTallD_detailed.obj",
		"tree_simple_dark.obj",
		"tree_tall_dark.obj",
		"tree_thin_dark.obj",
		"tree_small_dark.obj",
		"tree_plateau_dark.obj",
		"tree_pineRoundC.obj",
		"tree_pineRoundD.obj",
	]
	for i in range(count):
		var ang := TAU * (float(i) + phase * 0.01) / float(count)
		var jitter := 0.4 * sin(float(i) * 2.7 + phase)
		var x := cx + cos(ang) * (radius + jitter)
		var z := cz + sin(ang) * (radius + jitter)
		var tree_scale := 1.15 + float(i % 4) * 0.12
		var filename := tree_models[i % tree_models.size()]
		var inst := _place_model_from_candidates(
			NATURE_BASE,
			[filename, "tree_tall_dark.obj", "tree_tall.obj", "tree_simple_dark.obj", "tree_simple.obj"],
			Vector3(x, 0.0, z),
			float((i * 41 + int(phase)) % 360),
			tree_scale
		)
		if inst != null and i % 3 == 0:
			_register_breakable(inst)

func _make_tree_card_texture() -> Texture2D:
	if _tree_card_tex != null:
		return _tree_card_tex
	var img := Image.create(256, 512, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(512):
		var t := float(y) / 511.0
		var half_w := int(8 + sin((1.0 - t) * PI) * 70 + (1.0 - t) * 20)
		var cx := 128
		for x in range(max(0, cx - half_w), min(255, cx + half_w)):
			var edge: float = absf(float(x - cx)) / float(max(1, half_w))
			var a := clampf(1.0 - edge * 1.2, 0.0, 1.0)
			var col := Color(0.04, 0.1 + t * 0.12, 0.05, a)
			img.set_pixel(x, y, col)
	for y in range(360, 512):
		for x in range(118, 138):
			img.set_pixel(x, y, Color(0.12, 0.08, 0.05, 1.0))
	_tree_card_tex = ImageTexture.create_from_image(img)
	return _tree_card_tex

func _add_tree_billboard(pos: Vector3, scl: float, seed_val: int) -> void:
	var tex := _make_tree_card_texture()
	for k in range(2):
		var tree := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2((2.4 + float(seed_val % 4) * 0.25) * scl, (4.8 + float(seed_val % 5) * 0.35) * scl)
		tree.mesh = pm
		tree.position = pos + Vector3(0, pm.size.y * 0.5, 0)
		tree.rotation_degrees = Vector3(0, float(seed_val * 27 + k * 90), 0)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = tex
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.alpha_scissor_threshold = 0.3
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		tree.material_override = mat
		add_child(tree)
		if k == 0:
			_register_breakable(tree)

func show_window_stalker(duration := 0.55) -> void:
	if _window_stalker == null:
		var root := Node3D.new()
		root.name = "WindowStalker"
		# Spawn relative to the actual stockroom window so it never ends up
		# out-of-bounds after layout tweaks.
		var p0 := _stockroom_window_center
		if p0 == Vector3.ZERO:
			# Backward-compatible fallback (previous hardcoded placement).
			p0 = Vector3(5.05, 1.14, -9.34)
		# Keep scare actor inside the stockroom side of the back wall seam.
		p0 += Vector3(-0.16, -0.38, 0.18)
		root.position = p0
		var body := MeshInstance3D.new()
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.18
		body_mesh.height = 0.9
		body.mesh = body_mesh
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color(0.08, 0.08, 0.1, 1.0)
		body_mat.roughness = 0.92
		body_mat.emission_enabled = true
		body_mat.emission = Color(0.1, 0.14, 0.18)
		body_mat.emission_energy_multiplier = 0.8
		body.material_override = body_mat
		root.add_child(body)
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.13
		head_mesh.height = 0.26
		head.mesh = head_mesh
		head.position = Vector3(0.0, 0.55, 0.0)
		head.material_override = body_mat
		root.add_child(head)
		for eye_x in [-0.04, 0.04]:
			var eye := MeshInstance3D.new()
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.015
			eye_mesh.height = 0.03
			eye.mesh = eye_mesh
			eye.position = Vector3(eye_x, 0.56, 0.11)
			var eye_mat := StandardMaterial3D.new()
			eye_mat.emission_enabled = true
			eye_mat.emission = Color(1.0, 0.12, 0.12)
			eye_mat.emission_energy_multiplier = 1.6
			eye_mat.albedo_color = Color(0.8, 0.1, 0.1)
			eye.material_override = eye_mat
			root.add_child(eye)
		root.visible = false
		add_child(root)
		_window_stalker = root
	var p0 := Vector3(5.05, 1.14, -9.34)
	if _stockroom_window_center != Vector3.ZERO:
		p0 = _stockroom_window_center + Vector3(-0.16, -0.38, 0.18)
	var p1 := p0 + Vector3(0.0, 0.08, -0.08)
	var p2 := p0 + Vector3(0.0, -0.16, 0.14)
	var p_flee := p2 + Vector3(0.55, -0.18, -1.35)
	_stalker_active = true
	_window_stalker.visible = true
	_window_stalker.position = p0
	_window_stalker.scale = Vector3.ONE
	var tween := create_tween()
	tween.tween_property(_window_stalker, "position", p1, duration * 0.45)
	tween.tween_interval(duration * 0.3)
	tween.tween_property(_window_stalker, "position", p2, duration * 0.25)
	# Clear "runs away" read: slide off the glass into darkness and shrink out.
	tween.tween_property(_window_stalker, "position", p_flee, duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_window_stalker, "scale", Vector3(0.08, 0.08, 0.08), duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	_window_stalker.visible = false
	_window_stalker.scale = Vector3.ONE
	_stalker_active = false

func show_outside_watcher(duration := 1.0) -> void:
	if _window_stalker == null:
		await show_window_stalker(0.01)
	if _window_stalker == null:
		return
	_stalker_active = true
	_window_stalker.visible = true
	_window_stalker.scale = Vector3(1.08, 1.22, 1.02)
	var zf := FRONT_Z + 0.74
	var wpath: Array[Vector3] = [
		Vector3(-6.1, 1.22, zf),
		Vector3(-3.4, 1.18, zf + 0.01),
		Vector3(-0.8, 1.24, zf),
		Vector3(1.6, 1.14, zf + 0.015),
		Vector3(4.2, 1.08, zf),
		Vector3(6.0, 1.06, zf + 0.01),
	]
	_window_stalker.position = wpath[0]
	var tw := create_tween()
	tw.set_parallel(false)
	var seg := maxf(duration / float(max(wpath.size() - 1, 1)), 0.12)
	for i in range(1, wpath.size()):
		tw.tween_property(_window_stalker, "position", wpath[i], seg * 0.92).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(duration * 0.06)
	var peek := wpath[-1] + Vector3(0.35, -0.28, 0.12)
	tw.tween_property(_window_stalker, "position", peek, seg * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var flee := peek + Vector3(-2.6, -0.35, 0.55)
	tw.tween_property(_window_stalker, "position", flee, seg * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_window_stalker, "scale", Vector3(0.06, 0.06, 0.06), seg * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_window_stalker.visible = false
	_window_stalker.scale = Vector3.ONE
	_stalker_active = false

func get_escape_car_camera_position() -> Vector3:
	if escape_car_camera_marker != null:
		return escape_car_camera_marker.global_position
	return Vector3(-8.35, 0.0, FRONT_Z + 3.65)

func get_escape_car_look_point() -> Vector3:
	if escape_car_look_marker != null:
		return escape_car_look_marker.global_position + Vector3(0.0, 1.58, 0.0)
	return Vector3(-8.35, 1.58, FRONT_Z + 6.7)

func show_escape_car_scene(active := true) -> void:
	_build_escape_car_scene()
	if _escape_car_scene != null:
		_escape_car_scene.visible = active
	if not active and _escape_car_stalker != null:
		_escape_car_stalker.visible = false
		_escape_car_stalker_active = false

func set_escape_cinematic_mode(active: bool) -> void:
	var we := _world_environment()
	if we != null and we.has_method("set_escape_mode"):
		we.set_escape_mode(active)
	if _rain_particles == null:
		return
	_rain_particles.local_coords = false
	if active:
		_rain_particles.amount = 1600
		_rain_particles.speed_scale = 1.35
		var pm_active := _rain_particles.process_material as ParticleProcessMaterial
		if pm_active != null:
			pm_active.color = Color(0.62, 0.72, 0.86, 0.55)
	else:
		_rain_particles.amount = 720
		_rain_particles.speed_scale = 1.0
		var pm_idle := _rain_particles.process_material as ParticleProcessMaterial
		if pm_idle != null:
			pm_idle.color = Color(0.7, 0.78, 0.88, 0.35)

func show_car_jumpscare(duration := 0.95) -> void:
	_build_escape_car_scene()
	if _escape_car_scene == null or _escape_car_stalker == null:
		return
	_escape_car_scene.visible = true
	_escape_car_stalker_active = true
	_escape_car_stalker.visible = true
	_escape_car_stalker.position = Vector3(0.46, 1.06, 2.45)
	_escape_car_stalker.scale = Vector3(0.72, 0.72, 0.72)
	var face_light := _escape_car_stalker.get_node_or_null("FaceLight") as OmniLight3D
	if face_light != null:
		face_light.visible = true
		face_light.light_energy = 7.5
	var tw := create_tween()
	tw.tween_property(_escape_car_stalker, "position", Vector3(0.0, 1.08, 1.18), duration * 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_escape_car_stalker, "scale", Vector3(1.48, 1.48, 1.48), duration * 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if face_light != null:
		tw.parallel().tween_property(face_light, "light_energy", 10.5, duration * 0.18)
	tw.tween_interval(duration * 0.12)
	tw.tween_property(_escape_car_stalker, "position", Vector3(-0.95, 0.82, 2.75), duration * 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_escape_car_stalker, "scale", Vector3(0.08, 0.08, 0.08), duration * 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if face_light != null:
		tw.parallel().tween_property(face_light, "light_energy", 0.0, duration * 0.46)
	await tw.finished
	if face_light != null:
		face_light.visible = false
	_escape_car_stalker.visible = false
	_escape_car_stalker.scale = Vector3.ONE
	_escape_car_stalker_active = false

func _build_escape_car_scene() -> void:
	if _escape_car_scene != null:
		return
	var root := Node3D.new()
	root.name = "EscapeCarEndingScene"
	root.position = get_escape_car_camera_position()
	root.visible = false
	add_child(root)
	_escape_car_scene = root

	var dash_mat := _make_paint(Color(0.025, 0.029, 0.036))
	var trim_mat := _make_paint(Color(0.075, 0.082, 0.096))
	var rubber_mat := _make_paint(Color(0.008, 0.009, 0.012))
	var glass_mat := _make_transparent_paint(Color(0.34, 0.47, 0.58, 0.24), true)
	var rain_mat := _make_transparent_paint(Color(0.76, 0.86, 1.0, 0.38), true)
	var glow_mat := _make_emissive_panel("ESCAPE", Color(0.68, 0.88, 1.0))
	var red_glow_mat := _make_emissive_panel("BRAKE", Color(0.95, 0.08, 0.05))

	_add_child_visual_box(root, "EscapeDashboard", Vector3(2.55, 0.22, 0.62), Vector3(0.0, 1.08, 0.72), dash_mat)
	_add_child_visual_box(root, "EscapeDashLip", Vector3(2.7, 0.08, 0.16), Vector3(0.0, 1.22, 1.02), trim_mat)
	_add_child_visual_box(root, "EscapeHoodWet", Vector3(2.85, 0.08, 1.55), Vector3(0.0, 0.88, 2.08), _make_paint(Color(0.025, 0.035, 0.045)))
	_add_child_visual_box(root, "EscapeWindshieldGlass", Vector3(2.5, 1.18, 0.025), Vector3(0.0, 1.68, 1.34), glass_mat)
	_add_child_visual_box(root, "EscapeWindshieldTopFrame", Vector3(2.66, 0.08, 0.08), Vector3(0.0, 2.31, 1.32), rubber_mat)
	_add_child_visual_box(root, "EscapeWindshieldBottomFrame", Vector3(2.66, 0.08, 0.08), Vector3(0.0, 1.05, 1.33), rubber_mat)
	_add_child_visual_box(root, "EscapeWindshieldLeftPillar", Vector3(0.08, 1.28, 0.09), Vector3(-1.32, 1.68, 1.33), rubber_mat)
	_add_child_visual_box(root, "EscapeWindshieldRightPillar", Vector3(0.08, 1.28, 0.09), Vector3(1.32, 1.68, 1.33), rubber_mat)
	_add_child_visual_box(root, "EscapeRearviewMirror", Vector3(0.48, 0.1, 0.05), Vector3(0.0, 2.04, 1.06), trim_mat)
	_add_child_visual_box(root, "EscapeMirrorStem", Vector3(0.04, 0.24, 0.035), Vector3(0.0, 1.91, 1.07), rubber_mat)
	_add_child_visual_box(root, "EscapeCenterConsole", Vector3(0.38, 0.2, 0.65), Vector3(0.0, 0.92, 0.32), trim_mat)
	_add_child_visual_box(root, "EscapeRadioGlow", Vector3(0.34, 0.035, 0.12), Vector3(0.0, 1.04, 0.61), glow_mat)
	_add_child_visual_box(root, "EscapeOutsideTailLightA", Vector3(0.22, 0.08, 0.08), Vector3(-0.82, 1.18, 3.05), red_glow_mat)
	_add_child_visual_box(root, "EscapeOutsideTailLightB", Vector3(0.22, 0.08, 0.08), Vector3(0.82, 1.16, 3.0), red_glow_mat)
	_add_child_visual_box(root, "EscapeRoadCenterLine", Vector3(0.08, 0.012, 1.75), Vector3(0.0, 0.03, 3.25), _make_paint(Color(0.85, 0.78, 0.3)))
	for i in range(13):
		var x := -1.08 + float(i) * 0.18
		var y := 1.17 + float((i * 37) % 9) * 0.105
		var z := 1.315 + float(i % 3) * 0.006
		var streak := _add_child_visual_box(root, "EscapeRainStreak%d" % i, Vector3(0.012, 0.34, 0.01), Vector3(x, y, z), rain_mat)
		streak.rotation_degrees.z = -13.0 + float((i * 11) % 9)

	var wheel := MeshInstance3D.new()
	wheel.name = "EscapeSteeringWheel"
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.28
	wheel_mesh.bottom_radius = 0.28
	wheel_mesh.height = 0.045
	wheel_mesh.radial_segments = 32
	wheel.mesh = wheel_mesh
	wheel.position = Vector3(-0.42, 1.12, 0.42)
	wheel.rotation_degrees.x = 90.0
	wheel.material_override = rubber_mat
	root.add_child(wheel)
	_add_child_visual_box(root, "EscapeSteeringSpokeA", Vector3(0.48, 0.035, 0.035), Vector3(-0.42, 1.12, 0.405), trim_mat)
	_add_child_visual_box(root, "EscapeSteeringSpokeB", Vector3(0.035, 0.4, 0.035), Vector3(-0.42, 1.12, 0.405), trim_mat)

	_escape_car_stalker = Node3D.new()
	_escape_car_stalker.name = "EscapeCarStalker"
	_escape_car_stalker.visible = false
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.015, 0.014, 0.018)
	body_mat.roughness = 0.95
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.05, 0.07, 0.09)
	body_mat.emission_energy_multiplier = 0.42
	var body := MeshInstance3D.new()
	body.name = "Body"
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.22
	body_mesh.height = 1.12
	body.mesh = body_mesh
	body.position = Vector3(0.0, -0.04, 0.0)
	body.material_override = body_mat
	_escape_car_stalker.add_child(body)
	var head := MeshInstance3D.new()
	head.name = "Head"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.18
	head_mesh.height = 0.36
	head.mesh = head_mesh
	head.position = Vector3(0.0, 0.55, -0.03)
	head.material_override = body_mat
	_escape_car_stalker.add_child(head)
	for eye_x in [-0.055, 0.055]:
		var eye := MeshInstance3D.new()
		eye.name = "Eye"
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.022
		eye_mesh.height = 0.044
		eye.mesh = eye_mesh
		eye.position = Vector3(eye_x, 0.57, -0.2)
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(1.0, 0.08, 0.06)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(1.0, 0.02, 0.02)
		eye_mat.emission_energy_multiplier = 4.0
		eye.material_override = eye_mat
		_escape_car_stalker.add_child(eye)
	for hand_x in [-0.32, 0.32]:
		_add_child_visual_box(_escape_car_stalker, "WindshieldHand", Vector3(0.18, 0.26, 0.035), Vector3(hand_x, 0.18, -0.24), body_mat)
	var face_light := OmniLight3D.new()
	face_light.name = "FaceLight"
	face_light.position = Vector3(0.0, 0.46, -0.34)
	face_light.light_color = Color(1.0, 0.08, 0.04)
	face_light.omni_range = 2.6
	face_light.light_energy = 0.0
	face_light.visible = false
	_escape_car_stalker.add_child(face_light)
	root.add_child(_escape_car_stalker)

func _build_easter_egg(pos: Vector3) -> void:
	var figure := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.14
	body_mesh.height = 0.5
	figure.mesh = body_mesh
	figure.position = pos + Vector3(0.0, 0.45, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.04, 1.0)
	mat.roughness = 0.95
	figure.material_override = mat
	add_child(figure)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.12
	hm.height = 0.24
	head.mesh = hm
	head.position = pos + Vector3(0.0, 1.0, 0.0)
	head.material_override = mat
	add_child(head)
	for eye_x in [-0.035, 0.035]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.018
		em.height = 0.036
		eye.mesh = em
		eye.position = pos + Vector3(eye_x, 1.02, 0.1)
		var emat := StandardMaterial3D.new()
		emat.emission_enabled = true
		emat.emission = Color(0.95, 0.85, 0.1)
		emat.emission_energy_multiplier = 2.2
		emat.albedo_color = Color(0.6, 0.5, 0.05)
		eye.material_override = emat
		add_child(eye)
	_add_decal(pos + Vector3(0.0, 0.02, 0.2), Vector2(0.28, 0.08), Color(0.6, 0.08, 0.08, 0.35))

func _add_building_silhouette(pos: Vector3, size: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.05)
	mat.roughness = 0.98
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_add_box("Bldg_%s" % str(pos), size, pos, mat)
	var hash := int(pos.x * 100.0 + pos.z * 37.0) & 0x7FFFFFFF
	var rows := 2 + hash % 3
	var cols := 2 + (hash / 3) % 3
	var win_tones: Array[Color] = [
		Color(1.0, 0.85, 0.6), Color(0.7, 0.85, 1.0), Color(1.0, 0.92, 0.75),
	]
	var tone: Color = win_tones[hash % win_tones.size()]
	for row in range(rows):
		for col in range(cols):
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.35, 0.45, 0.04)
			win.mesh = wm
			var col_span := size.x * 0.6 / float(maxf(cols - 1, 1))
			var wx := -size.x * 0.3 + float(col) * col_span
			var wy := -size.y * 0.3 + float(row) * (size.y * 0.5 / float(maxf(rows - 1, 1)))
			win.position = pos + Vector3(wx, wy, size.z * 0.5 + 0.02)
			var wmat := StandardMaterial3D.new()
			var lit := (row + col + hash) % 3 != 0
			wmat.emission_enabled = true
			wmat.emission = tone if lit else Color(0.05, 0.05, 0.08)
			wmat.emission_energy_multiplier = (0.5 + float((hash + row * 3 + col) % 5) * 0.15) if lit else 0.0
			wmat.albedo_color = Color(0.18, 0.16, 0.14) if lit else Color(0.04, 0.04, 0.06)
			win.material_override = wmat
			add_child(win)

func _add_rain_weather() -> void:
	var rain := GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 1200
	rain.lifetime = 1.95
	rain.preprocess = 0.5
	rain.local_coords = false
	rain.fixed_fps = 45
	# World-space rain well past the facade — less camera-relative "swim" / parallax noise.
	rain.position = Vector3(0.0, 11.5, FRONT_Z + 14.2)
	rain.draw_pass_1 = QuadMesh.new()
	(rain.draw_pass_1 as QuadMesh).size = Vector2(0.012, 0.26)
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.09, -1.0, 0.14)
	proc.initial_velocity_min = 10.5
	proc.initial_velocity_max = 14.0
	proc.gravity = Vector3(0.0, -8.2, 0.0)
	proc.scale_min = 0.72
	proc.scale_max = 1.22
	proc.color = Color(0.66, 0.74, 0.86, 0.44)
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(23.0, 0.45, 10.0)
	proc.particle_flag_align_y = true
	rain.process_material = proc
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)
	_rain_particles = rain

func _add_distance_haze_band(radius: float, height: float, color: Color) -> void:
	var band := MeshInstance3D.new()
	band.name = "DistanceHaze_%d" % int(radius)
	var bm := CylinderMesh.new()
	bm.top_radius = radius
	bm.bottom_radius = radius + 3.0
	bm.height = height
	bm.radial_segments = 28
	band.mesh = bm
	band.position = Vector3(0.0, height * 0.5 - 0.15, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	band.material_override = mat
	add_child(band)

func _make_paint(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat

func _make_transparent_paint(color: Color, unshaded := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.roughness = 0.32
	mat.metallic = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func _make_door_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.32, 0.3)
	mat.roughness = 0.65
	mat.metallic = 0.12
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat

func _make_emissive_panel(_text: String, color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.6
	mat.roughness = 0.3
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat
