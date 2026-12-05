extends Node2D

enum State { MENU, PLAYING, PAUSED, GAME_OVER }

const GemScript := preload("res://gem.gd")
const PowerupScript := preload("res://powerup.gd")
const Art := preload("res://art.gd")

const SCREEN_W := 720.0
const SCREEN_H := 1280.0
const PLAYER_X := 150.0
const SAVE_PATH := "user://symphor_save.cfg"

# ---------------------------------------------------------------------------
# PROGRESSION (all distances are in metres)
# ---------------------------------------------------------------------------
# Each obstacle type is introduced once, at its milestone. After that the
# game picks randomly from everything unlocked so far.
const UNLOCK := {
	"overhead": 50.0,    # ceiling obstacles join the ground ones
	"fall": 350.0,       # drops from the ceiling
	"triangle": 400.0,   # ground spike
	"rise": 520.0,       # shoots up from the floor
}
const INTRO_ORDER := ["overhead", "fall", "triangle", "rise"]

const CYCLE_LENGTH := 550.0      # speed bonus + height shuffle reset every 550m
const RANDOM_START := 800.0      # bigger height variation from here...
const RANDOM_CYCLE := 2          # ...or in the third loop, whichever comes first

# ---------------------------------------------------------------------------
# VARIETY
# ---------------------------------------------------------------------------
const SWITCH_SIDE_CHANCE := 0.7     # usually the next obstacle is on the other side
const MAX_SAME_SIDE := 2            # never more than 2 in a row on the same side
const SPECIAL_CHANCE_START := 0.15  # chance of a falling / triangle / rising obstacle...
const SPECIAL_CHANCE_MAX := 0.45    # ...growing to this
const SPECIAL_RAMP_METRES := 1500.0
const GAP_JITTER_MIN := 0.9         # random stretch of the gap between obstacles
const GAP_JITTER_MAX := 1.25

# ---------------------------------------------------------------------------
# SPEED
# ---------------------------------------------------------------------------
const BASE_SPEED := 220.0          # obstacle speed at 0m, pixels per second
const SPEED_PER_METRE := 0.32      # about +8 px/s every 25m
const CYCLE_SPEED_BONUS := 30.0    # extra speed added at each 550m reset
const MAX_SPEED := 560.0
const GAP_TIME_START := 2.05       # seconds between obstacles at the start...
const GAP_TIME_END := 1.5          # ...shrinking to this by 800m
const GAP_TIME_END_DISTANCE := 800.0

# ---------------------------------------------------------------------------
# GEMS AND CLOSE CALLS
# ---------------------------------------------------------------------------
const GEM_POOL := 24
# Gems no longer always show the safe path. Each gap gets one pattern:
#   none    - no gems
#   safe    - a trail along the safe lane (the old behaviour)
#   decoy   - a trail leaning towards the obstacle's side: tempting, but risky
#   scatter - a wandering trail that has nothing to do with the obstacles
const GEM_PATTERN_WEIGHTS := {"none": 0.28, "safe": 0.20, "decoy": 0.22, "scatter": 0.30}
const GEM_COUNT_MIN := 3
const GEM_COUNT_MAX := 5
const CLOSE_CALL_PX := 30.0        # passing closer than this counts as a close call
const CLOSE_CALL_BONUS := 2        # bonus score

# ---------------------------------------------------------------------------
# RHYTHM: normal stretches, then a short STORM (tighter gaps, double close-call
# bonus) or a BREATHER (roomier gaps, always some gems)
# ---------------------------------------------------------------------------
const PHASE_START := 200.0         # rhythm begins at this distance (m)
const NORMAL_RUN := 7              # obstacles in a normal stretch
const SPECIAL_RUN := 5             # obstacles in a storm / breather
const STORM_GAP := 0.9             # gap multiplier
const BREATHER_GAP := 1.2
const COMBO_MAX := 5               # close-call combo caps at x5

