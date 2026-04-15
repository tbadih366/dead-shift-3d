extends Node3D
## Coherent late-night medical supply store with a visible exterior, left entry, and readable stockroom path.

const STORE_W := 16.0
const STORE_D := 20.0
const WALL_H := 3.5
const FRONT_Z := STORE_D * 0.5

const TEXTURE_PATHS := {
	"wall": "res://assets/textures/concrete_wall_001_diff_4k.jpg",
	"floor": "res://assets/textures/old_linoleum_flooring_01_diff_4k.jpg",
	"metal": "res://assets/textures/blue_metal_plate_diff_4k.jpg",
	"shutter": "res://assets/textures/rusty_metal_shutter_diff_4k.jpg",
	"corrugated": "res://assets/textures/corrugated_iron_02_diff_4k.jpg",
	"skyline": "res://assets/textures/city_skyline_openclipart.png",
}

var stocking_marker: Node3D
var stockroom_marker: Node3D
var counter_marker: Node3D
var customer_target: Node3D
var customer_spawn_a: Node3D
var customer_spawn_b: Node3D
var intro_outside_marker: Node3D
var intro_inside_marker: Node3D
var ending_choice_counter: Node3D
var ending_choice_stockroom: Node3D
var ending_choice_exit: Node3D
var flicker_lights: Array[OmniLight3D] = []
var stockroom_door: Node3D
var _stockroom_door_closed_pos := Vector3.ZERO
var _stockroom_door_opened := false
var front_door_glass: MeshInstance3D
var front_door_blocker: StaticBody3D
var _front_door_closed_pos := Vector3.ZERO
var _front_door_opened := false
var trauma_kit_mesh: MeshInstance3D
var _trauma_kit_taken := false
var guide_target: Node3D
var guide_beacon: MeshInstance3D
var guide_light: OmniLight3D

var _texture_cache := {}
var _guide_time := 0.0

func _ready() -> void:
	_build_starfield()
	_build_exterior()
	_build_street_set()
	_build_shell()
	_build_world_bounds()
	_build_checkout()
	_build_aisles()
	_build_walls_and_coolers()
	_build_stockroom()
	_build_signage()
	_build_ceiling_lights()
	_build_grime()
	_build_markers()
	_build_guide_beacon()

func _process(delta: float) -> void:
	if guide_target == null or guide_beacon == null:
		return
	_guide_time += delta
	var pulse := 0.8 + 0.18 * (sin(_guide_time * 3.0) * 0.5 + 0.5)
	guide_beacon.global_position = guide_target.global_position + Vector3(0, 0.03, 0)
	guide_beacon.scale = Vector3(pulse, 1.0, pulse)
	guide_beacon.rotation.y += delta * 1.8
	if guide_light != null:
		guide_light.global_position = guide_beacon.global_position + Vector3(0, 0.16, 0)

func _build_starfield() -> void:
	var image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.005, 0.005, 0.015, 1.0))
	for i in range(400):
		var sx := (i * 127 + 53) % 512
		var sy := (i * 311 + 17) % 512
		var b := 0.35 + float(i % 7) * 0.09
		image.set_pixel(sx, sy, Color(b, b * 0.96, b * 0.9, 1.0))
		if i < 60 and sx < 511 and sy < 511:
			image.set_pixel(sx + 1, sy, Color(b * 0.5, b * 0.5, b * 0.45, 1.0))
			image.set_pixel(sx, sy + 1, Color(b * 0.5, b * 0.5, b * 0.45, 1.0))
	var sky := MeshInstance3D.new()
	sky.name = "StarSky"
	var mesh := SphereMesh.new()
	mesh.radius = 90.0
	mesh.height = 180.0
	sky.mesh = mesh
	sky.position = Vector3(0, -5, 12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.albedo_texture = ImageTexture.create_from_image(image)
	sky.material_override = mat
	add_child(sky)

func pulse_lights() -> void:
	for light in flicker_lights:
		light.visible = false
	await get_tree().create_timer(0.07).timeout
	for light in flicker_lights:
		light.visible = true
	await get_tree().create_timer(0.06).timeout
	for light in flicker_lights:
		light.visible = false
	await get_tree().create_timer(0.07).timeout
	for light in flicker_lights:
		light.visible = true

func _build_exterior() -> void:
	_add_static_box("Sidewalk", Vector3(14.0, 0.18, 5.8), Vector3(-0.8, -0.09, 12.9), _make_sidewalk_material())
	_add_static_box("Road", Vector3(24.0, 0.16, 12.0), Vector3(-0.8, -0.12, 20.2), _make_road_material())
	_add_static_box("RoadDividerA", Vector3(8.4, 0.03, 0.14), Vector3(-6.2, -0.03, 20.2), _make_lane_paint_material())
	_add_static_box("RoadDividerB", Vector3(8.4, 0.03, 0.14), Vector3(4.8, -0.03, 20.2), _make_lane_paint_material())
	_add_static_box("Curb", Vector3(14.0, 0.22, 0.32), Vector3(-0.8, 0.01, 15.65), _make_curb_material())
	_add_tree_line(-13.0, 20.8, 11)
	_add_tree_line(11.0, 20.2, 7)
	_add_tree_line(-9.5, 24.0, 6)
	_add_building_block(Vector3(-11.8, 2.6, 22.0), Vector3(4.2, 5.2, 3.4), Color(0.04, 0.04, 0.06, 1), true)
	_add_building_block(Vector3(-5.8, 2.2, 23.0), Vector3(3.6, 4.4, 2.8), Color(0.03, 0.035, 0.05, 1), false)
	_add_building_block(Vector3(1.0, 2.8, 22.5), Vector3(5.4, 5.6, 3.6), Color(0.05, 0.05, 0.07, 1), true)
	_add_building_block(Vector3(8.2, 2.1, 23.2), Vector3(4.6, 4.2, 3.0), Color(0.03, 0.04, 0.05, 1), false)
	_add_skyline_backdrop(Vector3(-0.8, 5.2, 28.0), Vector2(26.0, 12.0))
	_add_parking_lot()

	for pole_x in [-5.8, 5.6]:
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.1
		cyl.height = 4.8
		pole.mesh = cyl
		pole.position = Vector3(pole_x, 2.4, 16.7)
		pole.material_override = _make_dark_metal()
		add_child(pole)

		var lamp := OmniLight3D.new()
		lamp.position = Vector3(pole_x, 4.4, 16.4)
		lamp.omni_range = 17.0
		lamp.light_energy = 1.65
		lamp.light_color = Color(1.0, 0.92, 0.76)
		add_child(lamp)

		var head := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.55, 0.18, 0.3)
		head.mesh = box
		head.position = Vector3(pole_x, 4.15, 16.35)
		head.material_override = _make_dark_metal()
		add_child(head)

	_add_static_box("Dumpsters", Vector3(2.2, 1.25, 1.0), Vector3(7.2, 0.62, 14.3), _make_corrugated_panel())
	_add_static_box("FenceA", Vector3(0.08, 1.5, 5.6), Vector3(-8.2, 0.75, 16.8), _make_dark_metal())
	_add_static_box("FenceB", Vector3(0.08, 1.5, 5.6), Vector3(6.8, 0.75, 16.8), _make_dark_metal())
	_add_static_box("FenceC", Vector3(15.0, 1.5, 0.08), Vector3(-0.7, 0.75, 19.55), _make_dark_metal())
	_add_decal(Vector3(-2.2, 0.015, 17.2), Vector2(2.2, 1.0), Color(0.32, 0.36, 0.44, 0.18), 4.0)
	_add_decal(Vector3(3.8, 0.015, 18.5), Vector2(1.6, 0.7), Color(0.3, 0.35, 0.42, 0.16), -8.0)
	_add_rain_weather()

