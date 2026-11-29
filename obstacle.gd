extends Area2D

# One obstacle. It is either anchored to the floor (Y = 1280) and grows
# upward, or anchored to the ceiling (Y = 0) and grows downward.
# main.gd decides where it goes, what type it is and how tall it is.
#
# Types:
#   - rectangle (normal)
#   - triangle (ground spike)
#   - "animated" rectangle: a faint outline shows where it will end up, then it
#     drops from the ceiling (falling) or shoots up from the floor (rising)
#     when it gets close to the player.

const Art := preload("res://art.gd")

const FLOOR_Y := 1280.0
const CEILING_Y := 0.0
const TRIGGER_X := 520.0        # animated obstacles spring up when they reach this X
const GROW_TIME := 0.3          # seconds for a falling / rising obstacle to extend
const TRIANGLE_WIDTH := 140.0

@export var obstacle_width: float = 90.0

var active := false
var is_triangle := false
var from_ceiling := false
var animated := false
var triggered := true
var full_height := 400.0
var grow := 1.0

# Used by main.gd to spot close calls.
var min_clear := INF
var was_overlapping := false
var close_checked := false

var ghost: Polygon2D

# Optional artwork (art/obstacle_ground.png, obstacle_ceiling.png, obstacle_triangle.png)
var art_rect: TextureRect
var ground_tex: Texture2D
var ceiling_tex: Texture2D
var triangle_tex: Texture2D

@onready var polygon: Polygon2D = $Polygon2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	# Faint outline used to warn the player about falling / rising obstacles.
	ghost = Polygon2D.new()
	ghost.color = Color(polygon.color.r, polygon.color.g, polygon.color.b, 0.28)
	add_child(ghost)
	ghost.hide()

	# Artwork is optional. It is a child of the shape, so it shows and hides with it.
	ground_tex = Art.load_texture("obstacle_ground")
	ceiling_tex = Art.load_texture("obstacle_ceiling")
	triangle_tex = Art.load_texture("obstacle_triangle")
	art_rect = TextureRect.new()
	art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	polygon.add_child(art_rect)
	art_rect.hide()


func configure(triangle: bool, overhead: bool, height: float, animate: bool) -> void:
	is_triangle = triangle
	from_ceiling = overhead
	animated = animate
	full_height = height
	min_clear = INF
	was_overlapping = false
	close_checked = false
	position.y = CEILING_Y if overhead else FLOOR_Y

	# Every obstacle gets its own fresh shape, so resizing one never changes another.
	if triangle:
		collision_shape.shape = ConvexPolygonShape2D.new()
	else:
		collision_shape.shape = RectangleShape2D.new()

	if animate:
		triggered = false
		grow = 0.0
		ghost.polygon = _outline(height)
		ghost.show()
		polygon.hide()
		collision_shape.set_deferred("disabled", true)
		_apply(1.0)
	else:
		triggered = true
		grow = 1.0
		ghost.hide()
		polygon.show()
		collision_shape.set_deferred("disabled", false)
		_apply(height)


func _outline(h: float) -> PackedVector2Array:
	if is_triangle:
		var tw := TRIANGLE_WIDTH / 2.0
		return PackedVector2Array([
			Vector2(-tw, 0.0),
			Vector2(tw, 0.0),
			Vector2(0.0, -h)
		])
	var half := obstacle_width / 2.0
	if from_ceiling:
		return PackedVector2Array([
			Vector2(-half, 0.0),
			Vector2(half, 0.0),
			Vector2(half, h),
			Vector2(-half, h)
		])
	return PackedVector2Array([
		Vector2(-half, -h),
		Vector2(half, -h),
		Vector2(half, 0.0),
		Vector2(-half, 0.0)
	])


# Which picture (if any) fits this obstacle.
func _pick_art() -> Texture2D:
	if is_triangle:
		return triangle_tex
	if from_ceiling:
		return ceiling_tex if ceiling_tex != null else ground_tex
	return ground_tex


# Shows the artwork stretched (or tiled) over the obstacle, or falls back to the plain shape.
func _update_art(h: float) -> void:
	var tex := _pick_art()
	if tex == null:
		polygon.self_modulate = Color.WHITE
		art_rect.hide()
		return
	polygon.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	art_rect.texture = tex
	# With no separate ceiling picture, the ground picture is flipped upside down.
	art_rect.flip_v = from_ceiling and ceiling_tex == null
	if Art.OBSTACLE_TILE:
		art_rect.stretch_mode = TextureRect.STRETCH_TILE
	else:
		art_rect.stretch_mode = TextureRect.STRETCH_SCALE
	var w := TRIANGLE_WIDTH if is_triangle else obstacle_width
	art_rect.size = Vector2(w, h)
	if from_ceiling:
		art_rect.position = Vector2(-w / 2.0, 0.0)
	else:
		art_rect.position = Vector2(-w / 2.0, -h)
	art_rect.show()


func _apply(h: float) -> void:
	polygon.polygon = _outline(h)
	_update_art(h)
	if is_triangle:
		var tri := collision_shape.shape as ConvexPolygonShape2D
		tri.points = _outline(h)
		collision_shape.position = Vector2.ZERO
	else:
		var rect := collision_shape.shape as RectangleShape2D
		rect.size = Vector2(obstacle_width, h)
		if from_ceiling:
			collision_shape.position = Vector2(0.0, h / 2.0)
		else:
			collision_shape.position = Vector2(0.0, -h / 2.0)


# Vertical gap between the player's circle and this obstacle while the two
# overlap sideways. Returns INF when they do not overlap sideways (or when
# the obstacle has not dropped / risen yet).
func clearance_to(player_pos: Vector2, radius: float) -> float:
	if not triggered:
		return INF
	var half_w := (TRIANGLE_WIDTH if is_triangle else obstacle_width) / 2.0
	var dx := absf(position.x - player_pos.x)
	if dx > half_w + radius:
		return INF
	var h := full_height * grow
	if is_triangle:
		var surface := h * clampf(1.0 - dx / half_w, 0.0, 1.0)
		return (FLOOR_Y - surface) - (player_pos.y + radius)
	if from_ceiling:
		return (player_pos.y - radius) - (CEILING_Y + h)
	return (FLOOR_Y - h) - (player_pos.y + radius)


func _process(delta: float) -> void:
	if not active or not animated:
		return
	if not get_parent().running:
		return
	if not triggered:
		if position.x <= TRIGGER_X:
			triggered = true
			ghost.hide()
			polygon.show()
			collision_shape.set_deferred("disabled", false)
	elif grow < 1.0:
		grow = minf(grow + delta / GROW_TIME, 1.0)
		_apply(maxf(full_height * grow, 1.0))


func activate() -> void:
	active = true
	show()
	set_deferred("monitoring", true)


func deactivate() -> void:
	active = false
	hide()
	set_deferred("monitoring", false)