# ---------------------------------------------------------------------------
# POWER-UPS
# ---------------------------------------------------------------------------
const POWERUP_MIN_DISTANCE := 120.0    # none before this distance (m)
const POWERUP_COOLDOWN_M := 150.0      # at least this far apart (m)
const POWERUP_CHANCE := 0.14           # chance per gap once the cooldown is over
const SLOW_UNLOCK := 300.0             # slow-mo only appears from here (m)
const MAGNET_TIME := 8.0               # seconds
const MAGNET_RADIUS := 320.0           # gems this close get pulled in
const MAGNET_PULL := 800.0             # pull speed, pixels per second
const SLOW_TIME := 5.0                 # seconds
const SLOW_FACTOR := 0.6               # obstacles move at 60% speed
const SHIELD_GRACE := 1.2              # seconds of safety after the shield breaks

var state: State = State.MENU
var running := false

var total_score: int = 0
var distance = 1.0
var distance_speed = 5.0
var obstacle_speed: float = BASE_SPEED

var cycle := 0
var introduced := {}
var last_was_overhead := false
var last_special := false
var same_side_run := 0

var ground_heights: Array[float] = [420.0, 560.0, 700.0, 480.0, 640.0]
var ceiling_heights: Array[float] = [440.0, 600.0, 720.0, 500.0, 660.0]
var ground_bag: Array[float] = []
var ceiling_bag: Array[float] = []

var rng := RandomNumberGenerator.new()
var daily_mode := false
var daily_date := ""
var daily_best := 0
var daily_best_date := ""

var obstacles: Array = []
var gems: Array = []
var powerup

var has_shield := false
var magnet_time := 0.0
var slow_time := 0.0
var speed_mult := 1.0
var invulnerable_time := 0.0
var last_powerup_eff := -1000.0

var gems_run := 0
var close_calls := 0
var close_streak := 0
var phase := "normal"
var phase_left := NORMAL_RUN
var gem_streak := 0
var last_gem_msec := -10000

var best_score := 0
var best_distance := 0
var total_gems := 0
var sound_on := true

var music_player: AudioStreamPlayer
var sfx_point: AudioStreamPlayer
var sfx_hit: AudioStreamPlayer
var sfx_click: AudioStreamPlayer
var sfx_logo: AudioStreamPlayer
var sfx_gem: AudioStreamPlayer
var sfx_close: AudioStreamPlayer
var sfx_power: AudioStreamPlayer
var sfx_shield: AudioStreamPlayer

@onready var ui = $CanvasLayer
@onready var player = $Player
@onready var distance_label = $CanvasLayer/DistanceLabel
@onready var score_label = $CanvasLayer/ScoreLabel


func _ready() -> void:
	randomize()
	rng.randomize()
	_add_background()
	obstacles = [$Obstacle, $Obstacle2, $OverheadObstacle]
	_make_gems()
	_make_powerup()
	_load_save()
	_setup_audio()

	ui.start_pressed.connect(_on_start_pressed)
	ui.restart_pressed.connect(_on_restart_pressed)
	ui.daily_pressed.connect(_on_daily_pressed)
	ui.menu_pressed.connect(_on_menu_pressed)
	ui.pause_pressed.connect(_on_pause_pressed)
	ui.resume_pressed.connect(_on_resume_pressed)
	ui.sound_pressed.connect(toggle_sound)
	ui.escape_pressed.connect(_on_escape)
	ui.splash_started.connect(_on_splash_started)
	ui.splash_finished.connect(_on_splash_finished)

	go_to_menu()
	ui.show_splash()   # logo animation first; the start screen waits underneath


func _notification(what: int) -> void:
	# Pause automatically if the app goes to the background or loses focus.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		pause_game()


func _process(delta: float) -> void:
	if not running:
		return

	_update_effects(delta)

	distance += distance_speed * delta
	distance_label.text = "Distance:" + str(int(distance)) + "m"

	obstacle_speed = minf(
		BASE_SPEED + distance * SPEED_PER_METRE + cycle * CYCLE_SPEED_BONUS,
		MAX_SPEED
	)

	if distance >= (cycle + 1) * CYCLE_LENGTH:
		_start_new_cycle()

	var move: float = obstacle_speed * speed_mult * delta

	for o in obstacles:
		if not o.active:
			continue
		o.position.x -= move
		_check_close_call(o)
		if o.position.x < -120.0:
			increase_score()
			_place_at_back(o)

	for g in gems:
		if g.active:
			g.position.x -= move
			if magnet_time > 0.0:
				var to_player: Vector2 = player.position - g.position
				var d: float = to_player.length()
				if d < MAGNET_RADIUS and d > 1.0:
					g.position += to_player / d * minf(MAGNET_PULL * delta, d)
			if g.position.x < -60.0:
				g.deactivate()

	if powerup.active:
		powerup.position.x -= move
		if powerup.position.x < -80.0:
			powerup.deactivate()


