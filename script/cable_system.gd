
extends Node2D


# ==================================================
# 1. REFERENCES
# ==================================================

# ==================================================
# REFERENCES - GROUP BASED
# ==================================================

@onready var player: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

@onready var connector_a: Area2D = (
	get_tree().get_first_node_in_group("connector_a")
	as Area2D
)

@onready var connector_b: Area2D = (
	get_tree().get_first_node_in_group("connector_b")
	as Area2D
)

@onready var prompt: Label = (
	get_tree().get_first_node_in_group("interaction_prompt") as Label
)

@onready var sprite_a: AnimatedSprite2D = (
	connector_a.get_node_or_null("AnimatedSprite2D")
	as AnimatedSprite2D
	if connector_a != null else null
)

@onready var sprite_b: AnimatedSprite2D = (
	connector_b.get_node_or_null("AnimatedSprite2D")
	as AnimatedSprite2D
	if connector_b != null else null
)

# ==================================================
# 2. APPEARANCE SETTINGS
# ==================================================

@export_group("Cable Appearance")

# صفر يعني حساب السمك تلقائياً
@export var line_width_override: float = 0.0

@export var line_width_multiplier: float = 1.0

# المسافة بين اللاعب ورأس السلك
@export var head_offset: float = 1.0


# ==================================================
# 3. ROTATION SETTINGS
# ==================================================

@export_group("Cable Rotation")

@export var head_rotation_offset: float = 180.0

@export var corner_rotation_offset: float = 0.0

@export var connector_rotation_offset: float = 0.0

# اتجاه ذراعي الزاوية الأصليين في رسمتك
const CORNER_ARM_A := Vector2.DOWN
const CORNER_ARM_B := Vector2.RIGHT


# ==================================================
# 4. CONNECTION SETTINGS
# ==================================================

@export_group("Connection")

@export var connection_alignment_tolerance: float = 18.0

@export var connection_forward_tolerance: float = 32.0


# ==================================================
# 5. RENDERING SETTINGS
# ==================================================

@export_group("Rendering")

@export var wire_z_index: int = 0
@export var corner_z_index: int = 1
@export var head_z_index: int = 2


# ==================================================
# 6. DEATH SETTINGS
# ==================================================

@export_group("Death")

@export var death_reload_delay: float = 1.2


# ==================================================
# 7. STATE
# ==================================================

var is_carrying: bool = false

var cable_is_connected: bool = false

var is_dead: bool = false

# قاعدة البداية
var pickup_connector: Area2D = null

# قاعدة النهاية
var target_connector: Area2D = null

# جسم السلك
var cable_line: Line2D

# رأس السلك
var head_piece: AnimatedSprite2D

# الزوايا
var corner_pieces: Array[AnimatedSprite2D] = []

# موضع اللاعب السابق
var last_player_position := Vector2.ZERO

# نقطة بداية المقطع الحالي
var segment_anchor_world := Vector2.ZERO

# اتجاه الحركة السابق
var last_direction := Vector2.ZERO

# دوران القاعدتين الأصلي
var connector_a_initial_rotation := 0.0
var connector_b_initial_rotation := 0.0

var wire_profile_height: int = 0


# ==================================================
# 8. READY
# ==================================================

func _ready() -> void:

	# قراءة موضع اللاعب بعد تحديث حركته
	process_physics_priority = 1

	if not _validate_references():
		set_physics_process(false)
		return

	# اللاعب والمجموعة
	player.add_to_group("player")

	add_to_group("cable_system")

	# مشاركة الرسومات بين القاعدتين
	sprite_b.sprite_frames = sprite_a.sprite_frames

	if not _validate_animations():
		set_physics_process(false)
		return

	if not InputMap.has_action("interact"):

		push_error("Missing Input Map action: interact")

		set_physics_process(false)

		return

	# تفعيل مناطق القواعد
	connector_a.monitoring = true
	connector_b.monitoring = true

	# السماح بمراقبة طبقة اللاعب
	connector_a.collision_mask |= player.collision_layer
	connector_b.collision_mask |= player.collision_layer

	# حفظ الدوران الأصلي
	connector_a_initial_rotation = sprite_a.global_rotation
	connector_b_initial_rotation = sprite_b.global_rotation

	# ترتيب الطبقات
	player.z_index = maxi(player.z_index, 3)

	sprite_a.z_index = 2
	sprite_b.z_index = 2

	# إنشاء السلك
	if not _create_cable_line():

		set_physics_process(false)

		return

	# الحالة الأولية
	_set_connector_animation(connector_a, &"default")

	_set_connector_animation(connector_b, &"default")

	if prompt != null:
		prompt.visible = false

	print("CableSystem initialized!")


