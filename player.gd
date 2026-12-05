extends CharacterBody2D

const Art := preload("res://art.gd")

@export var vertical_speed: float = 500.0   # keyboard speed (PC testing)
@export var follow_speed: float = 25.0      # how tightly the player follows a finger
@export var min_y: float = 40.0             # top limit
@export var max_y: float = 1240.0           # bottom limit

const START_POSITION := Vector2(150.0, 640.0)

var game_over = false
var enabled = false      # main.gd turns this on while a run is in progress
var touching = false
var target_y = 640.0
var shield_on := false
var magnet_on := false
var blink_time := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: CollisionShape2D = $CollisionShape2D
@onready var placeholder: Polygon2D = $Polygon2D


func _ready() -> void:
	# Hitbox size comes from art.gd so it can be tuned in one place.
	var circle := CircleShape2D.new()
	circle.radius = Art.PLAYER_HITBOX_RADIUS
	hitbox.shape = circle

	# Use the artwork if art/player.png exists, otherwise keep the diamond.
	var tex := Art.load_texture("player")
	if tex != null:
		placeholder.hide()
		sprite.texture = tex
		var biggest := maxf(float(tex.get_width()), float(tex.get_height()))
		sprite.scale = Vector2.ONE * (Art.PLAYER_ART_SIZE / biggest)


func reset() -> void:
	game_over = false
	enabled = false
	touching = false
	position = START_POSITION
	target_y = START_POSITION.y
	velocity = Vector2.ZERO
	shield_on = false
	magnet_on = false
	blink_time = 0.0
	modulate.a = 1.0
	queue_redraw()


func set_shield(on: bool) -> void:
	shield_on = on
	queue_redraw()


func set_magnet(on: bool) -> void:
	magnet_on = on
	queue_redraw()


# Flickers for a moment (used after the shield absorbs a hit).
func blink(duration: float) -> void:
	blink_time = duration


func _process(delta: float) -> void:
	if blink_time > 0.0:
		blink_time -= delta
		if blink_time <= 0.0:
			modulate.a = 1.0
		else:
			modulate.a = 0.35 if int(blink_time * 12.0) % 2 == 0 else 1.0


func _draw() -> void:
	if shield_on:
		draw_circle(Vector2.ZERO, 70.0, Color(0.45, 0.75, 1.0, 0.14))
		draw_arc(Vector2.ZERO, 70.0, 0.0, TAU, 48, Color(0.55, 0.8, 1.0, 0.95), 5.0)
	if magnet_on:
		draw_arc(Vector2.ZERO, 86.0, 0.0, TAU, 48, Color(1.0, 0.55, 0.4, 0.6), 3.0)


# Touches on the pause button (top right) must not move the player.
func _in_pause_zone(pos: Vector2) -> bool:
	return pos.x >= 580.0 and pos.y <= 120.0


func _input(event: InputEvent) -> void:
	if game_over or not enabled:
		return
	if event is InputEventScreenTouch:
		if _in_pause_zone(event.position):
			return
		touching = event.pressed
		if event.pressed:
			target_y = event.position.y
	elif event is InputEventScreenDrag:
		if _in_pause_zone(event.position):
			return
		touching = true
		target_y = event.position.y


func _physics_process(delta):
	if game_over or not enabled:
		return
	velocity.x = 0
	var vertical_input = Input.get_axis("ui_up", "ui_down")

	if vertical_input != 0.0:
		# Keyboard arrows
		velocity.y = vertical_input * vertical_speed
	elif touching:
		# Touch and drag: follow the finger
		velocity.y = 0
		position.y = lerpf(position.y, target_y, 1.0 - exp(-follow_speed * delta))
	else:
		# Finger lifted: stay where we are
		velocity.y = 0

	move_and_slide()
	position.y = clampf(position.y, min_y, max_y)


func _on_obstacle_body_entered(body: Node2D) -> void:
	if game_over:
		return
	# A shield (or the short grace time after one) soaks up the hit.
	if get_parent().absorb_hit():
		return
	game_over = true
	get_parent().on_player_hit()