# Optional artwork: art/background.png covers the whole screen.
func _add_background() -> void:
	var tex := Art.load_texture("background")
	if tex == null:
		return
	var bg := TextureRect.new()
	bg.texture = tex
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = Vector2(SCREEN_W, SCREEN_H)
	bg.z_index = -100
	add_child(bg)
	move_child(bg, 0)


# ---------------------------------------------------------------------------
# GAME FLOW
# ---------------------------------------------------------------------------
func go_to_menu() -> void:
	get_tree().paused = false
	state = State.MENU
	running = false
	_reset_world()
	ui.show_menu(best_score, best_distance, total_gems, sound_on, _daily_line())


func start_game() -> void:
	get_tree().paused = false
	if daily_mode:
		# Same seed all day (UTC date), so every player gets the same course.
		daily_date = Time.get_date_string_from_system(true)
		rng.seed = hash(daily_date)
	else:
		rng.randomize()
	_reset_world()
	state = State.PLAYING
	running = true
	player.enabled = true
	ui.show_playing()


func pause_game() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	running = false
	get_tree().paused = true
	ui.show_paused(sound_on)


func resume_game() -> void:
	if state != State.PAUSED:
		return
	get_tree().paused = false
	state = State.PLAYING
	running = true
	ui.show_playing()


# Called by the player first. Returns true if the hit was soaked up.
func absorb_hit() -> bool:
	if state != State.PLAYING:
		return false
	if invulnerable_time > 0.0:
		return true
	if has_shield:
		has_shield = false
		invulnerable_time = SHIELD_GRACE
		player.set_shield(false)
		player.blink(SHIELD_GRACE)
		_play(sfx_shield)
		_popup("SHIELD!", player.position, Color(0.55, 0.8, 1.0))
		return true
	return false


# Called by the player when it touches an obstacle.
func on_player_hit() -> void:
	if state != State.PLAYING:
		return
	state = State.GAME_OVER
	running = false
	_play(sfx_hit)

	var final_distance := int(distance)
	var shown_best := best_score
	var new_best := false
	if daily_mode:
		if daily_best_date != daily_date:
			daily_best_date = daily_date
			daily_best = 0
		new_best = total_score > daily_best
		if new_best:
			daily_best = total_score
		shown_best = daily_best
	else:
		new_best = total_score > best_score
		if new_best:
			best_score = total_score
		shown_best = best_score
		if final_distance > best_distance:
			best_distance = final_distance
	_write_save()

	ui.show_game_over(total_score, final_distance, shown_best, new_best, gems_run, total_gems, close_calls, daily_mode)


func _today() -> String:
	return Time.get_date_string_from_system(true)


func _daily_line() -> String:
	var best := daily_best if daily_best_date == _today() else 0
	return "Daily best: %d" % best


func _reset_world() -> void:
	total_score = 0
	distance = 1.0
	obstacle_speed = BASE_SPEED
	cycle = 0
	introduced.clear()
	last_was_overhead = false
	last_special = false
	same_side_run = 0
	ground_bag.clear()
	ceiling_bag.clear()
	gems_run = 0
	close_calls = 0
	close_streak = 0
	phase = "normal"
	phase_left = NORMAL_RUN
	gem_streak = 0
	has_shield = false
	magnet_time = 0.0
	slow_time = 0.0
	speed_mult = 1.0
	invulnerable_time = 0.0
	last_powerup_eff = -1000.0
	ui.set_powerups("")
	score_label.text = "Score:0"
	distance_label.text = "Distance:0m"
	ui.set_gems(0)
	player.reset()

	for g in gems:
		g.deactivate()
	powerup.deactivate()
	for o in obstacles:
		o.deactivate()
	for o in obstacles:
		o.activate()
		_place_at_back(o)


