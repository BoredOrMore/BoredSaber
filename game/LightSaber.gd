# The lightsaber logic is mostly contained in the BeepSaber_Game.gd
# here I only track the extended/sheethed state and provide helper functions to
# trigger the necessary animations
extends Area3D
class_name LightSaber

# the type of note this saber can cut (0 -> left, 1 -> right)
@export var type := 0 # (int, 0, 1)
@export var song_player_ref: AudioStreamPlayer

# store the saber material in a variable so the main game can set the color on initialize
@onready var _anim := $AnimationPlayer as AnimationPlayer
@onready var _ray_cast := $RayCast3D as RayCast3D
@onready var _swing_cast := $SwingableRayCast as SwingableRayCast
@onready var saber_visual := $saber_holder.get_child(0) as DefaultSaber
@onready var controller := get_parent() as BeepSaberController
@onready var collision_shape := $CollisionShape3D as CollisionShape3D
@onready var collision_cylinder := collision_shape.shape as CylinderShape3D

@export var offset_pos := Vector3.ZERO
@export var offset_rot := Vector3.ZERO
var extra_offset_pos := Vector3.ZERO
var extra_offset_rot := Vector3.ZERO
var second_extra_offset_rot := Vector3.ZERO

var saber_end := Vector3.ZERO
var saber_end_past := Vector3.ZERO
## the tip's last step that moved: a physics tick repeated with the same controller pose (two ticks in one frame, as
## on a dropped frame) moves it zero, which judged a good swing as a bad angle
var _tip_move := Vector3.ZERO
## A ray that starts inside a note's hitbox counts only while the tip moves at least this fast (m/s): a hand resting
## in a note's box (it reaches about 10 cm in front of the player) was cut at once with no swing and judged a bad
## angle (headset log, 2026-11-18). 2 m/s is Beat Saber's "too slow" limit as the modding community reads its code;
## UNTUNED here.
const INSIDE_HIT_MIN_SPEED := 2.0
var last_dt := 0.0
## how hard the controller buzzes while the blade touches the floor or the platform
const FLOOR_RUMBLE := 0.3

var history := Array()
const history_size := 300
## Swing angles as Beat Saber measures them (SimSaber, github.com/MetaGuard/SimSaber, from the game's replays): the
## saber's sweep is added up from the cut back (approach) and on (follow-through) for at most SWING_WINDOW_MS, one
## frame's step at a time, while the plane it sweeps through stays within SWING_STOP_DEG of the cut's: a step turned
## past SWING_FULL_DEG counts less and less, and the first past SWING_STOP_DEG ends the count. It used to be the widest
## angle reached in a fixed 0.2 s before and after, which short-changed long, slower swings (owner, 2026-10-26).
const SWING_WINDOW_MS := 400
const SWING_FULL_DEG := 75.0
const SWING_STOP_DEG := 90.0
const followthrough_time := SWING_WINDOW_MS
var history_tail := history_size - 1

# entry: [time,position,pointing,preswing_angle,accuracy]
var score_queue := Array() 
## Scoring research: once a cut's swing is over, its parts go to the log as a "cut_parts" line. pre and follow are
## what the score uses (fixed 0.2 s windows); pre_swing and follow_swing follow the whole motion instead, back to
## where the swing started and on to where it stopped, ending where the saber turns back by SWING_TURN_BACK_DEG or
## after SWING_LOG_LIMIT_MS. Logging only: the score is unchanged.
const SWING_LOG_LIMIT_MS := 1000
const SWING_TURN_BACK_DEG := 10.0
# entry: [time, pointing, accuracy, preswing, followthrough]
var _cut_log := Array()

func _update_size_and_angle():
	if type == 0:
		@warning_ignore("unsafe_cast")				
		extra_offset_rot = Settings.left_saber_offset_rot
		extra_offset_pos = Settings.left_saber_offset_pos
	else:
		@warning_ignore("unsafe_cast")				
		extra_offset_rot = Settings.right_saber_rotation()
		extra_offset_pos = Settings.right_saber_offset_pos

	if Settings.claws:
		collision_shape.position.y = .2142
		collision_cylinder.height = 0.3744
		#extra_offset_rot.x -= 90
		#extra_offset_pos.z += .055
		#extra_offset_pos.y += -.005
	else:
		collision_cylinder.height = 1.248
		collision_shape.position.y = .651