func _add_parking_lot() -> void:
	_add_static_box("ParkingLot", Vector3(18.0, 0.14, 3.8), Vector3(-0.8, -0.1, 13.5), _make_road_material())
	for spot in range(6):
		var sx := -5.4 + float(spot) * 2.2
		_add_static_box("ParkingLine_%d" % spot, Vector3(0.08, 0.02, 2.4), Vector3(sx, 0.01, 13.5), _make_lane_paint_material())

func _build_street_set() -> void:
	_add_static_box("StreetMedianA", Vector3(1.6, 0.2, 5.0), Vector3(-7.4, 0.0, 20.4), _make_curb_material())
	_add_static_box("StreetMedianB", Vector3(1.6, 0.2, 5.0), Vector3(5.9, 0.0, 20.6), _make_curb_material())
	_add_static_box("ParkedCarA", Vector3(2.6, 0.8, 1.2), Vector3(-7.3, 0.35, 18.7), _make_dark_metal())
	_add_static_box("ParkedCarB", Vector3(2.3, 0.76, 1.1), Vector3(6.4, 0.34, 21.5), _make_dark_metal())
	_add_static_box("StreetLampA", Vector3(0.18, 4.4, 0.18), Vector3(-9.4, 2.2, 16.9), _make_dark_metal())
	_add_static_box("StreetLampB", Vector3(0.18, 4.4, 0.18), Vector3(8.8, 2.2, 17.2), _make_dark_metal())
	var lamp_a := OmniLight3D.new()
	lamp_a.position = Vector3(-9.4, 4.2, 16.9)
	lamp_a.omni_range = 17.0
	lamp_a.light_energy = 1.2
	lamp_a.light_color = Color(1.0, 0.9, 0.72)
	add_child(lamp_a)
	var lamp_b := OmniLight3D.new()
	lamp_b.position = Vector3(8.8, 4.2, 17.2)
	lamp_b.omni_range = 17.0
	lamp_b.light_energy = 1.2
	lamp_b.light_color = Color(1.0, 0.9, 0.72)
	add_child(lamp_b)
	_add_static_box("CloudLayerA", Vector3(32.0, 1.6, 8.0), Vector3(-1.2, 12.0, 24.0), _make_fog_plane(Color(0.02, 0.02, 0.04, 0.06)))
	_add_static_box("CloudLayerB", Vector3(28.0, 1.8, 7.0), Vector3(-0.3, 14.0, 20.0), _make_fog_plane(Color(0.015, 0.02, 0.03, 0.05)))