func increase_score() -> void:
	_add_score(1)
	_play(sfx_point)


func _add_score(amount: int) -> void:
	total_score += amount
	score_label.text = "Score:" + str(total_score)


# ---------------------------------------------------------------------------
# OBSTACLE LAYOUT
# ---------------------------------------------------------------------------
func _gap_time() -> float:
	var t := clampf(distance / GAP_TIME_END_DISTANCE, 0.0, 1.0)
	return lerpf(GAP_TIME_START, GAP_TIME_END, t)


# Counts obstacles and switches between normal / storm / breather.
func _advance_phase() -> void:
	if distance < PHASE_START:
		return
	phase_left -= 1
	if phase_left > 0:
		return
	if phase == "normal":
		phase = "storm" if rng.randf() < 0.5 else "breather"
		phase_left = SPECIAL_RUN
		if state == State.PLAYING:
			if phase == "storm":
				_popup("STORM!", Vector2(360.0, 420.0), Color(1.0, 0.55, 0.45))
			else:
				_popup("BREATHER", Vector2(360.0, 420.0), Color(0.55, 1.0, 0.8))
	else:
		phase = "normal"
		phase_left = NORMAL_RUN


func _start_new_cycle() -> void:
	# Speed goes up (see CYCLE_SPEED_BONUS), heights are reshuffled,
	# and the distance keeps counting.
	cycle += 1
	ground_bag.clear()
	ceiling_bag.clear()


# Picks what the next obstacle will be:
# "ground", "overhead", "fall", "triangle" or "rise".
func _choose_type(eff: float) -> String:
	# A newly unlocked type always shows up right away, once.
	for t in INTRO_ORDER:
		if eff >= UNLOCK[t] and not introduced.has(t):
			if t != "overhead" and last_special:
				break   # wait one obstacle so two special ones never come back to back
			introduced[t] = true
			return t

	# Which side? Usually the opposite one, never too many in a row.
	var overhead := false
	if eff >= UNLOCK["overhead"]:
		var switch_side: bool = rng.randf() < SWITCH_SIDE_CHANCE or same_side_run >= MAX_SAME_SIDE
		overhead = (not last_was_overhead) if switch_side else last_was_overhead

	# Sometimes a special one (never two in a row).
	if not last_special and eff >= UNLOCK["fall"]:
		var ramp: float = (eff - UNLOCK["fall"]) / SPECIAL_RAMP_METRES
		var chance := clampf(
			SPECIAL_CHANCE_START + ramp * (SPECIAL_CHANCE_MAX - SPECIAL_CHANCE_START),
			SPECIAL_CHANCE_START,
			SPECIAL_CHANCE_MAX
		)
		if rng.randf() < chance:
			var options: Array[String] = []
			if overhead:
				options.append("fall")
			else:
				if eff >= UNLOCK["triangle"]:
					options.append("triangle")
				if eff >= UNLOCK["rise"]:
					options.append("rise")
			if not options.is_empty():
				return options[rng.randi() % options.size()]

	return "overhead" if overhead else "ground"


# Sends an obstacle to the back of the line, a (slightly random) gap behind
# the right-most one, and decides what kind of obstacle it becomes.
func _place_at_back(o) -> void:
	_advance_phase()
	var rightmost: float = 0.0
	var prev = null
	for other in obstacles:
		if other != o and other.active and other.position.x >= rightmost:
			rightmost = other.position.x
			prev = other

	var phase_gap := 1.0
	if phase == "storm":
		phase_gap = STORM_GAP
	elif phase == "breather":
		phase_gap = BREATHER_GAP
	var gap_px: float = obstacle_speed * _gap_time() * phase_gap * rng.randf_range(GAP_JITTER_MIN, GAP_JITTER_MAX)
	o.position.x = maxf(rightmost + gap_px, SCREEN_W + 100.0)

	# The distance the player will have reached when this obstacle arrives.
	var eff: float = distance + (o.position.x - PLAYER_X) / maxf(obstacle_speed, 1.0) * distance_speed

	var type := _choose_type(eff)
	var triangle := type == "triangle"
	var overhead := type == "overhead" or type == "fall"
	var animated := type == "fall" or type == "rise"

	if overhead == last_was_overhead:
		same_side_run += 1
	else:
		same_side_run = 1
	last_was_overhead = overhead
	last_special = type == "fall" or type == "triangle" or type == "rise"

	var height: float
	if triangle:
		height = rng.randf_range(560.0, 680.0)
	elif overhead:
		height = _draw_height(ceiling_heights, ceiling_bag, eff)
	else:
		height = _draw_height(ground_heights, ground_bag, eff)

	o.configure(triangle, overhead, height, animated)

	if prev != null:
		if not _maybe_spawn_powerup(prev, o, eff):
			_spawn_gems(prev, o)


