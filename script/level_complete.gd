
extends CanvasLayer


# ==================================================
# 1. SETTINGS
# ==================================================

@export_group("Scene Paths")

# مسار القائمة الرئيسية فقط
@export_file("*.tscn")
var main_menu_path: String = ""


# ==================================================
# 2. REFERENCES
# ==================================================

@onready var overlay: Control = (
	find_child("Overlay", true, false) as Control
)

@onready var background: ColorRect = (
	find_child("Background", true, false) as ColorRect
)

@onready var center_container: CenterContainer = (
	find_child("CenterContainer", true, false) as CenterContainer
)

@onready var panel_container: PanelContainer = (
	find_child("PanelContainer", true, false) as PanelContainer
)

@onready var margin_container: MarginContainer = (
	find_child("MarginContainer", true, false) as MarginContainer
)

@onready var vbox: VBoxContainer = (
	find_child("VBoxContainer", true, false) as VBoxContainer
)

@onready var title_label: Label = (
	find_child("Title", true, false) as Label
)

@onready var message_label: Label = (
	find_child("Message", true, false) as Label
)

@onready var next_button: Button = (
	find_child("NextButton", true, false) as Button
)

@onready var restart_button: Button = (
	find_child("RestartButton", true, false) as Button
)

@onready var menu_button: Button = (
	find_child("MenuButton", true, false) as Button
)


# ==================================================
# 3. STATE
# ==================================================

var next_level_path: String = ""

var is_showing: bool = false


# ==================================================
# 4. READY
# ==================================================

func _ready() -> void:

	# السماح بالعمل أثناء توقف اللعبة
	process_mode = Node.PROCESS_MODE_ALWAYS

	# عرض الشاشة فوق بقية عناصر الواجهة
	layer = 10

	# التسجيل في المجموعة
	add_to_group("level_complete")

	# التحقق من وجود جميع العناصر
	if not _validate_references():
		return

	# اكتشاف المرحلة التالية تلقائياً
	next_level_path = _get_next_level_path()

	# ضبط الواجهة
	_setup_layout()

	# إعداد النصوص
	_setup_texts()

	# إعداد الأزرار
	_setup_buttons()

	# إخفاء الشاشة عند بداية المرحلة
	overlay.hide()

	print("LevelComplete initialized successfully!")


# ==================================================
# 5. VALIDATE REFERENCES
# ==================================================

func _validate_references() -> bool:

	var references := {
		"Overlay": overlay,
		"Background": background,
		"CenterContainer": center_container,
		"PanelContainer": panel_container,
		"MarginContainer": margin_container,
		"VBoxContainer": vbox,
		"Title": title_label,
		"Message": message_label,
		"NextButton": next_button,
		"RestartButton": restart_button,
		"MenuButton": menu_button
	}

	for node_name in references:

		if references[node_name] == null:

			push_error(
				"LevelComplete: Missing node: " + node_name
			)

			return false

	return true


# ==================================================
# 6. AUTOMATIC NEXT LEVEL
# ==================================================

func _get_next_level_path() -> String:

	# الحصول على المرحلة الحالية
	var current_scene := get_tree().current_scene

	if current_scene == null:

		push_error("Cannot identify current scene.")

		return ""

	# مسار ملف المرحلة الحالية
	var current_path := current_scene.scene_file_path

	if current_path.is_empty():

		push_error("Current scene path is empty.")

		return ""

	# اسم المرحلة دون الامتداد
	var scene_name := (
		current_path.get_file()
		.get_basename()
		.to_lower()
	)

	# يجب أن يبدأ الاسم بكلمة level
	if not scene_name.begins_with("level"):

		push_error(
			"Invalid level name: " + scene_name
		)

		return ""

	# استخراج رقم المرحلة
	var number_text := scene_name.trim_prefix("level")

	if not number_text.is_valid_int():

		push_error(
			"Invalid level number: " + scene_name
		)

		return ""

	var current_number := number_text.to_int()

	# حساب رقم المرحلة التالية
	var next_number := current_number + 1

	# إنشاء المسار التالي داخل المجلد نفسه
	var next_filename := (
		"level" + str(next_number) + ".tscn"
	)

	var next_path := (
		current_path.get_base_dir()
		+ "/"
		+ next_filename
	)

	# التأكد من وجود الملف
	if ResourceLoader.exists(next_path):

		print("Next level detected: ", next_path)

		return next_path

	# لا توجد مرحلة تالية
	print("Final level detected: ", scene_name)

	return ""


# ==================================================
# 7. FULL RECT HELPER
# ==================================================

func _make_full_rect(control: Control) -> void:

	control.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


# ==================================================
# 8. SETUP LAYOUT
# ==================================================