func _build_shell() -> void:
	_add_static_box("Floor", Vector3(STORE_W, 0.2, STORE_D), Vector3(0, -0.1, 0), _make_floor_material())
	_add_static_box("Ceiling", Vector3(STORE_W, 0.16, STORE_D), Vector3(0, WALL_H, 0), _make_ceiling_material())
	_add_static_box("BackWall", Vector3(STORE_W, WALL_H, 0.22), Vector3(0, WALL_H * 0.5, -STORE_D * 0.5), _make_wall_material())
	_add_static_box("LeftWallRear", Vector3(0.22, WALL_H, 13.2), Vector3(-STORE_W * 0.5, WALL_H * 0.5, -1.7), _make_wall_material())
	_add_static_box("LeftWallFront", Vector3(0.22, WALL_H, 3.0), Vector3(-STORE_W * 0.5, WALL_H * 0.5, 8.35), _make_wall_material())
	_add_static_box("RightWall", Vector3(0.22, WALL_H, STORE_D), Vector3(STORE_W * 0.5, WALL_H * 0.5, 0), _make_wall_material())
	_add_static_box("FrontLeftWall", Vector3(2.0, WALL_H, 0.22), Vector3(-7.0, WALL_H * 0.5, FRONT_Z), _make_wall_material())
	_add_static_box("FrontMidWall", Vector3(1.8, WALL_H, 0.22), Vector3(-1.5, WALL_H * 0.5, FRONT_Z), _make_wall_material())
	_add_static_box("FrontRightWall", Vector3(4.8, WALL_H, 0.22), Vector3(5.6, WALL_H * 0.5, FRONT_Z), _make_wall_material())
	_add_static_box("EntryHeader", Vector3(3.0, 0.95, 0.22), Vector3(-4.2, 3.0, FRONT_Z), _make_wall_material())
	_add_static_box("SeamCapFrontA", Vector3(0.12, WALL_H, 0.28), Vector3(-2.4, WALL_H * 0.5, FRONT_Z - 0.03), _make_dark_metal())
	_add_static_box("SeamCapFrontB", Vector3(0.12, WALL_H, 0.28), Vector3(-3.4, WALL_H * 0.5, FRONT_Z - 0.03), _make_dark_metal())
	_add_static_box("SeamCapFrontC", Vector3(0.12, WALL_H, 0.28), Vector3(-5.0, WALL_H * 0.5, FRONT_Z - 0.03), _make_dark_metal())
	_add_static_box("FrontCornerFillLeft", Vector3(0.3, WALL_H, 0.3), Vector3(-7.85, WALL_H * 0.5, FRONT_Z - 0.06), _make_wall_material())
	_add_static_box("FrontCornerFillRight", Vector3(0.3, WALL_H, 0.3), Vector3(7.85, WALL_H * 0.5, FRONT_Z - 0.06), _make_wall_material())
	_add_static_box("WallLinerBack", Vector3(STORE_W - 0.2, WALL_H - 0.15, 0.08), Vector3(0, WALL_H * 0.5, -STORE_D * 0.5 + 0.12), _make_wall_material())
	_add_static_box("WallLinerLeft", Vector3(0.08, WALL_H - 0.15, STORE_D - 0.3), Vector3(-STORE_W * 0.5 + 0.12, WALL_H * 0.5, 0), _make_wall_material())
	_add_static_box("WallLinerRight", Vector3(0.08, WALL_H - 0.15, STORE_D - 0.3), Vector3(STORE_W * 0.5 - 0.12, WALL_H * 0.5, 0), _make_wall_material())

	_add_window(Vector3(-5.9, 1.4, FRONT_Z - 0.01), Vector2(1.8, 2.4))
	_add_window(Vector3(-2.8, 1.4, FRONT_Z - 0.01), Vector2(1.5, 2.4))
	_add_window(Vector3(2.1, 1.45, FRONT_Z - 0.01), Vector2(4.2, 2.5))
	_add_storefront_window_frames()
	_add_rain_plane(Vector3(-5.9, 1.4, FRONT_Z - 0.035), Vector2(1.8, 2.4))
	_add_rain_plane(Vector3(-2.8, 1.4, FRONT_Z - 0.035), Vector2(1.5, 2.4))
	_add_rain_plane(Vector3(2.1, 1.45, FRONT_Z - 0.035), Vector2(4.2, 2.5))

	front_door_glass = MeshInstance3D.new()
	var door_mesh := PlaneMesh.new()
	door_mesh.size = Vector2(1.3, 2.25)
	front_door_glass.mesh = door_mesh
	front_door_glass.position = Vector3(-4.25, 1.2, FRONT_Z - 0.01)
	_front_door_closed_pos = front_door_glass.position
	front_door_glass.rotation_degrees = Vector3(0, 180, 0)
	front_door_glass.material_override = _make_glass_material(0.18)
	add_child(front_door_glass)
	_add_rain_plane(Vector3(-4.25, 1.2, FRONT_Z - 0.035), Vector2(1.3, 2.25))

	_add_static_box("DoorFrameLeft", Vector3(0.1, 2.5, 0.12), Vector3(-4.95, 1.25, FRONT_Z - 0.02), _make_dark_metal())
	_add_static_box("DoorFrameRight", Vector3(0.1, 2.5, 0.12), Vector3(-3.55, 1.25, FRONT_Z - 0.02), _make_dark_metal())
	_add_static_box("DoorPushBar", Vector3(0.55, 0.08, 0.03), Vector3(-4.25, 1.18, FRONT_Z - 0.05), _make_dark_metal())
	_add_static_box("DoorHandle", Vector3(0.06, 0.32, 0.03), Vector3(-3.85, 1.18, FRONT_Z - 0.05), _make_dark_metal())
	_add_collision_box("FrontWindowBlockerA", Vector3(1.8, 2.4, 0.16), Vector3(-5.9, 1.4, FRONT_Z - 0.01))
	_add_collision_box("FrontWindowBlockerB", Vector3(1.5, 2.4, 0.16), Vector3(-2.8, 1.4, FRONT_Z - 0.01))
	_add_collision_box("FrontWindowBlockerC", Vector3(4.2, 2.5, 0.16), Vector3(2.1, 1.45, FRONT_Z - 0.01))
	front_door_blocker = _add_collision_box("DoorBlocker", Vector3(1.3, 2.25, 0.16), Vector3(-4.25, 1.2, FRONT_Z - 0.01))

func _build_world_bounds() -> void:
	_add_collision_box("WorldBoundLeft", Vector3(0.2, 6.0, 36.0), Vector3(-13.4, 3.0, 7.0))
	_add_collision_box("WorldBoundRight", Vector3(0.2, 6.0, 36.0), Vector3(12.0, 3.0, 7.0))
	_add_collision_box("WorldBoundFront", Vector3(30.0, 6.0, 0.2), Vector3(-0.6, 3.0, 26.2))
	_add_collision_box("WorldBoundBack", Vector3(30.0, 6.0, 0.2), Vector3(-0.6, 3.0, -11.0))
	_add_collision_box("StoreExitLock", Vector3(2.2, 2.6, 0.2), Vector3(-4.25, 1.3, FRONT_Z - 0.14))

func _build_checkout() -> void:
	_add_static_box("CounterMain", Vector3(5.1, 0.94, 0.76), Vector3(-1.0, 0.47, 5.95), _make_counter_material())
	_add_static_box("CounterSide", Vector3(0.76, 0.94, 2.1), Vector3(-3.95, 0.47, 5.05), _make_counter_material())
	_add_static_box("CounterInset", Vector3(1.22, 0.72, 0.44), Vector3(-2.05, 0.36, 5.42), _make_counter_material())
	_add_static_box("CounterRearShelf", Vector3(4.4, 2.0, 0.3), Vector3(-0.8, 1.0, 4.25), _make_corrugated_panel())
	_add_static_box("ReceiptStand", Vector3(0.34, 0.14, 0.18), Vector3(-0.2, 1.08, 5.28), _make_dark_metal())
	_add_static_box("Register", Vector3(0.42, 0.24, 0.3), Vector3(-0.65, 1.12, 5.35), _make_dark_metal())
	_add_static_box("Monitor", Vector3(0.52, 0.34, 0.08), Vector3(-0.9, 1.38, 5.25), _make_dark_metal())
	_add_static_box("BagRack", Vector3(0.3, 1.25, 0.3), Vector3(-4.85, 0.62, 7.05), _make_dark_metal())
	_build_trauma_kit()

	_add_hanging_sign("CHECKOUT", Vector3(-1.2, 2.6, 4.0), Vector2(2.2, 0.48), Color(0.12, 0.18, 0.2, 1), Color(0.84, 0.96, 0.9, 1))

