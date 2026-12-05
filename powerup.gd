extends Area2D

# A power-up pickup: "shield", "magnet" or "slow". main.gd keeps one of these,
# places it in a gap now and then and scrolls it like an obstacle.
# Artwork (optional): art/powerup_shield.png, art/powerup_magnet.png,
# art/powerup_slow.png. Without them a simple drawn icon is used.

const Art := preload("res://art.gd")
const RADIUS := 36.0
const ART_SIZE := 76.0

var active := false
var kind := "shield"
var picture: Sprite2D = null


func _ready() -> void:
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var hitbox := CollisionShape2D.new()
	hitbox.shape = circle
	add_child(hitbox)

	# gentle pulse so it stands out from the gems
	var tween := create_tween().set_loops()
	tween.tween_property(self, "scale", Vector2(1.12, 1.12), 0.5)
	tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.5)

	deactivate()


func place(new_kind: String, x: float, y: float) -> void:
	kind = new_kind
	position = Vector2(x, y)
	var tex := Art.load_texture("powerup_" + kind)
	if tex != null:
		if picture == null:
			picture = Sprite2D.new()
			add_child(picture)
		picture.texture = tex
		var biggest := maxf(float(tex.get_width()), float(tex.get_height()))
		picture.scale = Vector2.ONE * (ART_SIZE / biggest)
		picture.show()
	elif picture != null:
		picture.hide()
	queue_redraw()
	active = true
	show()
	set_deferred("monitoring", true)


func deactivate() -> void:
	active = false
	hide()
	set_deferred("monitoring", false)


func _color() -> Color:
	match kind:
		"magnet":
			return Color(1.0, 0.50, 0.38)
		"slow":
			return Color(0.74, 0.55, 1.0)
	return Color(0.40, 0.68, 1.0)   # shield


func _draw() -> void:
	if picture != null and picture.visible:
		return
	var c := _color()
	draw_circle(Vector2.ZERO, RADIUS, Color(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.9))
	draw_arc(Vector2.ZERO, RADIUS - 2.0, 0.0, TAU, 40, c, 4.0)
	match kind:
		"shield":
			var pts := PackedVector2Array([
				Vector2(-15.0, -15.0), Vector2(15.0, -15.0), Vector2(15.0, 3.0),
				Vector2(0.0, 20.0), Vector2(-15.0, 3.0)
			])
			draw_colored_polygon(pts, c)
		"magnet":
			draw_arc(Vector2(0.0, -2.0), 13.0, 0.0, PI, 20, c, 8.0)
			draw_line(Vector2(-13.0, -2.0), Vector2(-13.0, -15.0), c, 8.0)
			draw_line(Vector2(13.0, -2.0), Vector2(13.0, -15.0), c, 8.0)
			draw_rect(Rect2(-17.0, -19.0, 8.0, 7.0), Color.WHITE)
			draw_rect(Rect2(9.0, -19.0, 8.0, 7.0), Color.WHITE)
		"slow":
			draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 30, c, 4.0)
			draw_line(Vector2.ZERO, Vector2(0.0, -11.0), c, 4.0)
			draw_line(Vector2.ZERO, Vector2(9.0, 5.0), c, 4.0)
