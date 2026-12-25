extends Node3D

const WALK_SPEED := 5.0
const RUN_SPEED := 8.0
const INTERACT_DISTANCE := 3.2

var player: CharacterBody3D
var camera: Camera3D
var visual_root: Node3D
var upper_body: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var animation_clock := 0.0
var pickup_animation_time := 0.0
var joystick := Vector2.ZERO
var running := false
var camera_yaw := 0.0
var camera_pitch := deg_to_rad(38.0)
const CAMERA_DISTANCE := 10.5
const CAMERA_LOOK_SENSITIVITY := 0.006
const CAMERA_MIN_PITCH := deg_to_rad(18.0)
const CAMERA_MAX_PITCH := deg_to_rad(72.0)
var look_touch_index := -1
var mouse_looking := false
var score := 0
var collected := 0
var total_trash := 0
var mission_label: Label
var score_label: Label
var message_label: Label
var clean_button: Button
var trash_nodes: Array[Node3D] = []
var model_animation_player: AnimationPlayer

var customization_panel: PanelContainer
var uniform_option: OptionButton
var pants_option: OptionButton
var head_option: OptionButton
var skin_option: OptionButton
var body_option: OptionButton

func _ready() -> void:
	_build_world()
	_build_player()
	_build_hud()
	_update_hud()
	_apply_character_customization()

func _process(delta: float) -> void:
	if player == null:
		return
	_update_character_animation(delta)
	if camera:
		var horizontal_distance := cos(camera_pitch) * CAMERA_DISTANCE
		var camera_offset := Vector3(sin(camera_yaw) * horizontal_distance, sin(camera_pitch) * CAMERA_DISTANCE, cos(camera_yaw) * horizontal_distance)
		var target_position := player.global_position + camera_offset
		camera.global_position = camera.global_position.lerp(target_position, 0.18)
		camera.look_at(player.global_position + Vector3(0, 1.0, 0), Vector3.UP)
	_update_nearest_trash()

func _physics_process(delta: float) -> void:
	if player == null:
		return
	var direction := Vector3.ZERO
	direction.x = joystick.x
	direction.z = joystick.y
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	direction = direction.normalized()
	var speed := RUN_SPEED if running or Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	var world_direction := Vector3(direction.x, 0.0, direction.z).rotated(Vector3.UP, camera_yaw)
	player.velocity.x = world_direction.x * speed
	player.velocity.z = world_direction.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 20.0 * delta
	else:
		player.velocity.y = -0.1
	player.move_and_slide()
	if world_direction.length() > 0.1:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(world_direction.x, world_direction.z), 0.18)

func _input(event: InputEvent) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var look_area_bottom := viewport_size.y - 210.0
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x >= viewport_size.x * 0.5 and event.position.y < look_area_bottom and look_touch_index == -1:
				look_touch_index = event.index
		elif event.index == look_touch_index:
			look_touch_index = -1
	elif event is InputEventScreenDrag:
		if event.index == look_touch_index:
			_rotate_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			mouse_looking = event.position.x >= viewport_size.x * 0.5 and event.position.y < look_area_bottom
		else:
			mouse_looking = false
	elif event is InputEventMouseMotion and mouse_looking:
		_rotate_camera(event.relative)

func _rotate_camera(delta: Vector2) -> void:
	camera_yaw -= delta.x * CAMERA_LOOK_SENSITIVITY
	camera_pitch = clamp(camera_pitch + delta.y * CAMERA_LOOK_SENSITIVITY, CAMERA_MIN_PITCH, CAMERA_MAX_PITCH)