func _build_trauma_kit() -> void:
	trauma_kit_mesh = MeshInstance3D.new()
	trauma_kit_mesh.name = "TraumaKit"
	var kit_mesh := BoxMesh.new()
	kit_mesh.size = Vector3(0.42, 0.16, 0.26)
	trauma_kit_mesh.mesh = kit_mesh
	trauma_kit_mesh.position = Vector3(-1.35, 0.62, 5.18)
	trauma_kit_mesh.material_override = _make_package_material(132)
	add_child(trauma_kit_mesh)

func _build_aisles() -> void:
	_add_gondola("GondolaA", Vector3(1.8, 0.0, 1.4), 4.8, 0.9, 1)
	_add_gondola("GondolaB", Vector3(1.8, 0.0, -3.0), 4.8, 0.9, 8)
	_add_wall_shelf("LeftWallRack", Vector3(-6.95, 0.0, 0.3), 6.2, false, 15)
	_add_wall_shelf("RightWallRack", Vector3(6.95, 0.0, -0.2), 6.6, true, 22)
	_add_endcap(Vector3(-0.85, 0.84, 1.4), 30)
	_add_endcap(Vector3(4.45, 0.84, 1.4), 36)
	_add_endcap(Vector3(-0.85, 0.84, -3.0), 42)
	_add_endcap(Vector3(4.45, 0.84, -3.0), 48)

func _build_walls_and_coolers() -> void:
	_build_burn_care_rack()
	_add_static_box("CoolerA", Vector3(1.35, 2.25, 0.84), Vector3(5.6, 1.12, 3.8), _make_corrugated_panel())
	_add_static_box("CoolerB", Vector3(1.35, 2.25, 0.84), Vector3(4.15, 1.12, 3.8), _make_corrugated_panel())
	_add_hanging_sign("BURN CARE", Vector3(1.7, 2.42, 2.35), Vector2(1.55, 0.34), Color(0.17, 0.18, 0.22, 1), Color(0.94, 0.94, 0.98, 1))
	_add_hanging_sign("TRAUMA", Vector3(1.7, 2.42, -2.05), Vector2(1.35, 0.34), Color(0.25, 0.13, 0.15, 1), Color(1.0, 0.88, 0.82, 1))
	_stock_front_shelf()

func _build_burn_care_rack() -> void:
	var rack_origin := Vector3(5.3, 0.0, 5.6)
	_add_static_box("BurnRackBack", Vector3(2.2, 1.8, 0.08), rack_origin + Vector3(0.0, 0.9, 0.22), _make_corrugated_panel())
	_add_static_box("BurnRackLeftPost", Vector3(0.08, 1.8, 0.24), rack_origin + Vector3(-1.06, 0.9, 0.04), _make_shelf_material())
	_add_static_box("BurnRackRightPost", Vector3(0.08, 1.8, 0.24), rack_origin + Vector3(1.06, 0.9, 0.04), _make_shelf_material())
	for tier in range(4):
		var y := 0.28 + float(tier) * 0.4
		_add_static_box("BurnRackShelf_%d" % tier, Vector3(2.1, 0.05, 0.42), rack_origin + Vector3(0.0, y, 0.0), _make_shelf_material())
		for slot in range(6):
			var x := -0.82 + float(slot) * 0.33
			var item_pos := rack_origin + Vector3(x, y + 0.11, -0.03)
			_place_item_cluster("BurnRackItem_%d_%d" % [tier, slot], item_pos, 90 + tier * 8 + slot)

func _build_stockroom() -> void:
	_add_static_box("StockDivider", Vector3(4.8, WALL_H, 0.22), Vector3(2.7, WALL_H * 0.5, -6.2), _make_wall_material())
	_add_static_box("StockLeftWall", Vector3(0.22, WALL_H, 4.2), Vector3(0.4, WALL_H * 0.5, -8.1), _make_wall_material())
	_add_static_box("StockRightWall", Vector3(0.22, WALL_H, 4.2), Vector3(5.0, WALL_H * 0.5, -8.1), _make_wall_material())
	stockroom_door = _add_static_box("StockDoor", Vector3(1.5, 2.4, 0.12), Vector3(2.2, 1.2, -6.08), _make_stock_door_material())
	_stockroom_door_closed_pos = stockroom_door.position
	var stock_window := MeshInstance3D.new()
	var stock_window_mesh := PlaneMesh.new()
	stock_window_mesh.size = Vector2(0.52, 0.48)
	stock_window.mesh = stock_window_mesh
	stock_window.position = Vector3(2.2, 1.6, -6.145)
	stock_window.rotation_degrees = Vector3(0, 180, 0)
	stock_window.material_override = _make_glass_material(0.22)
	add_child(stock_window)
	_add_static_box("StockWindowFrameTop", Vector3(0.62, 0.05, 0.04), Vector3(2.2, 1.86, -6.13), _make_dark_metal())
	_add_static_box("StockWindowFrameBottom", Vector3(0.62, 0.05, 0.04), Vector3(2.2, 1.34, -6.13), _make_dark_metal())
	_add_static_box("StockHandlePlate", Vector3(0.18, 0.44, 0.03), Vector3(1.62, 1.15, -6.16), _make_dark_metal())
	_add_static_box("StockHandle", Vector3(0.04, 0.22, 0.1), Vector3(1.58, 1.15, -6.24), _make_dark_metal())
	_add_static_box("StockRack", Vector3(2.2, 1.9, 0.5), Vector3(3.6, 0.95, -8.65), _make_corrugated_panel())
	_add_static_box("StockCart", Vector3(1.1, 0.82, 0.72), Vector3(1.65, 0.41, -8.7), _make_shelf_material())
	_add_static_box("StockShelfRear", Vector3(2.0, 1.8, 0.48), Vector3(2.1, 0.9, -9.45), _make_corrugated_panel())
	_add_static_box("StockCrateA", Vector3(0.7, 0.5, 0.5), Vector3(1.4, 0.25, -9.1), _make_package_material(120))
	_add_static_box("StockCrateB", Vector3(0.7, 0.5, 0.5), Vector3(2.3, 0.25, -9.15), _make_package_material(121))
	_add_static_box("StockCrateC", Vector3(0.7, 0.5, 0.5), Vector3(3.2, 0.25, -9.2), _make_package_material(122))
	var stock_room_light := OmniLight3D.new()
	stock_room_light.position = Vector3(2.2, 2.3, -8.6)
	stock_room_light.omni_range = 8.0
	stock_room_light.light_energy = 1.25
	stock_room_light.light_color = Color(0.72, 0.8, 0.92)
	add_child(stock_room_light)
	_add_broken_stock_window()