func _setup_layout() -> void:

	# جعل الواجهة الرئيسية تغطي الشاشة
	_make_full_rect(overlay)

	# جعل الخلفية تغطي الشاشة
	_make_full_rect(background)

	# جعل الحاوية المركزية تغطي الشاشة
	_make_full_rect(center_container)

	# ترتيب الطبقات
	background.z_index = 0
	center_container.z_index = 1

	# الخلفية السوداء الشفافة
	background.color = Color(
		0.0,
		0.0,
		0.0,
		0.70
	)

	# الخلفية لا تعترض ضغطات الأزرار
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# حجم اللوحة
	panel_container.custom_minimum_size = Vector2(460, 360)

	# الهوامش الداخلية
	margin_container.add_theme_constant_override(
		"margin_left", 30
	)

	margin_container.add_theme_constant_override(
		"margin_right", 30
	)

	margin_container.add_theme_constant_override(
		"margin_top", 25
	)

	margin_container.add_theme_constant_override(
		"margin_bottom", 25
	)

	# المسافة بين العناصر
	vbox.add_theme_constant_override(
		"separation", 16
	)

	# إعداد النصوص
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	title_label.add_theme_font_size_override(
		"font_size", 34
	)

	message_label.add_theme_font_size_override(
		"font_size", 19
	)

	# ضبط الأزرار
	_setup_button_size(next_button)

	_setup_button_size(restart_button)

	_setup_button_size(menu_button)


# ==================================================
# 9. BUTTON SIZE
# ==================================================

func _setup_button_size(button: Button) -> void:

	button.custom_minimum_size = Vector2(340, 50)

	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	button.focus_mode = Control.FOCUS_ALL


# ==================================================
# 10. SETUP TEXTS
# ==================================================

func _setup_texts() -> void:

	title_label.text = "أحسنت!"

	if next_level_path.is_empty():
		message_label.text = "لقد أكملت جميع المراحل!"
	else:
		message_label.text = "لقد أكملت المرحلة بنجاح!"

	# نصوص الأزرار
	next_button.text = "المرحلة التالية"

	restart_button.text = "إعادة المرحلة"

	menu_button.text = "القائمة الرئيسية"


# ==================================================
# 11. SETUP BUTTONS
# ==================================================

func _setup_buttons() -> void:

	# ربط الأزرار
	if not next_button.pressed.is_connected(_on_next_pressed):

		next_button.pressed.connect(_on_next_pressed)

	if not restart_button.pressed.is_connected(_on_restart_pressed):

		restart_button.pressed.connect(_on_restart_pressed)

	if not menu_button.pressed.is_connected(_on_menu_pressed):

		menu_button.pressed.connect(_on_menu_pressed)

	# إظهار زر المرحلة التالية عند وجودها فقط
	next_button.visible = not next_level_path.is_empty()

	# إعادة المرحلة متاحة دائماً
	restart_button.visible = true

	# القائمة الرئيسية متاحة عند تحديد مسارها
	menu_button.visible = not main_menu_path.is_empty()


# ==================================================
# 12. SHOW SCREEN
# ==================================================

func show_screen() -> void:

	if is_showing:
		return

	if not _validate_references():
		return

	is_showing = true

	# إعادة ضبط Full Rect
	_setup_layout()

	# إظهار الشاشة
	overlay.show()

	# إيقاف اللعبة
	get_tree().paused = true

	# تحديد أول زر
	if next_button.visible:

		next_button.grab_focus()

	elif restart_button.visible:

		restart_button.grab_focus()

	elif menu_button.visible:

		menu_button.grab_focus()

	print("Level completed!")
	print("Level Complete UI displayed!")


# ==================================================
# 13. CHANGE SCENE
# ==================================================

func _change_scene(scene_path: String) -> void:

	if scene_path.is_empty():

		push_error("LevelComplete: Scene path is empty.")

		return

	if not ResourceLoader.exists(scene_path):

		push_error(
			"LevelComplete: Scene not found: " + scene_path
		)

		return

	# إلغاء إيقاف اللعبة
	get_tree().paused = false

	var error := get_tree().change_scene_to_file(
		scene_path
	)

	if error != OK:

		push_error(
			"LevelComplete: Failed to change scene. Error: "
			+ str(error)
		)


# ==================================================
# 14. NEXT LEVEL
# ==================================================

func _on_next_pressed() -> void:

	if next_level_path.is_empty():

		return

	print("Loading next level: ", next_level_path)

	_change_scene(next_level_path)


# ==================================================
# 15. RESTART
# ==================================================

func _on_restart_pressed() -> void:

	get_tree().paused = false

	get_tree().reload_current_scene()


# ==================================================
# 16. MAIN MENU
# ==================================================

func _on_menu_pressed() -> void:

	_change_scene(main_menu_path)