func _show() -> void:
	_update_size_and_angle()
	if not is_extended() or (Settings.claws and _swing_cast.target_position.y > 1.) or (not Settings.claws and _swing_cast.target_position.y < 1.):
		_anim.play(&"ShowShort" if Settings.claws else &"Show")
		saber_visual._show()

func is_extended() -> bool:
	return saber_visual.is_extended

func _hide() -> void:
	# This check makes sure that we are not already in the hidden state
	# (where we translated the light saber to the hilt) to avoid playing it back
	# again from the fully extended light saber position
	if (is_extended() and _anim.current_animation != "QuickHide"):
		_anim.play(&"HideShort" if Settings.claws else &"Hide")
		saber_visual._hide()

func set_color(color: Color) -> void:
	saber_visual.set_color(color)

func on_settings_changed(key: StringName) -> void:
	match key:
		&"color_left":
			if type == 0:
				saber_visual.set_color(Settings.color_left)
		&"color_right":
			if type == 1:
				saber_visual.set_color(Settings.color_right)
		&"thickness":
			saber_visual.set_thickness(Settings.thickness)
		&"saber_tail":
			saber_visual.set_trail(Settings.saber_tail)
		&"saber_visual":
			set_saber(Settings.get_saber_visuals())
		&"claws":
			set_saber(Settings.get_saber_visuals())
		&"left_saber_offset_pos":
			_update_size_and_angle()
		&"right_saber_offset_pos":
			_update_size_and_angle()
		&"left_saber_offset_rot":
			_update_size_and_angle()
		&"right_saber_offset_rot", &"mirror_saber_rotation":
			_update_size_and_angle()

func _ready() -> void:
	set_saber(Settings.SABER_VISUALS[Settings.saber_visual][1])
	_anim.play(&"QuickHide")
	saber_visual.quickhide()
	saber_visual.set_thickness(Settings.thickness)
	saber_visual.set_trail(Settings.saber_tail)
	
	@warning_ignore("return_value_discarded")
	Settings.changed.connect(on_settings_changed)
	
	if type == 0:
		_swing_cast._set_collision_mask_value(CollisionLayerConstants.LeftNote_bit, true)
	else:
		_swing_cast._set_collision_mask_value(CollisionLayerConstants.RightNote_bit, true)
	_swing_cast._set_collision_mask_value(CollisionLayerConstants.Bombs_bit, true)
	
	_update_size_and_angle()
	
func get_pointing() -> Vector3:
	return (saber_end-global_transform.origin).normalized()
	
func _update_history(time: int) -> void:
	history_tail = (history_tail + 1) % history_size
	if history_tail >= history.size():
		history.append([time, get_pointing()])
	else:
		history[history_tail] = [time, get_pointing()]
	
## Scores a cut once its follow-through is over (at once at an arc's head); returns its approach in degrees.
func add_score(position: Vector3, lane_rotation: float, accuracy: float, arc_head: bool, arc_tail: bool) -> float:
	var time = Time.get_ticks_msec()
	var pointing := get_pointing()
	# Arcs as in Beat Saber (owner, 2026-10-26): the note an arc leaves from needs no follow-through (the arc carries the
	# swing on) and the note it ends at needs no approach. It was the other way round.
	var approach := get_preswing(time)
	var preswing: float = approach[0] if not arc_tail else Constants.TARGET_PRESWING_ANGLE
	if arc_head:
		Scoreboard.add_swing_score(position, lane_rotation, accuracy, preswing, Constants.TARGET_FOLLOWTHROUGH_ANGLE)
	else:
		score_queue.append([Time.get_ticks_msec(), position, lane_rotation, pointing, preswing, accuracy, approach[1]])
	return preswing
	
## Scores a chain head's cut; returns its approach in degrees.
func add_chain_head_score(position: Vector3, lane_rotation: float, accuracy: float) -> float:
	var time = Time.get_ticks_msec()
	var pointing := get_pointing()
	var preswing: float = get_preswing(time)[0]
	Scoreboard.add_swing_score(position, lane_rotation, accuracy, preswing, 0., true)
	return preswing
	