# ==================================================
# 9. VALIDATION
# ==================================================

func _validate_references() -> bool:

	if player == null:
		push_error("CableSystem: Player not found.")
		return false

	if connector_a == null or connector_b == null:
		push_error("CableSystem: Connectors not found.")
		return false

	if sprite_a == null or sprite_b == null:
		push_error("CableSystem: Connector sprites not found.")
		return false

	if sprite_a.sprite_frames == null:
		push_error("CableSystem: Missing SpriteFrames.")
		return false

	if head_offset < 0.0:
		push_error("CableSystem: Invalid head offset.")
		return false

	if line_width_multiplier <= 0.0:
		push_error("CableSystem: Invalid line width multiplier.")
		return false

	return true


func _validate_animations() -> bool:

	var required: Array[StringName] = [
		&"default",
		&"default_connecting",
		&"wire",
		&"with_the_player",
		&"corner"
	]

	for animation_name in required:

		if not sprite_a.sprite_frames.has_animation(animation_name):

			push_error(
				"Missing animation: " + String(animation_name)
			)

			return false

		if sprite_a.sprite_frames.get_frame_count(animation_name) == 0:

			push_error(
				"Empty animation: " + String(animation_name)
			)

			return false

	return true


# ==================================================
# 10. EXTRACT IMAGE FROM FRAME
# ==================================================

func _get_frame_image(texture: Texture2D) -> Image:

	if texture is AtlasTexture:

		var atlas_texture := texture as AtlasTexture

		var atlas_image := atlas_texture.atlas.get_image()

		if atlas_image == null or atlas_image.is_empty():
			return null

		var region := Rect2i(
			Vector2i(atlas_texture.region.position),
			Vector2i(atlas_texture.region.size)
		)

		var cropped_image := atlas_image.get_region(region)

		return cropped_image

	return texture.get_image()


# ==================================================
# 11. BUILD WIRE PROFILE
# ==================================================

func _build_wire_profile_texture() -> Texture2D:

	var frame_texture := (
		sprite_a.sprite_frames.get_frame_texture(&"wire", 0)
	)

	if frame_texture == null:
		push_error("Cannot read wire frame.")
		return null

	var source_image := _get_frame_image(frame_texture)

	if source_image == null or source_image.is_empty():

		push_error("Cannot extract wire image.")

		return null

	# أخذ العمود الأوسط
	var sample_x := source_image.get_width() / 2

	var top_y := -1

	var bottom_y := -1

	# اكتشاف حدود رسمة السلك
	for y in range(source_image.get_height()):

		var pixel := source_image.get_pixel(sample_x, y)

		if pixel.a > 0.5:

			if top_y == -1:
				top_y = y

			bottom_y = y

	if top_y == -1 or bottom_y <= top_y:

		push_error("Cannot extract wire cross section.")

		return null

	wire_profile_height = bottom_y - top_y + 1

	# صورة بعمود واحد
	var profile_image := Image.create(
		1,
		wire_profile_height,
		false,
		Image.FORMAT_RGBA8
	)

	# نسخ المقطع الأصلي
	for y in range(wire_profile_height):

		var pixel := source_image.get_pixel(
			sample_x,
			top_y + y
		)

		profile_image.set_pixel(0, y, pixel)

	return ImageTexture.create_from_image(profile_image)


# ==================================================
# 12. CREATE LINE2D
# ==================================================