func _build_world() -> void:
	var ground_mat := _mat(Color(0.22, 0.48, 0.20))
	var path_mat := _mat(Color(0.72, 0.68, 0.56))
	var trunk_mat := _mat(Color(0.30, 0.17, 0.09))
	var leaf_mat := _mat(Color(0.08, 0.34, 0.13))
	var bench_mat := _mat(Color(0.35, 0.20, 0.10))
	var bin_mat := _mat(Color(0.05, 0.30, 0.22))
	_add_box("Rumput Taman", Vector3(0, -0.25, 0), Vector3(42, 0.5, 42), ground_mat, true)
	_add_box("Jalur Pejalan Kaki", Vector3(0, 0.02, 0), Vector3(5, 0.08, 42), path_mat, false)
	_add_box("Jalur Melintang", Vector3(0, 0.04, 0), Vector3(42, 0.08, 4), path_mat, false)
	for x in [-16, -11, 11, 16]:
		for z in [-16, -9, 9, 16]:
			_add_tree(Vector3(x, 0, z), trunk_mat, leaf_mat)
	for z in [-7, 7]:
		_add_bench(Vector3(-5, 0, z), bench_mat)
		_add_bench(Vector3(5, 0, z), bench_mat)
	_add_bin(Vector3(3.8, 0, 5.0), bin_mat)
	_add_bin(Vector3(-3.8, 0, -5.0), bin_mat)
	_add_bin(Vector3(13, 0, 0), bin_mat)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -30, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.42, 0.68, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.65, 0.72, 0.78)
	environment.ambient_light_energy = 0.65
	env.environment = environment
	add_child(env)
	_add_trash(Vector3(-2.0, 0.15, 2.0), Color(0.9, 0.8, 0.12), "Botol Plastik")
	_add_trash(Vector3(2.2, 0.12, -2.5), Color(0.85, 0.25, 0.12), "Gelas Plastik")
	_add_trash(Vector3(-7.0, 0.12, 4.0), Color(0.9, 0.9, 0.82), "Kertas")
	_add_trash(Vector3(7.0, 0.12, -4.0), Color(0.75, 0.55, 0.18), "Daun Kering")
	_add_trash(Vector3(10.0, 0.12, 6.0), Color(0.12, 0.55, 0.85), "Botol Minum")
	_add_trash(Vector3(-12.0, 0.12, -3.0), Color(0.85, 0.25, 0.12), "Gelas Plastik")
	total_trash = trash_nodes.size()

func _build_player() -> void:
	var character_scene: PackedScene = load("res://karakter_pjlp_misi_taman.glb")
	if character_scene == null:
		_build_player_fallback()
		return

	player = CharacterBody3D.new()
	player.name = "PetugasTaman"
	player.position = Vector3(0, 0.0, 10)
	add_child(player)

	visual_root = Node3D.new()
	visual_root.name = "ModelManusiaPetugas"
	player.add_child(visual_root)

	var character_model := character_scene.instantiate() as Node3D
	character_model.name = "KarakterPJLP"
	# Model tevy memakai sumbu Y-up dan menghadap +Z, sama dengan orientasi Godot.
	character_model.rotation = Vector3.ZERO
	character_model.scale = Vector3.ONE
	visual_root.add_child(character_model)
	var animation_nodes := character_model.find_children("*", "AnimationPlayer", true, false)
	if not animation_nodes.is_empty():
		model_animation_player = animation_nodes[0] as AnimationPlayer
		if model_animation_player and model_animation_player.has_animation("idle"):
			model_animation_player.play("idle")

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.75
	collision.shape = shape
	collision.position.y = 0.875
	player.add_child(collision)

	camera = Camera3D.new()
	camera.position = Vector3(0, 7.5, 8.5)
	camera.current = true
	add_child(camera)