func open_stockroom_door() -> void:
	if stockroom_door == null or _stockroom_door_opened:
		return
	_stockroom_door_opened = true
	var open_pos := _stockroom_door_closed_pos + Vector3(1.55, 0.0, 0.0)
	var tween := create_tween()
	tween.tween_property(stockroom_door, "position", open_pos, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(stockroom_door, "rotation_degrees:y", -3.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished

func _add_broken_stock_window() -> void:
	var frame_pos := Vector3(4.3, 1.7, -9.98)
	_add_static_box("StockBrokenWindowFrame", Vector3(1.4, 1.0, 0.06), frame_pos, _make_dark_metal())
	var shard1 := MeshInstance3D.new()
	var shard_mesh1 := PlaneMesh.new()
	shard_mesh1.size = Vector2(0.4, 0.28)
	shard1.mesh = shard_mesh1
	shard1.position = frame_pos + Vector3(-0.35, 0.18, -0.04)
	shard1.rotation_degrees = Vector3(6.0, 180.0, 4.0)
	shard1.material_override = _make_glass_material(0.16)
	add_child(shard1)
	var shard2 := MeshInstance3D.new()
	var shard_mesh2 := PlaneMesh.new()
	shard_mesh2.size = Vector2(0.33, 0.22)
	shard2.mesh = shard_mesh2
	shard2.position = frame_pos + Vector3(0.28, -0.06, -0.04)
	shard2.rotation_degrees = Vector3(-9.0, 180.0, -6.0)
	shard2.material_override = _make_glass_material(0.14)
	add_child(shard2)
	_add_decal(Vector3(4.1, 0.01, -9.25), Vector2(0.9, 0.45), Color(0.74, 0.84, 0.95, 0.16), -12.0)

func open_front_door() -> void:
	if front_door_glass == null or _front_door_opened:
		return
	_front_door_opened = true
	var open_pos := _front_door_closed_pos + Vector3(1.4, 0.0, 0.0)
	var tween := create_tween()
	tween.tween_property(front_door_glass, "position", open_pos, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if front_door_blocker != null:
		tween.parallel().tween_property(front_door_blocker, "position", open_pos, 0.45)
	await tween.finished

func close_front_door() -> void:
	if front_door_glass == null or not _front_door_opened:
		return
	var tween := create_tween()
	tween.tween_property(front_door_glass, "position", _front_door_closed_pos, 0.3)
	if front_door_blocker != null:
		tween.parallel().tween_property(front_door_blocker, "position", _front_door_closed_pos, 0.3)
	await tween.finished
	_front_door_opened = false

func _build_signage() -> void:
	var sign := Label3D.new()
	sign.text = "MORROW MEDICAL"
	sign.font_size = 72
	sign.position = Vector3(-0.65, 2.7, FRONT_Z - 0.12)
	sign.rotation_degrees = Vector3(0, 180, 0)
	sign.modulate = Color(0.95, 0.98, 0.96)
	add_child(sign)

	var strip := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(6.2, 0.08, 0.08)
	strip.mesh = mesh
	strip.position = Vector3(-0.6, 2.16, FRONT_Z - 0.12)
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = Color(0.72, 0.96, 0.9)
	mat.emission_energy_multiplier = 1.1
	mat.albedo_color = Color(0.72, 0.96, 0.9)
	strip.material_override = mat
	add_child(strip)

func _build_ceiling_lights() -> void:
	for i in range(4):
		var fixture := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(3.2, 0.05, 0.42)
		fixture.mesh = mesh
		fixture.position = Vector3(-4.2 + float(i) * 3.2, 3.12, 0.4)
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = Color(0.92, 0.96, 0.92)
		mat.emission_energy_multiplier = 1.4
		mat.albedo_color = Color(0.87, 0.89, 0.88, 1)
		fixture.material_override = mat
		add_child(fixture)

		var light := OmniLight3D.new()
		light.position = fixture.position + Vector3(0, -0.24, 0)
		light.omni_range = 11.0
		light.light_energy = 1.0
		light.light_color = Color(0.88, 0.94, 0.91)
		add_child(light)
		flicker_lights.append(light)

func _build_grime() -> void:
	_add_decal(Vector3(-1.3, 0.01, 5.5), Vector2(1.9, 0.44), Color(0.14, 0.12, 0.1, 0.18), 0.0)
	_add_decal(Vector3(2.25, 0.01, -5.5), Vector2(1.0, 0.34), Color(0.25, 0.04, 0.03, 0.52), 0.0)

func _build_markers() -> void:
	stocking_marker = Node3D.new()
	stocking_marker.position = Vector3(5.2, 0.0, 5.2)
	add_child(stocking_marker)

	stockroom_marker = Node3D.new()
	stockroom_marker.position = Vector3(2.2, 0.0, -5.1)
	add_child(stockroom_marker)

	counter_marker = Node3D.new()
	counter_marker.position = Vector3(-1.1, 0.0, 6.65)
	add_child(counter_marker)

	customer_target = Node3D.new()
	customer_target.position = Vector3(-2.7, 0.0, 6.8)
	add_child(customer_target)

	customer_spawn_a = Node3D.new()
	customer_spawn_a.position = Vector3(-4.25, 0.0, 9.4)
	add_child(customer_spawn_a)

	customer_spawn_b = Node3D.new()
	customer_spawn_b.position = Vector3(-4.25, 0.0, 9.0)
	add_child(customer_spawn_b)

	intro_outside_marker = Node3D.new()
	intro_outside_marker.position = Vector3(-2.45, 0.0, 4.78)
	add_child(intro_outside_marker)

	intro_inside_marker = Node3D.new()
	intro_inside_marker.position = Vector3(-1.95, 0.0, 4.92)
	add_child(intro_inside_marker)

	ending_choice_counter = Node3D.new()
	ending_choice_counter.position = Vector3(-0.9, 0.0, 5.45)
	add_child(ending_choice_counter)

	ending_choice_stockroom = Node3D.new()
	ending_choice_stockroom.position = Vector3(2.15, 0.0, -5.45)
	add_child(ending_choice_stockroom)

	ending_choice_exit = Node3D.new()
	ending_choice_exit.position = Vector3(-4.25, 0.0, 8.75)
	add_child(ending_choice_exit)

func _build_guide_beacon() -> void:
	guide_beacon = MeshInstance3D.new()
	guide_beacon.visible = false
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.22
	mesh.bottom_radius = 0.22
	mesh.height = 0.03
	guide_beacon.mesh = mesh
	guide_beacon.material_override = _make_beacon_material()
	add_child(guide_beacon)

	guide_light = OmniLight3D.new()
	guide_light.visible = false
	guide_light.omni_range = 3.2
	guide_light.light_energy = 0.8
	guide_light.light_color = Color(1.0, 0.9, 0.68)
	add_child(guide_light)

func set_guide_target(target: Node3D) -> void:
	guide_target = target
	var visible := target != null
	if guide_beacon != null:
		guide_beacon.visible = visible
	if guide_light != null:
		guide_light.visible = visible

func clear_guide_target() -> void:
	set_guide_target(null)

func pickup_trauma_kit() -> void:
	if trauma_kit_mesh == null or _trauma_kit_taken:
		return
	_trauma_kit_taken = true
	var tween := create_tween()
	tween.tween_property(trauma_kit_mesh, "position", trauma_kit_mesh.position + Vector3(0.0, 0.3, 0.0), 0.16)
	tween.tween_property(trauma_kit_mesh, "scale", Vector3(0.01, 0.01, 0.01), 0.16)
	await tween.finished
	trauma_kit_mesh.visible = false

func _stock_front_shelf() -> void:
	for row in range(3):
		for col in range(5):
			var pos := Vector3(4.62 + float(col) * 0.28, 0.32 + float(row) * 0.42, 5.88)
			if row == 0:
				_add_static_box("BurnBox_%d_%d" % [row, col], Vector3(0.2, 0.16, 0.14), pos, _make_package_material(60 + col))
			elif row == 1:
				_add_can_cluster(pos + Vector3(-0.08, 0.0, 0.0), 2, 70 + col, "BurnCan_%d_%d" % [row, col])
			else:
				_add_bottle_cluster(pos + Vector3(-0.08, 0.0, 0.0), 2, Color(0.85, 0.93, 0.99, 1), "BurnBottle_%d_%d" % [row, col])

func _add_tree_line(start_x: float, z: float, count: int) -> void:
	for i in range(count):
		var x := start_x + float(i) * 2.2
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.14
		trunk_mesh.bottom_radius = 0.18
		trunk_mesh.height = 2.2 + float(i % 3) * 0.35
		trunk.mesh = trunk_mesh
		trunk.position = Vector3(x, trunk_mesh.height * 0.5, z + sin(float(i) * 1.8) * 0.6)
		trunk.material_override = _make_trunk_material()
		add_child(trunk)

		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 0.8 + float(i % 2) * 0.22
		crown_mesh.height = crown_mesh.radius * 2.0
		crown.mesh = crown_mesh
		crown.position = trunk.position + Vector3(0, 2.0, 0)
		crown.material_override = _make_tree_material()
		add_child(crown)

func _add_building_block(pos: Vector3, size: Vector3, color: Color, lit: bool) -> void:
	_add_static_box("Building_%s" % str(pos), size, pos, _make_flat_color(color))
	if lit:
		for row in range(3):
			for col in range(3):
				var win := MeshInstance3D.new()
				var mesh := BoxMesh.new()
				mesh.size = Vector3(0.42, 0.52, 0.04)
				win.mesh = mesh
				win.position = pos + Vector3(-size.x * 0.24 + float(col) * 0.9, 0.5 + float(row) * 1.15, size.z * 0.5 + 0.03)
				var mat := StandardMaterial3D.new()
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.88, 0.66)
				mat.emission_energy_multiplier = 0.9 if (row + col) % 2 == 0 else 0.0
				mat.albedo_color = Color(0.22, 0.21, 0.18, 1)
				win.material_override = mat
				add_child(win)

func _add_skyline_backdrop(pos: Vector3, size: Vector2) -> void:
	var plane := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	plane.mesh = mesh
	plane.position = pos
	plane.rotation_degrees = Vector3(0, 180, 0)
	plane.material_override = _make_skyline_material()
	add_child(plane)

func _add_window(pos: Vector3, size: Vector2) -> void:
	var pane := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	pane.mesh = mesh
	pane.position = pos
	pane.rotation_degrees = Vector3(0, 180, 0)
	pane.material_override = _make_glass_material(0.18)
	add_child(pane)

func _add_storefront_window_frames() -> void:
	_add_static_box("WindowFrameA_Top", Vector3(1.86, 0.06, 0.12), Vector3(-5.9, 2.62, FRONT_Z - 0.04), _make_dark_metal())
	_add_static_box("WindowFrameA_Bot", Vector3(1.86, 0.06, 0.12), Vector3(-5.9, 0.18, FRONT_Z - 0.04), _make_dark_metal())
	_add_static_box("WindowFrameB_Top", Vector3(1.56, 0.06, 0.12), Vector3(-2.8, 2.62, FRONT_Z - 0.04), _make_dark_metal())
	_add_static_box("WindowFrameB_Bot", Vector3(1.56, 0.06, 0.12), Vector3(-2.8, 0.18, FRONT_Z - 0.04), _make_dark_metal())
	_add_static_box("WindowFrameC_Top", Vector3(4.26, 0.06, 0.12), Vector3(2.1, 2.68, FRONT_Z - 0.04), _make_dark_metal())
	_add_static_box("WindowFrameC_Bot", Vector3(4.26, 0.06, 0.12), Vector3(2.1, 0.2, FRONT_Z - 0.04), _make_dark_metal())

func _add_rain_plane(pos: Vector3, size: Vector2) -> void:
	var rain := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	rain.mesh = mesh
	rain.position = pos
	rain.rotation_degrees = Vector3(0, 180, 0)
	rain.material_override = _make_rain_glass_material()
	add_child(rain)

func _add_gondola(node_name: String, pos: Vector3, width: float, depth: float, seed: int) -> void:
	var post_offsets := [
		Vector3(-width * 0.5, 0.95, -depth * 0.5),
		Vector3(width * 0.5, 0.95, -depth * 0.5),
		Vector3(-width * 0.5, 0.95, depth * 0.5),
		Vector3(width * 0.5, 0.95, depth * 0.5),
	]
	for index in range(post_offsets.size()):
		_add_static_box("%sPost%d" % [node_name, index], Vector3(0.06, 1.9, 0.06), pos + post_offsets[index], _make_shelf_material())
	for layer in range(4):
		var y := 0.22 + float(layer) * 0.42
		_add_static_box("%sShelf%d" % [node_name, layer], Vector3(width, 0.05, depth), pos + Vector3(0.0, y, 0.0), _make_shelf_material())
		for slot in range(7):
			var x := -width * 0.42 + float(slot) * (width * 0.14)
			var item_pos := pos + Vector3(x, y + 0.12, -0.08 + sin(float(seed + slot + layer)) * 0.05)
			_place_item_cluster("%sItem%d_%d" % [node_name, layer, slot], item_pos, seed + layer * 7 + slot)
	var spine := MeshInstance3D.new()
	var spine_mesh := BoxMesh.new()
	spine_mesh.size = Vector3(width, 1.9, 0.03)
	spine.mesh = spine_mesh
	spine.position = pos
	spine.material_override = _make_panel_material()
	add_child(spine)

func _add_wall_shelf(node_name: String, pos: Vector3, length: float, right_side: bool, seed: int) -> void:
	var x_sign := -1.0 if right_side else 1.0
	_add_static_box("%sBack" % node_name, Vector3(0.05, 2.0, length), pos + Vector3(x_sign * 0.02, 1.0, 0.0), _make_corrugated_panel())
	for layer in range(4):
		var y := 0.25 + float(layer) * 0.42
		_add_static_box("%sShelf%d" % [node_name, layer], Vector3(0.38, 0.05, length), pos + Vector3(x_sign * 0.22, y, 0.0), _make_shelf_material())
		for slot in range(8):
			var z := -length * 0.42 + float(slot) * (length * 0.12)
			var item_pos := pos + Vector3(x_sign * 0.2, y + 0.13, z)
			_place_item_cluster("%sItem%d_%d" % [node_name, layer, slot], item_pos, seed + layer * 8 + slot)

func _add_endcap(pos: Vector3, seed: int) -> void:
	_add_static_box("Endcap_%d" % seed, Vector3(0.66, 1.65, 0.55), pos, _make_shelf_material())
	for layer in range(4):
		var y := -0.46 + float(layer) * 0.34
		_add_static_box("EndcapItem_%d_%d" % [seed, layer], Vector3(0.42, 0.2, 0.16), pos + Vector3(0.0, y, 0.18), _make_package_material(seed + layer))

func _place_item_cluster(label: String, pos: Vector3, seed: int) -> void:
	if seed % 3 == 0:
		_add_static_box(label, Vector3(0.22, 0.18, 0.14), pos, _make_package_material(seed))
	elif seed % 3 == 1:
		_add_bottle_cluster(pos + Vector3(-0.08, 0.0, 0.0), 3, Color(0.86, 0.92, 0.98, 1), label)
	else:
		_add_can_cluster(pos + Vector3(-0.08, 0.0, 0.0), 3, seed, label)

func _add_bottle_cluster(origin: Vector3, count: int, tint: Color, label_prefix: String) -> void:
	for i in range(count):
		var bottle := MeshInstance3D.new()
		bottle.name = "%sBottle%d" % [label_prefix, i]
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.035
		mesh.bottom_radius = 0.04
		mesh.height = 0.16 + float(i % 2) * 0.03
		bottle.mesh = mesh
		bottle.position = origin + Vector3(float(i) * 0.08, 0.0, float(i % 2) * 0.03)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.46
		bottle.material_override = mat
		add_child(bottle)

func _add_can_cluster(origin: Vector3, count: int, seed: int, label_prefix: String) -> void:
	for i in range(count):
		var can := MeshInstance3D.new()
		can.name = "%sCan%d" % [label_prefix, i]
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.038
		mesh.bottom_radius = 0.038
		mesh.height = 0.2
		can.mesh = mesh
		can.position = origin + Vector3(float(i) * 0.09, 0.0, 0.02 * float(i % 2))
		can.material_override = _make_package_material(seed + i)
		add_child(can)

func _add_hanging_sign(text: String, pos: Vector3, size: Vector2, bg: Color, fg: Color) -> void:
	var panel := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, 0.05)
	panel.mesh = mesh
	panel.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = bg
	mat.roughness = 0.8
	panel.material_override = mat
	add_child(panel)

	var sign := Label3D.new()
	sign.text = text
	sign.font_size = 28
	sign.position = pos + Vector3(-size.x * 0.32, -0.06, 0.04)
	sign.modulate = fg
	add_child(sign)

func _add_decal(pos: Vector3, size: Vector2, color: Color, rot_y: float) -> void:
	var stain := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	stain.mesh = mesh
	stain.position = pos
	stain.rotation_degrees = Vector3(-90, rot_y, 0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stain.material_override = mat
	add_child(stain)

func _add_static_box(node_name: String, size: Vector3, pos: Vector3, material: Material) -> Node3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	add_child(body)
	return body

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

func _get_texture(key: String) -> Texture2D:
	if _texture_cache.has(key):
		return _texture_cache[key]
	var path: String = TEXTURE_PATHS.get(key, "")
	if path.is_empty():
		return null
	var image := Image.new()
	var err := image.load(ProjectSettings.globalize_path(path))
	if err != OK:
		push_warning("Failed to load texture: %s" % path)
		return null
	var tex := ImageTexture.create_from_image(image)
	_texture_cache[key] = tex
	return tex

func _make_floor_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture("floor")
	mat.uv1_scale = Vector3(2.2, 2.2, 1)
	mat.roughness = 0.82
	return mat

func _make_wall_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture("wall")
	mat.uv1_scale = Vector3(1.5, 1.0, 1)
	mat.roughness = 0.92
	return mat

func _make_counter_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture("metal")
	mat.uv1_scale = Vector3(1.1, 1.2, 1)
	mat.roughness = 0.56
	mat.metallic = 0.12
	mat.albedo_color = Color(0.52, 0.56, 0.6, 1)
	return mat

func _make_shelf_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture("metal")
	mat.uv1_scale = Vector3(0.8, 0.8, 1)
	mat.roughness = 0.56
	mat.metallic = 0.2
	return mat

func _make_corrugated_panel() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture("corrugated")
	mat.uv1_scale = Vector3(0.9, 0.9, 1)
	mat.roughness = 0.72
	return mat

func _make_stock_door_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture("shutter")
	mat.uv1_scale = Vector3(0.85, 1.6, 1)
	mat.roughness = 0.58
	mat.metallic = 0.16
	return mat

func _make_panel_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.78, 0.78, 1)
	mat.roughness = 0.92
	return mat

func _make_dark_metal() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.22, 0.26, 1)
	mat.roughness = 0.48
	mat.metallic = 0.18
	return mat