func _create_cable_line() -> bool:

	var profile_texture := _build_wire_profile_texture()

	if profile_texture == null:
		return false

	cable_line = Line2D.new()

	cable_line.name = "CablePath"

	cable_line.texture = profile_texture

	cable_line.texture_mode = Line2D.LINE_TEXTURE_TILE

	cable_line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	cable_line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	cable_line.joint_mode = Line2D.LINE_JOINT_SHARP

	cable_line.sharp_limit = 2.0

	cable_line.begin_cap_mode = Line2D.LINE_CAP_NONE

	cable_line.end_cap_mode = Line2D.LINE_CAP_NONE

	cable_line.antialiased = false

	cable_line.default_color = Color.WHITE

	# حساب السمك من الرسم الأصلي
	var source_scale_y := absf(sprite_a.global_scale.y)

	if line_width_override > 0.0:

		cable_line.width = line_width_override

	else:

		cable_line.width = (
			wire_profile_height
			* source_scale_y
			* line_width_multiplier
		)

	cable_line.z_index = wire_z_index

	cable_line.visible = false

	add_child(cable_line)

	print("Cable line width: ", cable_line.width)

	return true


# ==================================================
# 13. MAIN LOOP
# ==================================================

func _physics_process(_delta: float) -> void:

	if is_dead:
		return

	if is_carrying:
		_update_cable_path()

	if Input.is_action_just_pressed("interact"):

		if is_carrying:

			if _is_near_target():
				_connect_cable()
			else:
				_cancel_cable()

		elif not cable_is_connected:

			var nearby := _get_nearest_connector()

			if nearby != null:
				_pickup_cable(nearby)

	_update_prompt()


# ==================================================
# 14. CONNECTOR DETECTION
# ==================================================

func _is_player_inside(connector: Area2D) -> bool:

	if connector == null:
		return false

	return connector.overlaps_body(player)


func _get_nearest_connector() -> Area2D:

	var inside_a := _is_player_inside(connector_a)

	var inside_b := _is_player_inside(connector_b)

	if not inside_a and not inside_b:
		return null

	if inside_a and not inside_b:
		return connector_a

	if inside_b and not inside_a:
		return connector_b

	var distance_a := player.global_position.distance_to(
		connector_a.global_position
	)

	var distance_b := player.global_position.distance_to(
		connector_b.global_position
	)

	return connector_a if distance_a <= distance_b else connector_b


func _get_connector_sprite(
	connector: Area2D
) -> AnimatedSprite2D:

	if connector == connector_a:
		return sprite_a

	return sprite_b


# ==================================================
# 15. PICKUP
# ==================================================

func _pickup_cable(connector: Area2D) -> void:

	is_carrying = true

	pickup_connector = connector

	if connector == connector_a:
		target_connector = connector_b
	else:
		target_connector = connector_a

	_set_connector_animation(
		pickup_connector,
		&"default_connecting"
	)

	_set_connector_animation(
		target_connector,
		&"default"
	)

	# مسح أي مسار سابق
	cable_line.clear_points()

	cable_line.visible = false

	_clear_corner_pieces()

	last_direction = Vector2.ZERO

	last_player_position = player.global_position

	segment_anchor_world = pickup_connector.global_position

	# إنشاء رأس السلك
	head_piece = _create_sprite_piece(
		&"with_the_player",
		player.global_position,
		0.0,
		head_z_index
	)

	print("Cable picked up!")


# ==================================================
# 16. UPDATE CABLE PATH
# ==================================================

func _update_cable_path() -> void:

	var current_position := player.global_position

	var movement := current_position - last_player_position

	if movement.length_squared() < 0.0001:
		return

	var direction := _get_cardinal_direction(movement)

	# أول حركة
	if last_direction == Vector2.ZERO:

		_begin_cable_path(
			direction,
			current_position
		)

	# انعطاف
	elif direction != last_direction:

		_handle_turn(
			direction,
			current_position
		)

	# استمرار مستقيم
	else:

		var endpoint := _project_to_axis(
			current_position,
			direction,
			segment_anchor_world
		)

		_update_line_end(endpoint)

		_update_head(endpoint, direction)

	last_player_position = current_position


# ==================================================
# 17. CARDINAL DIRECTION
# ==================================================