func _build_player_fallback() -> void:
	player = CharacterBody3D.new()
	player.name = "PetugasTaman"
	player.position = Vector3(0, 0.0, 10)
	add_child(player)

	visual_root = Node3D.new()
	visual_root.name = "ModelManusiaPetugas"
	player.add_child(visual_root)

	# Kaki dan sepatu dibuat terpisah supaya posisi berdiri/jongkok mudah dibaca.
	left_leg = _make_limb("KakiKiri", Vector3(-0.19, 0.83, 0), Vector3(0.25, 0.82, 0.25), Color(0.10, 0.16, 0.12), visual_root)
	right_leg = _make_limb("KakiKanan", Vector3(0.19, 0.83, 0), Vector3(0.25, 0.82, 0.25), Color(0.10, 0.16, 0.12), visual_root)
	_add_box_part(left_leg, "SepatuKiri", Vector3(0, -0.70, 0.13), Vector3(0.28, 0.16, 0.43), Color(0.07, 0.07, 0.06))
	_add_box_part(right_leg, "SepatuKanan", Vector3(0, -0.70, 0.13), Vector3(0.28, 0.16, 0.43), Color(0.07, 0.07, 0.06))

	upper_body = Node3D.new()
	upper_body.name = "BadanAtas"
	upper_body.position = Vector3(0, 0.82, 0)
	visual_root.add_child(upper_body)

	_add_box_part(upper_body, "SeragamHijau", Vector3(0, 0.43, 0), Vector3(0.72, 0.88, 0.38), Color(0.06, 0.30, 0.16))
	_add_box_part(upper_body, "SakuDada", Vector3(-0.20, 0.55, 0.198), Vector3(0.19, 0.20, 0.025), Color(0.12, 0.39, 0.22))
	_add_box_part(upper_body, "GarisReflektif", Vector3(0, 0.16, 0.198), Vector3(0.68, 0.055, 0.025), Color(0.88, 0.82, 0.28))

	var neck := MeshInstance3D.new()
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.10
	neck_mesh.bottom_radius = 0.10
	neck_mesh.height = 0.16
	neck.mesh = neck_mesh
	neck.position = Vector3(0, 0.91, 0)
	neck.material_override = _mat(Color(0.62, 0.40, 0.27))
	upper_body.add_child(neck)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.25
	head_mesh.height = 0.50
	head.mesh = head_mesh
	head.position = Vector3(0, 1.20, 0)
	head.material_override = _mat(Color(0.72, 0.49, 0.34))
	upper_body.add_child(head)

	# Topi petugas taman berwarna hijau tua.
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.19
	cap_mesh.bottom_radius = 0.25
	cap_mesh.height = 0.14
	cap.mesh = cap_mesh
	cap.position = Vector3(0, 1.43, 0)
	cap.material_override = _mat(Color(0.035, 0.18, 0.10))
	upper_body.add_child(cap)
	_add_box_part(upper_body, "VisorTopi", Vector3(0, 1.39, 0.20), Vector3(0.34, 0.045, 0.22), Color(0.035, 0.18, 0.10))

	left_arm = _make_limb("LenganKiri", Vector3(-0.43, 0.70, 0), Vector3(0.22, 0.72, 0.22), Color(0.06, 0.30, 0.16), upper_body)
	right_arm = _make_limb("LenganKanan", Vector3(0.43, 0.70, 0), Vector3(0.22, 0.72, 0.22), Color(0.06, 0.30, 0.16), upper_body)
	_add_sphere_part(left_arm, "TanganKiri", Vector3(0, -0.67, 0), 0.12, Color(0.72, 0.49, 0.34))
	_add_sphere_part(right_arm, "TanganKanan", Vector3(0, -0.67, 0), 0.12, Color(0.72, 0.49, 0.34))

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.7
	collision.shape = shape
	collision.position.y = 0.85
	player.add_child(collision)

	camera = Camera3D.new()
	camera.position = Vector3(0, 7.5, 8.5)
	camera.current = true
	add_child(camera)