# Heights come out of a shuffled "bag", so every height is used before any
# repeats, but in a different order each time.
func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _draw_height(list: Array[float], bag: Array[float], eff: float) -> float:
	if bag.is_empty():
		bag.assign(list)
		_shuffle(bag)
	var h: float = bag.pop_back()
	var jitter := 35.0
	if eff >= RANDOM_START or cycle >= RANDOM_CYCLE:
		jitter = 70.0
	return clampf(h + rng.randf_range(-jitter, jitter), 360.0, 740.0)


# ---------------------------------------------------------------------------
# GEMS
# ---------------------------------------------------------------------------
func _make_gems() -> void:
	for i in GEM_POOL:
		var g = GemScript.new()
		add_child(g)
		g.body_entered.connect(_on_gem_touched.bind(g))
		gems.append(g)


# The safe lane next to an obstacle: x = highest y, y = lowest y the player's
# centre can be at and still clear it comfortably.
func _lane_bounds(o) -> Vector2:
	var h: float = o.full_height
	var r: float = Art.PLAYER_HITBOX_RADIUS + 20.0
	if o.from_ceiling:
		return Vector2(h + r, 1240.0)
	return Vector2(40.0, 1280.0 - h - r)


# Middle of the safe lane next to an obstacle.
func _lane_center(o) -> float:
	var b := _lane_bounds(o)
	return (b.x + b.y) / 2.0


func _pick_gem_pattern() -> String:
	var r := rng.randf()
	var acc := 0.0
	for k in GEM_PATTERN_WEIGHTS:
		var w: float = GEM_PATTERN_WEIGHTS[k]
		acc += w
		if r < acc:
			return str(k)
	return "none"


# Gems between two obstacles. The pattern is random, so the gems can't be
# trusted to show where the next gap is.
func _spawn_gems(prev, o) -> void:
	var pattern := _pick_gem_pattern()
	if pattern == "none" and phase == "breather":
		pattern = "safe"
	if pattern == "none":
		return
	var count := rng.randi_range(GEM_COUNT_MIN, GEM_COUNT_MAX)
	var span: float = o.position.x - prev.position.x
	var y0 := _lane_center(prev)
	var bounds := _lane_bounds(o)
	var y1 := _lane_center(o)

	var ys: Array[float] = []
	match pattern:
		"safe":
			var dy := clampf(y1 - y0, -240.0, 240.0)
			for i in count:
				ys.append(y0 + dy * float(i) / float(count - 1))
		"decoy":
			# Leans towards the dangerous edge of the next obstacle's lane.
			var edge: float = bounds.y - 10.0 if not o.from_ceiling else bounds.x + 10.0
			var start := clampf(lerpf(y1, edge, 0.35), 100.0, 1180.0)
			var end := clampf(edge, 100.0, 1180.0)
			for i in count:
				ys.append(lerpf(start, end, float(i) / float(count - 1)))
		_:
			# Scatter: a wandering path with gentle steps (easy to follow).
			var y := rng.randf_range(200.0, 1080.0)
			for i in count:
				ys.append(y)
				y = clampf(y + rng.randf_range(-130.0, 130.0), 120.0, 1160.0)

	for i in count:
		var g = _free_gem()
		if g == null:
			return
		var f := float(i) / float(count - 1)
		g.place(prev.position.x + span * (0.3 + 0.4 * f), ys[i])