func _get_cardinal_direction(movement: Vector2) -> Vector2:

	if absf(movement.x) > absf(movement.y):

		return Vector2.RIGHT if movement.x > 0.0 else Vector2.LEFT

	return Vector2.DOWN if movement.y > 0.0 else Vector2.UP


# ==================================================
# 18. PROJECT POINT TO AXIS
# ==================================================

# يمنع الخط من الميل بسبب اختلاف إحداثيات بسيطة
# في موضع اللاعب

func _project_to_axis(
	point: Vector2,
	direction: Vector2,
	anchor: Vector2
) -> Vector2:

	if direction.x != 0.0:

		return Vector2(
			point.x,
			anchor.y
		)

	return Vector2(
		anchor.x,
		point.y
	)


# ==================================================
# 19. ADD LINE POINT
# ==================================================

func _add_line_point(world_position: Vector2) -> void:

	var local_position := cable_line.to_local(world_position)

	if cable_line.get_point_count() > 0:

		var last_index := cable_line.get_point_count() - 1

		var last_point := cable_line.get_point_position(last_index)

		if last_point.distance_to(local_position) < 0.5:
			return

	cable_line.add_point(local_position)


# ==================================================
# 20. UPDATE LINE END
# ==================================================

func _update_line_end(world_position: Vector2) -> void:

	var local_position := cable_line.to_local(world_position)

	if cable_line.get_point_count() < 2:

		_add_line_point(world_position)

		return

	var last_index := cable_line.get_point_count() - 1

	cable_line.set_point_position(
		last_index,
		local_position
	)


# ==================================================
# 21. GET LINE END IN WORLD
# ==================================================

func _get_line_end_world() -> Vector2:

	if cable_line.get_point_count() == 0:
		return Vector2.ZERO

	var last_index := cable_line.get_point_count() - 1

	return cable_line.to_global(
		cable_line.get_point_position(last_index)
	)


# ==================================================
# 22. BEGIN CABLE PATH
# ==================================================

func _begin_cable_path(
	direction: Vector2,
	current_position: Vector2
) -> void:

	last_direction = direction

	# توجيه القاعدة دون تدوير Area2D
	var start_sprite := _get_connector_sprite(pickup_connector)

	start_sprite.global_rotation = (
		direction.angle()
		+ deg_to_rad(connector_rotation_offset)
	)

	# نقطة البداية عند القاعدة
	var start_point := pickup_connector.global_position

	segment_anchor_world = start_point

	# نقطة النهاية على محور مستقيم
	var end_point := _project_to_axis(
		current_position,
		direction,
		start_point
	)

	cable_line.clear_points()

	_add_line_point(start_point)

	_add_line_point(end_point)

	cable_line.visible = true

	_update_head(end_point, direction)


# ==================================================
# 23. UPDATE HEAD
# ==================================================

func _update_head(
	endpoint: Vector2,
	direction: Vector2
) -> void:

	if not is_instance_valid(head_piece):
		return

	head_piece.global_position = (
		endpoint - direction * head_offset
	)

	head_piece.global_rotation = (
		direction.angle()
		+ deg_to_rad(head_rotation_offset)
	)

	head_piece.flip_h = false
	head_piece.flip_v = false


# ==================================================
# 24. HANDLE TURN
# ==================================================

func _handle_turn(
	new_direction: Vector2,
	current_position: Vector2
) -> void:

	if not is_instance_valid(head_piece):
		return

	var old_direction := last_direction

	# نقطة الانعطاف هي آخر نقطة فعلية في المسار
	var turn_point := _get_line_end_world()

	var is_reverse := old_direction.dot(new_direction) < -0.9

	# إذا لم يكن انعكاساً بزاوية 180
	if not is_reverse:

		var corner_piece := _create_sprite_piece(
			&"corner",
			turn_point,
			0.0,
			corner_z_index
		)

		_orient_corner(
			corner_piece,
			old_direction,
			new_direction
		)

		corner_pieces.append(corner_piece)

	# بدء المقطع الجديد من الزاوية
	segment_anchor_world = turn_point

	var new_endpoint := _project_to_axis(
		current_position,
		new_direction,
		turn_point
	)

	_add_line_point(new_endpoint)

	last_direction = new_direction

	_update_head(
		new_endpoint,
		new_direction
	)