func _make_glass_material(alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62, 0.7, 0.78, alpha * 0.62)
	mat.roughness = 0.12
	mat.metallic = 0.0
	return mat

func _make_ceiling_material() -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.76, 0.78, 0.78, 1))
	for y in range(128):
		for x in range(128):
			if x % 26 == 0 or y % 26 == 0:
				image.set_pixel(x, y, Color(0.66, 0.69, 0.69, 1))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_scale = Vector3(4, 4, 1)
	mat.roughness = 0.97
	return mat

func _make_package_material(seed: int) -> StandardMaterial3D:
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var palette: Array[Color] = [
		Color(0.66, 0.18, 0.18, 1),
		Color(0.16, 0.42, 0.6, 1),
		Color(0.62, 0.5, 0.16, 1),
		Color(0.22, 0.52, 0.32, 1),
		Color(0.42, 0.26, 0.6, 1),
		Color(0.82, 0.82, 0.84, 1),
	]
	var bg: Color = palette[seed % palette.size()]
	image.fill(bg)
	for y in range(10, 86):
		for x in range(8, 88):
			if y % 18 < 2:
				image.set_pixel(x, y, Color(0.97, 0.96, 0.93, 1))
			elif y > 20 and y < 34:
				image.set_pixel(x, y, bg.darkened(0.28))
			elif x > 16 and x < 80 and (x + y + seed * 5) % 23 < 2:
				image.set_pixel(x, y, Color(0.12, 0.14, 0.15, 1))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.roughness = 0.82
	return mat