# ---------------------------------------------------------------------------
# POWER-UPS
# ---------------------------------------------------------------------------
func _make_powerup() -> void:
	powerup = PowerupScript.new()
	add_child(powerup)
	powerup.body_entered.connect(_on_powerup_touched)


# Maybe puts a power-up in the gap between two obstacles. Returns true if it
# did (that gap then gets no gems).
func _maybe_spawn_powerup(prev, o, eff: float) -> bool:
	if eff < POWERUP_MIN_DISTANCE or eff - last_powerup_eff < POWERUP_COOLDOWN_M:
		return false
	# Always draw both numbers, so a daily seed gives everybody the same run.
	var roll := rng.randf()
	var pick := rng.randi() % 3
	if powerup.active or roll > POWERUP_CHANCE:
		return false
	var kinds := ["shield", "magnet", "slow"]
	if pick == 2 and eff < SLOW_UNLOCK:
		pick = 0
	last_powerup_eff = eff
	var y := (_lane_center(prev) + _lane_center(o)) / 2.0
	powerup.place(kinds[pick], (prev.position.x + o.position.x) / 2.0, y)
	return true


func _on_powerup_touched(_body: Node2D) -> void:
	if not running or not powerup.active:
		return
	var kind: String = powerup.kind
	powerup.deactivate()
	_play(sfx_power)
	match kind:
		"shield":
			has_shield = true
			player.set_shield(true)
			_popup("SHIELD", player.position, Color(0.55, 0.8, 1.0))
		"magnet":
			magnet_time = MAGNET_TIME
			player.set_magnet(true)
			_popup("MAGNET", player.position, Color(1.0, 0.6, 0.45))
		"slow":
			slow_time = SLOW_TIME
			_popup("SLOW-MO", player.position, Color(0.78, 0.62, 1.0))


func _update_effects(delta: float) -> void:
	invulnerable_time = maxf(invulnerable_time - delta, 0.0)
	if magnet_time > 0.0:
		magnet_time -= delta
		if magnet_time <= 0.0:
			magnet_time = 0.0
			player.set_magnet(false)
	if slow_time > 0.0:
		slow_time = maxf(slow_time - delta, 0.0)
	var target := SLOW_FACTOR if slow_time > 0.0 else 1.0
	speed_mult = move_toward(speed_mult, target, 2.5 * delta)

	var parts := PackedStringArray()
	if has_shield:
		parts.append("SHIELD")
	if magnet_time > 0.0:
		parts.append("MAGNET %d" % ceili(magnet_time))
	if slow_time > 0.0:
		parts.append("SLOW %d" % ceili(slow_time))
	ui.set_powerups("   ".join(parts))


func _free_gem():
	for g in gems:
		if not g.active:
			return g
	return null


func _on_gem_touched(_body: Node2D, g) -> void:
	if not running or not g.active:
		return
	g.deactivate()
	gems_run += 1
	total_gems += 1
	ui.set_gems(gems_run)

	# Quick pick-ups in a row make the sound climb.
	var now := Time.get_ticks_msec()
	if now - last_gem_msec < 700:
		gem_streak += 1
	else:
		gem_streak = 0
	last_gem_msec = now
	if sfx_gem != null:
		sfx_gem.pitch_scale = minf(1.0 + 0.07 * gem_streak, 1.8)
	_play(sfx_gem)


# ---------------------------------------------------------------------------
# CLOSE CALLS
# ---------------------------------------------------------------------------
func _check_close_call(o) -> void:
	if o.close_checked:
		return
	var c: float = o.clearance_to(player.position, Art.PLAYER_HITBOX_RADIUS)
	if c != INF:
		o.was_overlapping = true
		o.min_clear = minf(o.min_clear, c)
	elif o.was_overlapping:
		o.close_checked = true
		if o.min_clear >= 0.0 and o.min_clear <= CLOSE_CALL_PX:
			close_calls += 1
			close_streak += 1
			var combo := mini(close_streak, COMBO_MAX)
			var bonus := CLOSE_CALL_BONUS * combo
			if phase == "storm":
				bonus *= 2
			_add_score(bonus)
			_play(sfx_close)
			var text := "CLOSE CALL! +%d" % bonus
			if combo > 1:
				text = "CLOSE CALL x%d! +%d" % [combo, bonus]
			_popup(text, player.position, Color(0.99, 0.90, 0.54))
		else:
			close_streak = 0