# ==================================================
# 25. CORNER ORIENTATION
# ==================================================

func _orient_corner(
	piece: AnimatedSprite2D,
	incoming: Vector2,
	outgoing: Vector2
) -> void:

	# الذراع المتجه إلى المسار السابق
	var target_a := -incoming

	# الذراع المتجه إلى المسار الجديد
	var target_b := outgoing

	for flip_h_value in [false, true]:

		for flip_v_value in [false, true]:

			for quarter_turn in range(4):

				var angle := float(quarter_turn) * PI / 2.0

				var flip_h := bool(flip_h_value)

				var flip_v := bool(flip_v_value)

				var arm_a := _transform_corner_arm(
					CORNER_ARM_A,
					flip_h,
					flip_v,
					angle
				)

				var arm_b := _transform_corner_arm(
					CORNER_ARM_B,
					flip_h,
					flip_v,
					angle
				)

				var direct_match := (
					arm_a == target_a
					and arm_b == target_b
				)

				var reverse_match := (
					arm_a == target_b
					and arm_b == target_a
				)

				if direct_match or reverse_match:

					piece.flip_h = flip_h

					piece.flip_v = flip_v

					piece.global_rotation = (
						angle
						+ deg_to_rad(corner_rotation_offset)
					)

					return

	# اتجاه احتياطي
	piece.global_rotation = (
		incoming.angle()
		+ deg_to_rad(corner_rotation_offset)
	)


func _transform_corner_arm(
	arm: Vector2,
	flip_h: bool,
	flip_v: bool,
	angle: float
) -> Vector2:

	var result := arm

	if flip_h:
		result.x = -result.x

	if flip_v:
		result.y = -result.y

	return result.rotated(angle).round()


# ==================================================
# 26. CREATE SPRITE PIECE
# ==================================================

func _create_sprite_piece(
	animation_name: StringName,
	world_position: Vector2,
	angle: float,
	piece_z_index: int
) -> AnimatedSprite2D:

	var piece := AnimatedSprite2D.new()

	piece.sprite_frames = sprite_a.sprite_frames

	piece.centered = sprite_a.centered

	piece.offset = sprite_a.offset

	piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	piece.animation = animation_name

	piece.frame = 0

	piece.stop()

	add_child(piece)

	# المحافظة على حجم الرسومات الأصلية
	piece.global_scale = sprite_a.global_scale

	piece.global_position = world_position

	piece.global_rotation = angle

	piece.z_index = piece_z_index

	return piece


# ==================================================
# 27. CLEAR CORNERS
# ==================================================

func _clear_corner_pieces() -> void:

	for piece in corner_pieces:

		if is_instance_valid(piece):
			piece.queue_free()

	corner_pieces.clear()


# ==================================================
# 28. CONNECTOR ANIMATION
# ==================================================

func _set_connector_animation(
	connector: Area2D,
	animation_name: StringName
) -> void:

	var sprite := _get_connector_sprite(connector)

	sprite.stop()

	sprite.animation = animation_name

	sprite.frame = 0


# ==================================================
# 29. TARGET DETECTION
# ==================================================


func _is_near_target() -> bool:

	if target_connector == null:
		return false

	if last_direction == Vector2.ZERO:
		return false

	if not _is_player_inside(target_connector):
		return false

	var to_target := (
		target_connector.global_position
		- player.global_position
	)

	var forward_distance := to_target.dot(last_direction)

	if forward_distance < -connection_forward_tolerance:
		return false

	var side_distance := absf(
		to_target.cross(last_direction)
	)

	if side_distance > connection_alignment_tolerance:
		return false

	return true


# ==================================================
# 30. CONNECT
# ==================================================

func _show_level_complete() -> void:

	print("Searching for LevelComplete...")

	var completion_screen := (
		get_tree().get_first_node_in_group("level_complete")
	)

	if completion_screen == null:

		push_error("LevelComplete node not found in group!")

		return

	print("LevelComplete found!")

	completion_screen.call_deferred("show_screen")

