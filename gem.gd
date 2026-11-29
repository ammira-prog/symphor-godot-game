extends Area2D

# A collectible gem. main.gd keeps a pool of these, places them in trails
# between obstacles and scrolls them. Placeholder art: swap the two
# Polygon2D shapes below for an image later.

const RADIUS := 24.0

var active := false


func _ready() -> void:
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var hitbox := CollisionShape2D.new()
	hitbox.shape = circle
	add_child(hitbox)

	var left := Polygon2D.new()
	left.color = Color(0.30, 0.85, 1.0)
	left.polygon = PackedVector2Array([
		Vector2(0.0, -24.0), Vector2(0.0, 24.0), Vector2(-16.0, 0.0)
	])
	add_child(left)

	var right := Polygon2D.new()
	right.color = Color(0.75, 0.97, 1.0)
	right.polygon = PackedVector2Array([
		Vector2(0.0, -24.0), Vector2(16.0, 0.0), Vector2(0.0, 24.0)
	])
	add_child(right)

	deactivate()


func place(x: float, y: float) -> void:
	position = Vector2(x, y)
	active = true
	show()
	set_deferred("monitoring", true)


func deactivate() -> void:
	active = false
	hide()
	set_deferred("monitoring", false)
