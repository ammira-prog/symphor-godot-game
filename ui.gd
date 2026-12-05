extends CanvasLayer

# All the screens (start, pause, game over) and the pause button.
# Built in code so the scene file stays simple. main.gd tells this script
# which screen to show and listens for the button signals below.

signal start_pressed
signal restart_pressed
signal daily_pressed
signal menu_pressed
signal pause_pressed
signal resume_pressed
signal sound_pressed
signal escape_pressed
signal splash_started
signal splash_finished

# Logo splash screen: layout and timing (seconds)
const LOGO_SIZE := 652.0
const LOGO_POS := Vector2(34.0, 274.0)
const T_LETTERS := 0.3     # "SG" pops in
const T_NAME := 1.1        # "Symphor Games" slides up
const T_GEM := 2.0         # the crystal appears behind the letters
const T_FADE := 3.9        # everything fades out
const T_END := 4.4

const TITLE_COLOR := Color(0.99, 0.90, 0.54)
const TEXT_COLOR := Color(1.0, 1.0, 1.0)
const DIM_COLOR := Color(0.05, 0.07, 0.13, 0.78)

var menu_panel: Control
var pause_panel: Control
var over_panel: Control
var pause_button: Button

var menu_best_label: Label
var menu_sound_button: Button
var pause_sound_button: Button
var over_score_label: Label
var over_distance_label: Label
var over_best_label: Label
var over_gems_label: Label
var over_close_label: Label
var over_title_label: Label
var gem_label: Label
var powerup_label: Label

var splash_root: Control
var splash_tween: Tween
var splash_active := false
var splash_skipping := false

@onready var score_label: Label = $ScoreLabel
@onready var distance_label: Label = $DistanceLabel


func _ready() -> void:
	# Keep working while the game is paused so the buttons still respond.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()
	_build_menu()
	_build_pause()
	_build_game_over()
	_hide_screens()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		escape_pressed.emit()