## The approach before a cut at time (ms): [degrees swept, the plane's normal at the cut (zero if the saber stood still)].
func get_preswing(time: int) -> Array:
	var before := _history_between(time - SWING_WINDOW_MS, time)
	before.reverse()
	var steps: Array[Vector3] = []
	for entry: Array in before:
		steps.append(entry[1] as Vector3)
	# the plane of the last step before the cut, oriented with the swing (older cross newer)
	var reference := Vector3.ZERO
	for k in steps.size() - 1:
		var n := steps[k + 1].cross(steps[k])
		if n.length_squared() > 1e-10:
			reference = n.normalized()
			break
	return [swept(steps, reference, true), reference]

## The follow-through after a cut at time (ms), measured against the approach's plane.
func get_followthrough(time: int, reference: Vector3) -> float:
	var steps: Array[Vector3] = []
	for entry: Array in _history_between(time - 1, time + SWING_WINDOW_MS):
		steps.append(entry[1] as Vector3)
	return swept(steps, reference, false)

## Degrees the saber swept along pointings (unit vectors, starting at the cut and going away from it: back in time
## when backward), adding each step while its plane stays within SWING_STOP_DEG of reference (the cut's plane,
## oriented with the swing's direction), and less and less past SWING_FULL_DEG.
static func swept(pointings: Array[Vector3], reference: Vector3, backward: bool) -> float:
	if reference == Vector3.ZERO:
		return 0.0
	var total := 0.0
	for k in pointings.size() - 1:
		# the step in the swing's own direction of travel (older to newer)
		var from := pointings[k + 1] if backward else pointings[k]
		var to := pointings[k] if backward else pointings[k + 1]
		var n := from.cross(to)
		if n.length_squared() < 1e-12:
			continue
		var off := rad_to_deg(n.normalized().angle_to(reference))
		if off > SWING_STOP_DEG:
			break
		var weight := 1.0 if off <= SWING_FULL_DEG else (SWING_STOP_DEG - off) / (SWING_STOP_DEG - SWING_FULL_DEG)
		total += rad_to_deg(from.angle_to(to)) * weight
	return total
	
func _update_score(score_entry) -> void:
	var position := score_entry[1] as Vector3
	var lane_rotation := score_entry[2] as float
	var pointing := score_entry[3] as Vector3
	var preswing := score_entry[4] as float
	var other_component := score_entry[5] as float
	var followthrough := get_followthrough(score_entry[0], score_entry[6] as Vector3)
	Scoreboard.add_swing_score(position, lane_rotation, other_component, preswing, followthrough)
	_cut_log.append([score_entry[0], pointing, other_component, preswing, followthrough])

## The saber's history between two times, oldest first.
func _history_between(from_ms: int, to_ms: int) -> Array:
	var out := []
	var i := history_tail
	for _n in history_size:
		var entry: Array = history[i] if i < history.size() else []
		if entry.size() == 0 or int(entry[0]) < from_ms:
			break
		if int(entry[0]) <= to_ms:
			out.push_front(entry)
		i = (i - 1 + history_size) % history_size
	return out

## The widest angle from pointing reached along entries, stopping where the saber turns back.
static func _swing_until_turn(pointing: Vector3, entries: Array) -> float:
	var widest := 0.0
	for entry: Array in entries:
		var angle := rad_to_deg(acos(clampf(pointing.dot(entry[1] as Vector3), -1.0, 1.0)))
		if angle < widest - SWING_TURN_BACK_DEG:
			break
		widest = maxf(widest, angle)
	return widest

func _log_cut(entry: Array) -> void:
	var time: int = entry[0]
	var pointing: Vector3 = entry[1]
	var before := _history_between(time - SWING_LOG_LIMIT_MS, time)
	before.reverse()
	print("cut_parts hand=%d acc=%.1f pre=%.0f pre_swing=%.0f follow=%.0f follow_swing=%.0f" % [type, entry[2], entry[3],
			_swing_until_turn(pointing, before), entry[4],
			_swing_until_turn(pointing, _history_between(time + 1, time + SWING_LOG_LIMIT_MS))])
	
func _update_scores() -> void:
	var start_time = Time.get_ticks_msec() - followthrough_time
	for i in range(score_queue.size()-1,-1,-1):
		if score_queue[i][0] <= start_time:
			_update_score(score_queue[i])
			score_queue.remove_at(i)
	var log_before := Time.get_ticks_msec() - SWING_LOG_LIMIT_MS
	while not _cut_log.is_empty() and int(_cut_log[0][0]) <= log_before:
		_log_cut(_cut_log.pop_front())
			
