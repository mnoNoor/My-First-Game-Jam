
extends Node2D


# ==================================================
# 1. WATER SCENE
# ==================================================

# تحميل مشهد القطرة تلقائياً
const WATER_DROP_SCENE: PackedScene = preload(
	"res://scene/water_drop.tscn"
)


# ==================================================
# 2. SPAWN AREA
# ==================================================

@export_group("Spawn Area")

# عرض وارتفاع منطقة التوليد
@export var spawn_area_size: Vector2 = Vector2(760, 30)


# ==================================================
# 3. RAIN SETTINGS
# ==================================================

@export_group("Rain")

@export var min_drops_per_wave: int = 12
@export var max_drops_per_wave: int = 16

@export var min_wave_interval: float = 1.2
@export var max_wave_interval: float = 2.0

@export var max_active_drops: int = 60


# ==================================================
# 4. PHYSICS SETTINGS
# ==================================================

@export_group("Physics")

@export var min_gravity_scale: float = 0.65
@export var max_gravity_scale: float = 0.9

@export var min_initial_speed: float = 0.0
@export var max_initial_speed: float = 35.0

@export var drop_lifetime: float = 10.0


# ==================================================
# 5. RENDERING
# ==================================================

@export_group("Rendering")

@export var water_z_index: int = 5


# ==================================================
# 6. REFERENCES
# ==================================================

@onready var player: CharacterBody2D = $"../Player"

@onready var cable_system: Node = $"../CableSystem"

@onready var cleanup_area: Area2D = $"../WaterCleanup"


# ==================================================
# 7. STATE
# ==================================================

var stopped: bool = false

var wave_timer: Timer


# ==================================================
# 8. READY
# ==================================================

func _ready() -> void:

	randomize()

	if player == null:
		push_error("WaterSpawner: Player not found.")
		set_process(false)
		return

	if cable_system == null:
		push_error("WaterSpawner: CableSystem not found.")
		set_process(false)
		return

	if cleanup_area == null:
		push_error("WaterSpawner: WaterCleanup not found.")
		set_process(false)
		return

	if spawn_area_size.x <= 0.0:
		push_error("WaterSpawner: Spawn area width must be positive.")
		set_process(false)
		return

	if min_drops_per_wave > max_drops_per_wave:
		push_error("WaterSpawner: Invalid drop count.")
		set_process(false)
		return

	if min_wave_interval > max_wave_interval:
		push_error("WaterSpawner: Invalid wave interval.")
		set_process(false)
		return

	# إعداد WaterCleanup تلقائياً
	cleanup_area.collision_layer = 0
	cleanup_area.set_collision_layer_value(2, true)

	cleanup_area.collision_mask = 0
	cleanup_area.monitoring = false
	cleanup_area.monitorable = true

	# إنشاء Timer برمجياً
	wave_timer = Timer.new()
	wave_timer.one_shot = true

	add_child(wave_timer)

	wave_timer.timeout.connect(_on_wave_timer_timeout)

	# أول موجة
	_spawn_wave()

	_schedule_next_wave()

	print("WaterSpawner initialized successfully!")


# ==================================================
# 9. SCHEDULE WAVE
# ==================================================

func _schedule_next_wave() -> void:

	if stopped:
		return

	wave_timer.wait_time = randf_range(
		min_wave_interval,
		max_wave_interval
	)

	wave_timer.start()


func _on_wave_timer_timeout() -> void:

	if stopped:
		return

	_spawn_wave()

	_schedule_next_wave()


# ==================================================
# 10. GENERATE POSITIONS
# ==================================================

func _generate_wave_positions(count: int) -> Array[Vector2]:

	var positions: Array[Vector2] = []

	var half_width := spawn_area_size.x / 2.0

	var half_height := spawn_area_size.y / 2.0

	# تقسيم عرض منطقة التوليد إلى خانات
	var cell_width := spawn_area_size.x / float(count)

	for i in range(count):

		# اختيار موقع داخل الخانة الحالية
		var ratio := (
			float(i) + randf_range(0.15, 0.85)
		) / float(count)

		var local_x := -half_width + ratio * spawn_area_size.x

		var local_y := randf_range(
			-half_height,
			half_height
		)

		var local_spawn_position := Vector2(
			local_x,
			local_y
		)

		# التحويل إلى إحداثيات العالم
		positions.append(
			to_global(local_spawn_position)
		)

	# تغيير ترتيب إنشاء القطرات
	positions.shuffle()

	return positions


# ==================================================
# 11. SPAWN WAVE
# ==================================================

func _spawn_wave() -> void:

	if stopped:
		return

	var active_count := get_tree().get_nodes_in_group(
		"water_drops"
	).size()

	var available_slots := max_active_drops - active_count

	if available_slots <= 0:
		return

	var count := randi_range(
		min_drops_per_wave,
		max_drops_per_wave
	)

	count = mini(count, available_slots)

	var positions := _generate_wave_positions(count)

	for spawn_position in positions:

		if stopped:
			return

		_spawn_drop(spawn_position)

	print("Rain wave spawned: ", count, " drops.")


# ==================================================
# 12. SPAWN SINGLE DROP
# ==================================================

func _spawn_drop(world_position: Vector2) -> void:

	var drop := WATER_DROP_SCENE.instantiate() as WaterDrop

	if drop == null:
		push_error("WaterSpawner: Cannot instantiate WaterDrop.")
		return

	# تمرير المراجع
	drop.player = player
	drop.cable_system = cable_system
	drop.cleanup_area = cleanup_area

	# إعداد الجاذبية
	drop.gravity_scale = randf_range(
		min_gravity_scale,
		max_gravity_scale
	)

	# سرعة ابتدائية للأسفل
	drop.linear_velocity = Vector2(
		0.0,
		randf_range(min_initial_speed, max_initial_speed)
	)

	# عمر القطرة
	drop.max_lifetime = drop_lifetime

	# ترتيب الرسم
	drop.z_index = water_z_index

	# إضافة القطرة إلى المرحلة
	get_tree().current_scene.add_child(drop)

	# تحديد مكانها بعد إضافتها
	drop.global_position = world_position


# ==================================================
# 13. STOP SPAWNING
# ==================================================

func stop_spawning() -> void:

	stopped = true

	if is_instance_valid(wave_timer):
		wave_timer.stop()
