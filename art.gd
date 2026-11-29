extends RefCounted

# Settings for the drop-in artwork. See HANDOVER.md and art/README.md.
#
# Put images in the art/ folder with the file names below and the game uses
# them automatically. A missing file simply keeps the placeholder shape.

const FOLDER := "res://art/"

# How big the pictures are drawn on screen (the game screen is 720 x 1280).
const PLAYER_ART_SIZE := 130.0      # longest side of the player picture, in pixels
const GEM_ART_SIZE := 56.0          # longest side of the gem picture, in pixels

# Hitboxes are separate from the pictures, so the art can be a bit bigger
# than the part that actually collides (more forgiving for the player).
const PLAYER_HITBOX_RADIUS := 26.0

# Obstacle pictures are stretched to fit each obstacle (heights change).
# Set to true to repeat (tile) the picture instead of stretching it.
const OBSTACLE_TILE := false


# Looks for art/<name>.png (or .webp / .jpg) and returns it, or null if there is none.
static func load_texture(base_name: String) -> Texture2D:
	for ext in ["png", "webp", "jpg"]:
		var path: String = FOLDER + base_name + "." + ext
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null