func _physics_process(delta: float) -> void:
	position = offset_pos + extra_offset_pos
	rotation_degrees = offset_rot + extra_offset_rot + second_extra_offset_rot
	saber_end_past = saber_end
	saber_end = saber_visual.tip.global_transform.origin
	if not saber_end.is_equal_approx(saber_end_past):
		_tip_move = saber_end - saber_end_past
	var time := Time.get_ticks_msec()
	if Settings.swing_scoring:
		_update_history(time)
		_update_scores()
	
	last_dt = delta
	if is_extended():
		#check floor collision for burn mark
		_ray_cast.force_raycast_update()
		var raycoli := _ray_cast.get_collider()
		if raycoli is Floor:
			var floor_body := raycoli as Floor
			var colipoint := _ray_cast.get_collision_point()
			floor_body.burn_mark(colipoint,type)
			# the blade scraping the floor buzzes the hand and throws the cut sparks up (CutFlash.spray)
			controller.simple_rumble(FLOOR_RUMBLE, 0.05)
			if Settings.cut_flash:
				GlobalReferences.main_game_scene.cut_flash.spray(CutFlash.SPRAY_FLOOR + type, colipoint, Vector3.UP,
						saber_visual.get_color())
	# a blade that is off lights nothing (PlayerLight.gdshader)
	RenderingServer.global_shader_parameter_set(&"left_saber" if type == 0 else &"right_saber", saber_end if is_extended() else Vector3.DOWN * 100.0)

func set_saber(saber_path: String) -> void:
	var newsaber := (load(saber_path) as PackedScene).instantiate()
	if newsaber is DefaultSaber:
		for i in $saber_holder.get_children():
			i.queue_free()
		saber_visual = newsaber
		$saber_holder.add_child(saber_visual)
		saber_visual.set_color(Settings.color_right if type else Settings.color_left)
		saber_visual.set_thickness(Settings.thickness)
		saber_visual.set_trail(Settings.saber_tail)

func set_swingcast_enabled(value: bool) -> void:
	_swing_cast.set_raycasts_enabled(value)

## Cuts what a blade ray hit. A ray that starts inside a hitbox only counts for this saber's own notes (and chain
## links) and only mid-swing: a hand that passes through a bomb's or a wrong-colour note's box, or rests in a note's
## box, without the blade crossing it isn't a hit.
func _handle_area_collided(area: Area3D, from_inside: bool) -> void:
	if Scoreboard.paused: return
	var own_layer := CollisionLayerConstants.LeftNote_bit if type == 0 else CollisionLayerConstants.RightNote_bit
	if from_inside:
		if not area.get_collision_layer_value(own_layer): return
		var tip_speed := _tip_move.length() / last_dt
		# for the cut-detection research (2026-11-18): how often a hit starts inside, and how many wait for the swing
		print("inside_hit saber %d speed %.2f %s" % [type, tip_speed, "cut" if tip_speed >= INSIDE_HIT_MIN_SPEED else "wait"])
		if tip_speed < INSIDE_HIT_MIN_SPEED: return
	var cut_object := area.get_parent()
	if not cut_object is Cuttable: return
	var note := cut_object as Cuttable
	
	var time_offset: float = (
		(note.beat/Map.current_info.beats_per_minute * 60.0)-
		song_player_ref.get_playback_position()
	)
	controller.simple_rumble(0.75, 0.1)
	
	var o := controller.global_transform.origin
	var controller_speed: Vector3 = _tip_move / last_dt
	var cutplane := Plane(o, saber_end, saber_end - _tip_move + Vector3(0, 0, Map.beat_distance * Map.beats_per_second() * 2.0 * last_dt)) # Account for relative position to track speed
	saber_visual.hit(time_offset, note.cut(self, controller_speed, cutplane, controller))

func _on_AnimationPlayer_animation_started(_anim_name: StringName) -> void:
	_swing_cast.adjust_segments = true

func _on_AnimationPlayer_animation_finished(_anim_name: StringName) -> void:
	_swing_cast.adjust_segments = false
