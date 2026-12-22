extends Area2D

# اختياري: تشغيل أنيميشن موت أو صوت
@export var death_sound: AudioStream = null


func _ready() -> void:
	# تأكد من أن المنطقة تراقب الأجسام
	monitoring = true

	# ربط الإشارة
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:

	# هل هذا هو اللاعب؟
	if not body.is_in_group("player"):
		return

	# هل يملك دالة موت؟
	if not body.has_method("die"):
		push_warning("Spikes: body has no die() method.")
		return

	# تشغيل صوت إن وُجد
	if death_sound != null:
		var audio := AudioStreamPlayer.new()
		audio.stream = death_sound
		audio.finished.connect(audio.queue_free)
		add_child(audio)
		audio.play()

	# قتله
	body.die()