func _connect_cable() -> void:

	if not _is_near_target():
		return

	# إكمال المسار حتى القاعدة
	var final_point := _project_to_axis(
		target_connector.global_position,
		last_direction,
		segment_anchor_world
	)

	_update_line_end(final_point)

	# تغيير حالة القاعدة المستهدفة
	_set_connector_animation(
		target_connector,
		&"default_connecting"
	)

	var end_sprite := _get_connector_sprite(target_connector)

	end_sprite.global_rotation = (
		(-last_direction).angle()
		+ deg_to_rad(connector_rotation_offset)
	)

	# إنهاء الحمل
	is_carrying = false

	cable_is_connected = true

	if is_instance_valid(head_piece):
		head_piece.queue_free()

	head_piece = null

	pickup_connector = null

	target_connector = null

	if prompt != null:
		prompt.visible = false

	print("Cable connected successfully!")
	_show_level_complete()

# ==================================================
# 31. CANCEL
# ==================================================

func _cancel_cable() -> void:

	is_carrying = false

	cable_is_connected = false

	# مسح الخط
	cable_line.clear_points()

	cable_line.visible = false

	# حذف الزوايا
	_clear_corner_pieces()

	# حذف الرأس
	if is_instance_valid(head_piece):
		head_piece.queue_free()

	head_piece = null

	# إعادة القاعدتين
	_set_connector_animation(
		connector_a,
		&"default"
	)

	_set_connector_animation(
		connector_b,
		&"default"
	)

	# إعادة الدوران
	sprite_a.global_rotation = connector_a_initial_rotation

	sprite_b.global_rotation = connector_b_initial_rotation

	# إعادة البيانات
	pickup_connector = null

	target_connector = null

	last_direction = Vector2.ZERO

	segment_anchor_world = Vector2.ZERO

	if prompt != null:
		prompt.visible = false

	print("Cable cancelled!")


# ==================================================
# 32. DEATH FROM WATER
# ==================================================

func on_water_touched(body: Node2D) -> void:

	# التحقق من هوية اللاعب
	if body != player:
		return

	# الموت فقط أثناء حمل السلك
	if not is_carrying:
		return

	# منع تكرار الموت
	if is_dead:
		return

	is_dead = true

	print("Player died from water!")

	# إيقاف حركة اللاعب
	player.velocity = Vector2.ZERO

	player.set_physics_process(false)

	player.set_process(false)

	player.visible = false

	# تعطيل التصادم
	player.collision_layer = 0

	player.collision_mask = 0

	var player_shape := player.get_node_or_null(
		"CollisionShape2D"
	) as CollisionShape2D

	if player_shape != null:
		player_shape.set_deferred("disabled", true)

	# إيقاف حمل السلك
	is_carrying = false

	# إخفاء الرسالة
	if prompt != null:
		prompt.visible = false

	# إيقاف جميع مولدات الماء
	for spawner in get_tree().get_nodes_in_group("water_spawners"):

		spawner.call("stop_spawning")

	# حذف جميع القطرات الموجودة
	for drop in get_tree().get_nodes_in_group("water_drops"):

		drop.queue_free()

	# انتظار ثم إعادة المرحلة
	await get_tree().create_timer(
		death_reload_delay
	).timeout

	if is_inside_tree():
		get_tree().reload_current_scene()


# ==================================================
# 33. PROMPT
# ==================================================

func _update_prompt() -> void:

	if prompt == null:
		return

	if is_dead or cable_is_connected:

		prompt.visible = false

		return

	if is_carrying:

		if _is_near_target():

			prompt.text = "اضغط E للوصل"

		else:

			prompt.text = "اضغط E للإلغاء"

	else:

		var nearby := _get_nearest_connector()

		if nearby == null:

			prompt.visible = false

			return

		prompt.text = "اضغط E للالتقاط"

	prompt.visible = true

	_position_prompt()


# ==================================================
# 34. PROMPT POSITION
# ==================================================

func _position_prompt() -> void:

	var screen_position := (
		get_viewport().get_canvas_transform()
		* player.global_position
	)

	prompt.position = (
		screen_position
		- Vector2(
			prompt.size.x / 2.0,
			prompt.size.y + 40
		)
	)
