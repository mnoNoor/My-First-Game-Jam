
extends RigidBody2D
class_name WaterDrop


# ==================================================
# REFERENCES
# ==================================================

@onready var player_detector: Area2D = $PlayerDetector

var player: CharacterBody2D = null
var cable_system: Node = null
var cleanup_area: Area2D = null


# ==================================================
# SETTINGS
# ==================================================

@export var max_lifetime: float = 10.0

var age: float = 0.0


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	add_to_group("water_drops")

	# إعداد الفيزياء
	lock_rotation = true

	linear_damp = 0.0
	angular_damp = 0.0

	can_sleep = false

	# تفعيل اكتشاف اصطدام الجدران
	contact_monitor = true
	max_contacts_reported = 4

	body_entered.connect(_on_solid_collision)

	# الطبقة الثانية للقطرة
	collision_layer = 0
	set_collision_layer_value(2, true)

	# اكتشاف الأجسام الصلبة في الطبقة الأولى
	collision_mask = 0
	set_collision_mask_value(1, true)

	# تجاهل الاصطدام الفيزيائي باللاعب
	# مع استمرار اكتشافه عن طريق PlayerDetector
	if is_instance_valid(player):
		add_collision_exception_with(player)

	# إعداد منطقة الاستشعار
	player_detector.collision_layer = 0
	player_detector.collision_mask = 0

	# اللاعب والجدران في Layer 1
	player_detector.set_collision_mask_value(1, true)

	# WaterCleanup في Layer 2
	player_detector.set_collision_mask_value(2, true)

	player_detector.monitoring = true
	player_detector.monitorable = false

	player_detector.body_entered.connect(
		_on_player_detected
	)

	player_detector.area_entered.connect(
		_on_cleanup_detected
	)

	print("Water drop created!")


# ==================================================
# LIFETIME
# ==================================================

func _process(delta: float) -> void:

	age += delta

	if age >= max_lifetime:
		queue_free()


# ==================================================
# SOLID COLLISION
# ==================================================

func _on_solid_collision(body: Node) -> void:

	if is_queued_for_deletion():
		return

	# اللاعب مستثنى من التصادم الفيزيائي
	if body == player:
		return

	# الجدار أو أي جسم صلب آخر
	queue_free()


# ==================================================
# PLAYER DETECTION
# ==================================================

func _on_player_detected(body: Node2D) -> void:

	if is_queued_for_deletion():
		return

	if body != player:
		return

	if not is_instance_valid(cable_system):
		return

	# الموت فقط عند حمل السلك
	var carrying := bool(
		cable_system.get("is_carrying")
	)

	if carrying:

		cable_system.call(
			"on_water_touched",
			player
		)

		queue_free()


# ==================================================
# CLEANUP DETECTION
# ==================================================

func _on_cleanup_detected(area: Area2D) -> void:

	if is_queued_for_deletion():
		return

	if area == cleanup_area:
		queue_free()