func _make_sidewalk_material() -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.26, 0.27, 0.29, 1))
	for y in range(128):
		for x in range(128):
			if x % 42 < 2 or y % 42 < 2:
				image.set_pixel(x, y, Color(0.18, 0.19, 0.2, 1))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_scale = Vector3(2.8, 1.4, 1)
	mat.roughness = 0.95
	return mat

func _make_road_material() -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.06, 0.07, 0.08, 1))
	for y in range(128):
		for x in range(128):
			if (x + y) % 29 < 2:
				image.set_pixel(x, y, Color(0.09, 0.1, 0.11, 1))
			elif abs(x - 64) < 2:
				image.set_pixel(x, y, Color(0.74, 0.65, 0.2, 1))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.uv1_scale = Vector3(5.0, 2.0, 1)
	mat.roughness = 0.88
	return mat

func _make_curb_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.43, 0.44, 1)
	mat.roughness = 0.93
	return mat

func _make_lane_paint_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.72, 0.24, 1)
	mat.roughness = 0.95
	return mat

func _make_beacon_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.5, 0.82)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.5)
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.22
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func _make_tree_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.04, 0.02, 1)
	mat.roughness = 0.98
	return mat

func _make_trunk_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.04, 0.03, 1)
	mat.roughness = 0.96
	return mat