func _popup(text: String, pos: Vector2, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.size = Vector2(340.0, 44.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	label.z_index = 20
	add_child(label)
	label.position = pos + Vector2(-170.0, -90.0)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 60.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)


# ---------------------------------------------------------------------------
# BUTTON HANDLERS
# ---------------------------------------------------------------------------
func _on_start_pressed() -> void:
	_play(sfx_click)
	daily_mode = false
	start_game()


func _on_daily_pressed() -> void:
	_play(sfx_click)
	daily_mode = true
	start_game()


# Restart keeps whichever mode was being played.
func _on_restart_pressed() -> void:
	_play(sfx_click)
	start_game()


func _on_menu_pressed() -> void:
	_play(sfx_click)
	go_to_menu()


func _on_pause_pressed() -> void:
	_play(sfx_click)
	pause_game()


func _on_resume_pressed() -> void:
	_play(sfx_click)
	resume_game()


func _on_splash_started() -> void:
	_play(sfx_logo)


func _on_splash_finished() -> void:
	if sfx_logo != null and sfx_logo.playing:
		sfx_logo.stop()
	_play_music()


func _on_escape() -> void:
	if state == State.PLAYING:
		pause_game()
	elif state == State.PAUSED:
		resume_game()


func toggle_sound() -> void:
	sound_on = not sound_on
	AudioServer.set_bus_mute(0, not sound_on)
	_write_save()
	ui.set_sound_text(sound_on)
	_play(sfx_click)


# ---------------------------------------------------------------------------
# SAVING
# ---------------------------------------------------------------------------
func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score = int(cfg.get_value("best", "score", 0))
		best_distance = int(cfg.get_value("best", "distance", 0))
		total_gems = int(cfg.get_value("wallet", "gems", 0))
		sound_on = bool(cfg.get_value("settings", "sound", true))
		daily_best_date = str(cfg.get_value("daily", "date", ""))
		daily_best = int(cfg.get_value("daily", "best", 0))


func _write_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("best", "score", best_score)
	cfg.set_value("best", "distance", best_distance)
	cfg.set_value("wallet", "gems", total_gems)
	cfg.set_value("settings", "sound", sound_on)
	cfg.set_value("daily", "date", daily_best_date)
	cfg.set_value("daily", "best", daily_best)
	cfg.save(SAVE_PATH)


# ---------------------------------------------------------------------------
# AUDIO  (the game still runs if a sound file is missing)
# ---------------------------------------------------------------------------
func _setup_audio() -> void:
	music_player = _make_player("res://audio/music", -12.0, false)
	music_player.finished.connect(music_player.play)
	sfx_point = _make_player("res://audio/point", -8.0, true)
	sfx_hit = _make_player("res://audio/hit", -4.0, true)
	sfx_click = _make_player("res://audio/click", -6.0, true)
	sfx_logo = _make_player("res://audio/logo", -6.0, true)
	sfx_gem = _make_player("res://audio/gem", -9.0, true)
	sfx_gem.max_polyphony = 4
	sfx_close = _make_player("res://audio/close", -5.0, true)
	sfx_power = _make_player("res://audio/powerup", -6.0, true)
	sfx_shield = _make_player("res://audio/shield_break", -4.0, true)
	AudioServer.set_bus_mute(0, not sound_on)


# base_path has no file ending: audio/<name>.wav, .ogg or .mp3 are all accepted.
func _make_player(base_path: String, volume_db: float, always_on: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = volume_db
	if always_on:
		p.process_mode = Node.PROCESS_MODE_ALWAYS
	for ext in ["wav", "ogg", "mp3"]:
		var path: String = base_path + "." + ext
		if ResourceLoader.exists(path):
			p.stream = load(path)
			break
	add_child(p)
	return p


func _play(p: AudioStreamPlayer) -> void:
	if p != null and p.stream != null:
		p.play()


func _play_music() -> void:
	if music_player.stream != null and not music_player.playing:
		music_player.play()