# ---------------------------------------------------------------------------
# Logo splash screen: SG letters, then the name, then the crystal.
# Tap anywhere to skip. If the logo files are missing it is simply skipped.
# ---------------------------------------------------------------------------
func show_splash() -> void:
	var gem_tex := _load_texture("res://logo/logo_gem.png")
	var name_tex := _load_texture("res://logo/logo_name.png")
	var letters_tex := _load_texture("res://logo/logo_letters.png")
	if gem_tex == null or name_tex == null or letters_tex == null:
		splash_finished.emit()
		return

	splash_active = true
	splash_skipping = false

	splash_root = Control.new()
	add_child(splash_root)
	splash_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var black := ColorRect.new()
	black.color = Color.BLACK
	splash_root.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.gui_input.connect(_on_splash_input)

	# Drawing order: crystal at the back, then the name, then the letters on top.
	var gem := _make_logo_layer(gem_tex, Vector2(0.5, 0.45))
	var name_rect := _make_logo_layer(name_tex, Vector2(0.5, 0.82))
	var letters := _make_logo_layer(letters_tex, Vector2(0.5, 0.47))
	splash_root.add_child(gem)
	splash_root.add_child(name_rect)
	splash_root.add_child(letters)

	var flash := ColorRect.new()
	flash.color = Color(0.45, 0.6, 1.0, 1.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate = Color(1, 1, 1, 0)
	splash_root.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var base_y := LOGO_POS.y
	letters.scale = Vector2(0.5, 0.5)
	name_rect.position.y = base_y + 40.0
	gem.scale = Vector2(0.8, 0.8)

	splash_tween = create_tween().set_parallel(true)
	# 1. SG letters pop in
	splash_tween.tween_property(letters, "modulate:a", 1.0, 0.45).set_delay(T_LETTERS)
	splash_tween.tween_property(letters, "scale", Vector2.ONE, 0.6).set_delay(T_LETTERS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 2. The name slides up and fades in
	splash_tween.tween_property(name_rect, "modulate:a", 1.0, 0.5).set_delay(T_NAME)
	splash_tween.tween_property(name_rect, "position:y", base_y, 0.6).set_delay(T_NAME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 3. The crystal appears behind the letters, with a soft flash
	splash_tween.tween_property(gem, "modulate:a", 1.0, 0.55).set_delay(T_GEM)
	splash_tween.tween_property(gem, "scale", Vector2.ONE, 0.8).set_delay(T_GEM) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	splash_tween.tween_property(flash, "modulate:a", 0.2, 0.12).set_delay(T_GEM)
	splash_tween.tween_property(flash, "modulate:a", 0.0, 0.45).set_delay(T_GEM + 0.12)
	# 4. Fade out and hand over to the start screen
	splash_tween.tween_property(splash_root, "modulate:a", 0.0, T_END - T_FADE).set_delay(T_FADE)
	splash_tween.tween_callback(_finish_splash).set_delay(T_END)

	splash_started.emit()


func _make_logo_layer(tex: Texture2D, pivot_fraction: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(LOGO_SIZE, LOGO_SIZE)
	rect.position = LOGO_POS
	rect.pivot_offset = rect.size * pivot_fraction
	rect.modulate = Color(1, 1, 1, 0)
	return rect


func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _on_splash_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_skip_splash()
	elif event is InputEventScreenTouch and event.pressed:
		_skip_splash()


func _skip_splash() -> void:
	if not splash_active or splash_skipping:
		return
	splash_skipping = true
	if splash_tween != null:
		splash_tween.kill()
	var fade := create_tween()
	fade.tween_property(splash_root, "modulate:a", 0.0, 0.25)
	fade.tween_callback(_finish_splash)


func _finish_splash() -> void:
	if not splash_active:
		return
	splash_active = false
	if splash_tween != null:
		splash_tween.kill()
	splash_root.queue_free()
	splash_finished.emit()


# ---------------------------------------------------------------------------
# Screens
# ---------------------------------------------------------------------------
func show_menu(best_score: int, best_distance: int, gems: int, sound_on: bool, daily_line: String) -> void:
	_hide_screens()
	menu_best_label.text = "Best score: %d\nBest distance: %dm\nGems: %d\n%s" % [best_score, best_distance, gems, daily_line]
	set_sound_text(sound_on)
	menu_panel.show()


func show_playing() -> void:
	_hide_screens()
	_set_hud_visible(true)
	pause_button.show()


func show_paused(sound_on: bool) -> void:
	_hide_screens()
	_set_hud_visible(true)
	set_sound_text(sound_on)
	pause_panel.show()


func show_game_over(score: int, distance_m: int, best_score: int, new_best: bool, gems: int, total_gems: int, close_calls: int, daily: bool) -> void:
	_hide_screens()
	_set_hud_visible(false)
	over_score_label.text = "Score: %d" % score
	over_distance_label.text = "Distance: %dm" % distance_m
	over_gems_label.text = "Gems: +%d   (total %d)" % [gems, total_gems]
	over_close_label.text = "Close calls: %d" % close_calls
	over_title_label.text = "DAILY\nCHALLENGE" if daily else "GAME OVER"
	if new_best:
		over_best_label.text = "NEW BEST!"
		over_best_label.add_theme_color_override("font_color", TITLE_COLOR)
	else:
		over_best_label.text = ("Today's best: %d" if daily else "Best: %d") % best_score
		over_best_label.add_theme_color_override("font_color", TEXT_COLOR)
	over_panel.show()


func set_sound_text(sound_on: bool) -> void:
	var text := "SOUND: ON" if sound_on else "SOUND: OFF"
	menu_sound_button.text = text
	pause_sound_button.text = text


func _hide_screens() -> void:
	menu_panel.hide()
	pause_panel.hide()
	over_panel.hide()
	pause_button.hide()
	_set_hud_visible(false)


func set_gems(count: int) -> void:
	gem_label.text = "Gems:" + str(count)


func set_powerups(text: String) -> void:
	if powerup_label.text != text:
		powerup_label.text = text


func _set_hud_visible(shown: bool) -> void:
	powerup_label.visible = shown
	score_label.visible = shown
	distance_label.visible = shown
	gem_label.visible = shown


# ---------------------------------------------------------------------------
# Building the interface
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	score_label.position = Vector2(24.0, 20.0)
	score_label.add_theme_font_size_override("font_size", 36)

	distance_label.position = Vector2(0.0, 20.0)
	distance_label.size = Vector2(720.0, 44.0)
	distance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	distance_label.add_theme_font_size_override("font_size", 36)

	gem_label = Label.new()
	gem_label.text = "Gems:0"
	gem_label.add_theme_font_size_override("font_size", 32)
	gem_label.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	add_child(gem_label)
	gem_label.position = Vector2(24.0, 66.0)

	powerup_label = Label.new()
	powerup_label.add_theme_font_size_override("font_size", 28)
	powerup_label.add_theme_color_override("font_color", Color(0.78, 0.7, 1.0))
	powerup_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.7))
	powerup_label.add_theme_constant_override("outline_size", 6)
	add_child(powerup_label)
	powerup_label.position = Vector2(24.0, 108.0)

	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.custom_minimum_size = Vector2(84.0, 84.0)
	_style_button(pause_button, 36)
	add_child(pause_button)
	pause_button.position = Vector2(720.0 - 84.0 - 20.0, 12.0)
	pause_button.size = Vector2(84.0, 84.0)
	pause_button.pressed.connect(func(): pause_pressed.emit())


func _build_menu() -> void:
	var parts := _make_overlay()
	menu_panel = parts[0]
	var box: VBoxContainer = parts[1]
	_add_label(box, "PROJECT\nSYMPHOR", 88, TITLE_COLOR)
	menu_best_label = _add_label(box, "", 32, TEXT_COLOR)
	_add_spacer(box, 30.0)
	_add_button(box, "PLAY", func(): start_pressed.emit())
	_add_button(box, "DAILY CHALLENGE", func(): daily_pressed.emit(), 34)
	menu_sound_button = _add_button(box, "SOUND: ON", func(): sound_pressed.emit(), 30)


func _build_pause() -> void:
	var parts := _make_overlay()
	pause_panel = parts[0]
	var box: VBoxContainer = parts[1]
	_add_label(box, "PAUSED", 88, TITLE_COLOR)
	_add_spacer(box, 30.0)
	_add_button(box, "RESUME", func(): resume_pressed.emit())
	pause_sound_button = _add_button(box, "SOUND: ON", func(): sound_pressed.emit(), 30)
	_add_button(box, "MENU", func(): menu_pressed.emit(), 30)


func _build_game_over() -> void:
	var parts := _make_overlay()
	over_panel = parts[0]
	var box: VBoxContainer = parts[1]
	over_title_label = _add_label(box, "GAME OVER", 88, TITLE_COLOR)
	over_score_label = _add_label(box, "", 44, TEXT_COLOR)
	over_distance_label = _add_label(box, "", 44, TEXT_COLOR)
	over_gems_label = _add_label(box, "", 36, Color(0.45, 0.92, 1.0))
	over_close_label = _add_label(box, "", 34, TEXT_COLOR)
	over_best_label = _add_label(box, "", 38, TEXT_COLOR)
	_add_spacer(box, 30.0)
	_add_button(box, "RESTART", func(): restart_pressed.emit())
	_add_button(box, "MENU", func(): menu_pressed.emit(), 30)


# A full-screen dark overlay with a centred column inside. Returns [overlay, column].
func _make_overlay() -> Array:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	center.add_child(box)
	return [root, box]


func _add_label(box: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	box.add_child(label)
	return label


func _add_spacer(box: Control, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	box.add_child(spacer)


func _add_button(box: Control, text: String, action: Callable, font_size: int = 40) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(380.0, 96.0)
	_style_button(button, font_size)
	button.pressed.connect(action)
	box.add_child(button)
	return button


func _style_button(button: Button, font_size: int) -> void:
	button.add_theme_stylebox_override("normal", _make_style(Color(0.8627, 0.3843, 0.4078)))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.9176, 0.5216, 0.5373)))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.7255, 0.2784, 0.3137)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", TEXT_COLOR)
	button.add_theme_color_override("font_pressed_color", TEXT_COLOR)
	button.add_theme_font_size_override("font_size", font_size)


func _make_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(16)
	style.set_content_margin_all(12.0)
	return style