func _add_box_part(parent: Node3D, part_name: String, part_position: Vector3, part_size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = part_size
	part.mesh = mesh
	part.position = part_position
	part.material_override = _mat(color)
	parent.add_child(part)
	return part

func _add_sphere_part(parent: Node3D, part_name: String, part_position: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	part.mesh = mesh
	part.position = part_position
	part.material_override = _mat(color)
	parent.add_child(part)
	return part

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 14
	panel.offset_top = 18
	panel.offset_right = -14
	panel.offset_bottom = 142
	layer.add_child(panel)

	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.text = "🌿 MISI TAMAN BERSIH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	column.add_child(title)
	mission_label = Label.new()
	mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_label.add_theme_font_size_override("font_size", 17)
	column.add_child(mission_label)
	score_label = Label.new()
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", 17)
	column.add_child(score_label)

	message_label = Label.new()
	message_label.anchor_left = 0.08
	message_label.anchor_top = 0.13
	message_label.anchor_right = 0.92
	message_label.anchor_bottom = 0.13
	message_label.offset_top = 4
	message_label.offset_bottom = 42
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 16)
	layer.add_child(message_label)

	var joystick_control = load("res://scripts/virtual_joystick.gd").new()
	joystick_control.anchor_left = 0.0
	joystick_control.anchor_top = 1.0
	joystick_control.anchor_right = 0.0
	joystick_control.anchor_bottom = 1.0
	joystick_control.offset_left = 22
	joystick_control.offset_top = -218
	joystick_control.offset_right = 202
	joystick_control.offset_bottom = -38
	layer.add_child(joystick_control)
	joystick_control.joystick_changed.connect(_set_joystick)

	var actions := VBoxContainer.new()
	actions.anchor_left = 1.0
	actions.anchor_top = 1.0
	actions.anchor_right = 1.0
	actions.anchor_bottom = 1.0
	actions.offset_left = -174
	actions.offset_top = -174
	actions.offset_right = -18
	actions.offset_bottom = -24
	actions.add_theme_constant_override("separation", 12)
	layer.add_child(actions)

	var run_button := Button.new()
	run_button.text = "LARI"
	run_button.custom_minimum_size = Vector2(150, 58)
	run_button.button_down.connect(func(): running = true)
	run_button.button_up.connect(func(): running = false)
	actions.add_child(run_button)

	clean_button = Button.new()
	clean_button.text = "AMBIL SAMPAH"
	clean_button.custom_minimum_size = Vector2(150, 68)
	clean_button.add_theme_font_size_override("font_size", 17)
	clean_button.pressed.connect(_collect_nearest_trash)
	actions.add_child(clean_button)

	var customize_button := Button.new()
	customize_button.text = "KUSTOMISASI"
	customize_button.custom_minimum_size = Vector2(150, 54)
	customize_button.pressed.connect(_toggle_customization)
	actions.add_child(customize_button)
	_build_customization_panel(layer)

func _make_limb(label: String, pivot_position: Vector3, limb_size: Vector3, color: Color, parent: Node3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	pivot.position = pivot_position
	parent.add_child(pivot)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = limb_size.x * 0.5
	mesh.height = limb_size.y
	mesh_instance.mesh = mesh
	mesh_instance.position.y = -limb_size.y * 0.38
	mesh_instance.material_override = _mat(color)
	pivot.add_child(mesh_instance)
	return pivot

func _update_character_animation(delta: float) -> void:
	# Imported GLB is a static mesh for now; keep smooth movement bob until rigging is added.
	if upper_body == null:
		var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
		if model_animation_player:
			var target_animation := "walk" if horizontal_speed > 0.35 else "idle"
			if pickup_animation_time > 0.0:
				target_animation = "wave"
				pickup_animation_time = maxf(0.0, pickup_animation_time - delta)
			if model_animation_player.has_animation(target_animation) and model_animation_player.current_animation != target_animation:
				model_animation_player.play(target_animation)
		elif pickup_animation_time > 0.0:
			pickup_animation_time = maxf(0.0, pickup_animation_time - delta)
		var bob := absf(sin(animation_clock * 2.0)) * 0.025 if horizontal_speed > 0.35 else 0.0
		visual_root.position.y = lerpf(visual_root.position.y, bob, 0.25)
		return
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var is_moving := horizontal_speed > 0.35
	var is_running := running or Input.is_key_pressed(KEY_SHIFT)
	var movement_rate := 12.0 if is_running else 8.0
	if is_moving:
		animation_clock += delta * movement_rate
	var swing := sin(animation_clock) * (0.85 if is_running else 0.55) if is_moving else 0.0
	var target_bob: float = abs(sin(animation_clock * 2.0)) * (0.07 if is_running else 0.035) if is_moving else 0.0
	if pickup_animation_time > 0.0:
		pickup_animation_time = maxf(0.0, pickup_animation_time - delta)
		var progress := 1.0 - pickup_animation_time / 0.75
		var crouch := sin(progress * PI)
		visual_root.position.y = lerpf(visual_root.position.y, -0.16 * crouch, 0.35)
		upper_body.rotation.x = lerpf(upper_body.rotation.x, deg_to_rad(24.0) * crouch, 0.35)
		left_arm.rotation.x = lerpf(left_arm.rotation.x, deg_to_rad(-65.0) * crouch, 0.35)
		right_arm.rotation.x = lerpf(right_arm.rotation.x, deg_to_rad(-65.0) * crouch, 0.35)
		left_leg.rotation.x = lerpf(left_leg.rotation.x, deg_to_rad(48.0) * crouch, 0.35)
		right_leg.rotation.x = lerpf(right_leg.rotation.x, deg_to_rad(48.0) * crouch, 0.35)
	else:
		visual_root.position.y = lerpf(visual_root.position.y, target_bob, 0.25)
		upper_body.rotation.x = lerpf(upper_body.rotation.x, 0.0, 0.25)
		left_arm.rotation.x = lerpf(left_arm.rotation.x, swing * 0.75, 0.3)
		right_arm.rotation.x = lerpf(right_arm.rotation.x, -swing * 0.75, 0.3)
		left_leg.rotation.x = lerpf(left_leg.rotation.x, -swing, 0.3)
		right_leg.rotation.x = lerpf(right_leg.rotation.x, swing, 0.3)

func _set_joystick(direction: Vector2) -> void:
	joystick = direction

func _clear_joystick(direction: Vector2) -> void:
	if joystick == direction:
		joystick = Vector2.ZERO

func _add_tree(pos: Vector3, trunk_mat: Material, leaf_mat: Material) -> void:
	_add_box("Batang Pohon", pos + Vector3(0, 1.1, 0), Vector3(0.55, 2.2, 0.55), trunk_mat, false)
	var crown := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.65
	mesh.height = 3.2
	crown.mesh = mesh
	crown.position = pos + Vector3(0, 3.0, 0)
	crown.material_override = leaf_mat
	add_child(crown)

func _add_bench(pos: Vector3, material: Material) -> void:
	_add_box("Bangku Taman", pos + Vector3(0, 0.55, 0), Vector3(2.2, 0.18, 0.65), material, false)
	for x in [-0.8, 0.8]:
		_add_box("Kaki Bangku", pos + Vector3(x, 0.25, 0), Vector3(0.16, 0.55, 0.5), material, false)

func _add_bin(pos: Vector3, material: Material) -> void:
	_add_box("Tempat Sampah", pos + Vector3(0, 0.55, 0), Vector3(0.8, 1.1, 0.8), material, false)
	var label := Label3D.new()
	label.text = "SAMPAH"
	label.font_size = 32
	label.position = pos + Vector3(0, 1.3, 0.42)
	label.modulate = Color.WHITE
	add_child(label)

func _add_trash(pos: Vector3, color: Color, kind: String) -> void:
	var item := MeshInstance3D.new()
	item.name = kind
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.42, 0.38, 0.32)
	item.mesh = mesh
	item.position = pos
	item.material_override = _mat(color)
	item.set_meta("kind", kind)
	add_child(item)
	trash_nodes.append(item)

func _add_box(label: String, pos: Vector3, size: Vector3, material: Material, collision: bool) -> void:
	var body: Node3D
	if collision:
		var static_body := StaticBody3D.new()
		add_child(static_body)
		body = static_body
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		static_body.add_child(shape_node)
	else:
		body = Node3D.new()
		add_child(body)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos
	mesh_instance.name = label
	body.add_child(mesh_instance)
	if collision and body is StaticBody3D:
		(body as StaticBody3D).position = Vector3.ZERO

func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material

func _update_nearest_trash() -> void:
	var nearest := 999.0
	for item in trash_nodes:
		if is_instance_valid(item):
			nearest = min(nearest, player.global_position.distance_to(item.global_position))
	clean_button.disabled = nearest > INTERACT_DISTANCE
	if nearest <= INTERACT_DISTANCE:
		message_label.text = "Sampah ditemukan! Tekan AMBIL SAMPAH."
	else:
		message_label.text = "Jelajahi taman dan cari sampah."

func _collect_nearest_trash() -> void:
	var nearest_item: Node3D = null
	var nearest := INTERACT_DISTANCE
	for item in trash_nodes:
		if is_instance_valid(item):
			var distance := player.global_position.distance_to(item.global_position)
			if distance < nearest:
				nearest = distance
				nearest_item = item
	if nearest_item == null:
		message_label.text = "Dekati sampah terlebih dahulu."
		return
	pickup_animation_time = 0.75
	nearest_item.queue_free()
	trash_nodes.erase(nearest_item)
	collected += 1
	score += 100
	message_label.text = "Bagus! Sampah berhasil dibersihkan. +100 poin"
	_update_hud()

func _update_hud() -> void:
	if mission_label:
		mission_label.text = "Misi: Bersihkan sampah taman"
	if score_label:
		score_label.text = "Sampah: %d/%d   |   Poin: %d" % [collected, total_trash, score]

func _build_customization_panel(layer: CanvasLayer) -> void:
	customization_panel = PanelContainer.new()
	customization_panel.anchor_left = 0.08
	customization_panel.anchor_top = 0.22
	customization_panel.anchor_right = 0.92
	customization_panel.anchor_bottom = 0.22
	customization_panel.offset_top = 0
	customization_panel.offset_bottom = 390
	customization_panel.visible = false
	layer.add_child(customization_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	customization_panel.add_child(column)
	var heading := Label.new()
	heading.text = "KUSTOMISASI PETUGAS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 21)
	column.add_child(heading)
	uniform_option = _add_custom_option(column, "Atasan", ["Kaos hijau lengan pendek", "Rompi keselamatan", "Seragam hijau tua"])
	pants_option = _add_custom_option(column, "Celana", ["Cargo hitam", "Celana hijau"])
	head_option = _add_custom_option(column, "Penutup kepala", ["Tanpa penutup kepala", "Topi petugas", "Helm putih"])
	skin_option = _add_custom_option(column, "Warna kulit", ["Sawo matang", "Cokelat gelap", "Cokelat terang"])
	body_option = _add_custom_option(column, "Bentuk tubuh", ["Normal", "Kurus", "Berisi"])
	var apply_button := Button.new()
	apply_button.text = "TERAPKAN"
	apply_button.custom_minimum_size.y = 48
	apply_button.pressed.connect(_apply_character_customization)
	column.add_child(apply_button)
	var close_button := Button.new()
	close_button.text = "TUTUP"
	close_button.pressed.connect(_toggle_customization)
	column.add_child(close_button)
	uniform_option.select(0)
	pants_option.select(0)
	head_option.select(0)
	skin_option.select(0)
	body_option.select(0)

func _add_custom_option(parent: VBoxContainer, caption: String, choices: Array) -> OptionButton:
	var label := Label.new()
	label.text = caption
	parent.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size.y = 42
	for choice in choices:
		option.add_item(choice)
	parent.add_child(option)
	return option

func _toggle_customization() -> void:
	if customization_panel:
		customization_panel.visible = not customization_panel.visible

func _apply_character_customization() -> void:
	if visual_root == null:
		return
	var upper_choice := uniform_option.get_item_text(uniform_option.selected)
	var pants_choice := pants_option.get_item_text(pants_option.selected)
	var head_choice := head_option.get_item_text(head_option.selected)
	var skin_choice := skin_option.get_item_text(skin_option.selected)
	var upper_color := Color(0.38, 0.76, 0.24)
	if upper_choice == "Rompi keselamatan":
		upper_color = Color(0.38, 0.76, 0.24)
	elif upper_choice == "Seragam hijau tua":
		upper_color = Color(0.12, 0.38, 0.13)
	var pants_color := Color(0.035, 0.04, 0.045) if pants_choice == "Cargo hitam" else Color(0.08, 0.20, 0.11)
	var skin_color := Color(0.48, 0.29, 0.19)
	if skin_choice == "Cokelat gelap":
		skin_color = Color(0.30, 0.16, 0.10)
	elif skin_choice == "Cokelat terang":
		skin_color = Color(0.66, 0.43, 0.29)
	var body_choice := body_option.get_item_text(body_option.selected)
	visual_root.scale = Vector3(0.90, 1.0, 1.0) if body_choice == "Kurus" else (Vector3(1.10, 1.0, 1.0) if body_choice == "Berisi" else Vector3.ONE)
	_apply_model_materials(visual_root, upper_color, pants_color, skin_color, head_choice)
	message_label.text = "Tampilan petugas berhasil diperbarui."
	customization_panel.visible = false

func _apply_model_materials(node: Node, upper_color: Color, pants_color: Color, skin_color: Color, head_choice: String) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mesh_instance := child as MeshInstance3D
			var node_name := mesh_instance.name.to_lower()
			var surface_count := mesh_instance.mesh.get_surface_count() if mesh_instance.mesh else 0
			for surface_index in range(surface_count):
				var source_material := mesh_instance.get_active_material(surface_index)
				var material_name := source_material.resource_name.to_lower() if source_material else ""
				var combined_name := node_name + " " + material_name
				var chosen_color := upper_color
				var is_skin := combined_name.contains("skin") or combined_name.contains("face") or combined_name.contains("hand")
				var is_pants := combined_name.contains("pant") or combined_name.contains("trouser") or combined_name.contains("lower") or combined_name.contains("boot") or combined_name.contains("shoe")
				if source_material is StandardMaterial3D:
					var original := source_material as StandardMaterial3D
					var base := original.albedo_color
					# Road-worker asset uses generic material names. Preserve skin and dark workwear by their base colors.
					if base.r > base.g * 1.12 and base.r > base.b * 1.12 and base.r > 0.18:
						is_skin = true
					elif (base.r + base.g + base.b) / 3.0 < 0.18:
						is_pants = true
				if is_skin:
					chosen_color = skin_color
				elif is_pants:
					chosen_color = pants_color
				var new_material := StandardMaterial3D.new()
				if source_material is StandardMaterial3D:
					new_material = (source_material as StandardMaterial3D).duplicate()
				# Remove baked color textures so the selected uniform color is visible consistently.
				new_material.albedo_texture = null
				new_material.albedo_color = chosen_color
				mesh_instance.set_surface_override_material(surface_index, new_material)
			if node_name.contains("helmet") or node_name.contains("hardhat") or node_name.contains("hat") or node_name.contains("cap"):
				mesh_instance.visible = head_choice != "Tanpa penutup kepala"
		_apply_model_materials(child, upper_color, pants_color, skin_color, head_choice)