func _make_fog_plane(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func _make_flat_color(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.96
	return mat

func _make_skyline_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_texture("skyline")
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.03, 0.03, 0.05, 0.06)
	return mat

func _add_rain_weather() -> void:
	var rain := GPUParticles3D.new()
	rain.name = "OutsideRain"
	rain.amount = 1400
	rain.lifetime = 1.6
	rain.preprocess = 0.6
	rain.position = Vector3(-0.8, 6.2, 17.8)
	rain.draw_pass_1 = QuadMesh.new()
	(rain.draw_pass_1 as QuadMesh).size = Vector2(0.012, 0.26)
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.08, -1.0, 0.14)
	process.initial_velocity_min = 9.5
	process.initial_velocity_max = 13.5
	process.gravity = Vector3(0.0, -4.0, 0.0)
	process.scale_min = 0.7
	process.scale_max = 1.2
	process.color = Color(0.72, 0.8, 0.9, 0.4)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(12.0, 0.2, 8.0)
	rain.process_material = process
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func _make_rain_glass_material() -> StandardMaterial3D:
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in range(256):
		for x in range(256):
			if ((x + y * 2) % 47) < 2:
				image.set_pixel(x, y, Color(0.82, 0.88, 0.9, 0.18))
			elif ((x * 3 + y) % 79) < 2:
				image.set_pixel(x, y, Color(0.72, 0.8, 0.84, 0.1))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.albedo_color = Color(0.7, 0.78, 0.82, 0.22)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
