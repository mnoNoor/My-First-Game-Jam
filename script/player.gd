
extends CharacterBody2D


# ==================================================
# REFERENCES
# ==================================================

@onready var visual: Node2D = $Visual

@onready var anim: AnimatedSprite2D = $Visual/AnimatedSprite2D


# ==================================================
# SETTINGS
# ==================================================

const SPEED := 1000.0

@export var death_reload_delay: float = 1.2


# ==================================================
# STATES
# ==================================================

enum State {
	IDLE,
	GO,
	ROLL,
	STOP
}

var state := State.IDLE

var is_dead: bool = false


# ==================================================
# READY
# ==================================================

func _ready() -> void:

	anim.animation_finished.connect(_on_animation_finished)

	anim.play("idle")


# ==================================================
# PHYSICS
# ==================================================

func _physics_process(delta: float) -> void:

	if is_dead:
		return

	match state:

		# ------------------------------------------
		# IDLE
		# ------------------------------------------

		State.IDLE:

			var dir := _get_input_dir()

			if dir != Vector2.ZERO:
				_start_slide(dir)


		# ------------------------------------------
		# GO / ROLL
		# ------------------------------------------

		State.GO, State.ROLL:

			var collision := move_and_collide(
				velocity * delta
			)

			if collision != null:
				_stop_slide()


		# ------------------------------------------
		# STOP
		# ------------------------------------------

		State.STOP:

			velocity = Vector2.ZERO


# ==================================================
# INPUT
# ==================================================

func _get_input_dir() -> Vector2:

	if Input.is_action_just_pressed("ui_right"):
		return Vector2.RIGHT

	if Input.is_action_just_pressed("ui_left"):
		return Vector2.LEFT

	if Input.is_action_just_pressed("ui_up"):
		return Vector2.UP

	if Input.is_action_just_pressed("ui_down"):
		return Vector2.DOWN

	return Vector2.ZERO


# ==================================================
# START MOVEMENT
# ==================================================

func _start_slide(dir: Vector2) -> void:

	state = State.GO

	velocity = dir * SPEED

	# إعادة اتجاه الرسومات
	visual.rotation = 0.0

	anim.flip_h = false

	# توجيه الكرة
	if dir == Vector2.LEFT:

		anim.flip_h = true

	elif dir == Vector2.UP:

		visual.rotation = deg_to_rad(-90)

	elif dir == Vector2.DOWN:

		visual.rotation = deg_to_rad(90)

	# أنيميشن الانطلاق
	anim.play("go")


# ==================================================
# STOP MOVEMENT
# ==================================================

func _stop_slide() -> void:

	state = State.STOP

	velocity = Vector2.ZERO

	anim.play("stop")


# ==================================================
# ANIMATION FINISHED
# ==================================================

func _on_animation_finished() -> void:

	match state:

		State.GO:

			if anim.animation == &"go":

				state = State.ROLL

				anim.play("roll")


		State.STOP:

			if anim.animation == &"stop":

				state = State.IDLE

				visual.rotation = 0.0

				anim.flip_h = false

				anim.play("idle")


# ==================================================
# DEATH
# ==================================================

func die() -> void:

	if is_dead:
		return

	is_dead = true

	print("Player died!")

	state = State.IDLE

	velocity = Vector2.ZERO

	visual.rotation = 0.0

	anim.flip_h = false

	anim.stop()

	# إيقاف المعالجة
	set_physics_process(false)

	set_process(false)

	# تعطيل التصادم
	collision_layer = 0

	collision_mask = 0

	var shape := get_node_or_null(
		"CollisionShape2D"
	) as CollisionShape2D

	if shape != null:
		shape.set_deferred("disabled", true)

	# إخفاء اللاعب
	visible = false

	# إعادة المرحلة
	await get_tree().create_timer(
		death_reload_delay
	).timeout

	if is_inside_tree():
		get_tree().reload_current_scene()
