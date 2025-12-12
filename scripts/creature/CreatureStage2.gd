extends Node2D

# CreatureStage2 — Intent Formation Creature
#
# Stage 2 introduces:
# - Delayed reactions (creature pauses before responding)
# - Variable reaction strength (sometimes under/over-reacts)
# - Preference-based behavior (reacts differently to preferred patterns)
# - Anticipation (becomes subtly restless when expected input delayed)
# - Autonomous soft need drift (internal state changes over time)
#
# Does NOT add:
# - New inputs (still tap-only)
# - Autonomous actions
# - UI elements
# - Sound
# - Text
#
# The creature feels less reactive, more "present"

var tap_start_time := 0
var brain2
var traits
var interactions
var last_tap_time := -1
var current_emotion := "neutral"

# Stage 2 specific state
var pending_reaction := false
var reaction_timer := 0.0
var reaction_strength := 1.0
var drift_accumulator := 0.0

func _ready():
	$AnimationPlayer.play("pulse")

	# Get Stage 2 brain
	brain2 = get_parent().get_node("CreatureBrain2")
	traits = brain2.creature_data["traits"]
	interactions = brain2.creature_data["interactions"]


func _process(delta):
	# Passive behavior — drift and decay happen continuously
	_process_passive_drift(delta)

	# Calculate and express restlessness when anticipating
	_process_anticipation(delta)

	# Handle delayed reactions
	if pending_reaction:
		reaction_timer -= delta
		if reaction_timer <= 0.0:
			_execute_delayed_reaction()


# -------------------------------------------------------
# PASSIVE INTERNAL DRIFT
# -------------------------------------------------------

# Soft needs drift autonomously, stimulation decays
# Creature's internal state changes even without input
func _process_passive_drift(delta):
	drift_accumulator += delta

	# Update needs every 2 seconds
	if drift_accumulator >= 2.0:
		brain2.drift_soft_needs(drift_accumulator)
		drift_accumulator = 0.0

	# Decay recent stimulation continuously
	brain2.decay_stimulation(delta)


# -------------------------------------------------------
# ANTICIPATION EXPRESSION
# -------------------------------------------------------

# When creature expects input that doesn't arrive, show subtle restlessness
# This is NOT punishment — it's waiting
func _process_anticipation(delta):
	var restlessness = brain2.calculate_restlessness(delta)

	if restlessness > 0.2:
		_express_restlessness(restlessness)


# Visual expression of anticipation/waiting
# Creature becomes subtly more active when expecting interaction
func _express_restlessness(intensity: float):
	# Modify animation speed subtly based on restlessness
	if $AnimationPlayer.is_playing():
		var speed_modifier = 1.0 + (intensity * 0.3)
		$AnimationPlayer.speed_scale = speed_modifier

		# Restlessness influences patience
		var state = brain2.creature_data["stage2_internal_state"]
		state["patience"] = lerp(state["patience"], 0.6, 0.01)
		brain2.creature_data["stage2_internal_state"] = state


# -------------------------------------------------------
# INPUT HANDLING — Same as Stage 0, different processing
# -------------------------------------------------------

func _on_area_2d_input_event(_viewport, event, _shape_idx):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			tap_start_time = Time.get_ticks_msec()
		else:
			var duration = Time.get_ticks_msec() - tap_start_time
			_register_tap(duration)


func _register_tap(duration: int) -> void:
	var now = Time.get_ticks_msec()
	var interval = null if last_tap_time == -1 else (now - last_tap_time)
	last_tap_time = now

	# Log entry (same as Stage 0)
	var entry = {
		"time": now,
		"duration": duration,
		"interval": interval
	}

	brain2.creature_data["tap_log"].append(entry)
	if brain2.creature_data["tap_log"].size() > 100:
		brain2.creature_data["tap_log"].pop_front()

	# Base trait growth (preserved from Stage 0)
	interactions["taps"] += 1
	traits["trust"] += 0.002
	traits["curiosity"] += 0.001
	traits["understanding"] += float(duration) / 2000.0

	# PATTERN LEARNING (same analysis as Stage 0)
	var analysis = _analyze_patterns()

	if analysis != null:
		# Pattern counters
		var counts = brain2.creature_data["pattern_counts"]
		if analysis["burst"]:
			counts["burst"] += 1
		if analysis["calm"]:
			counts["calm"] += 1
		if analysis["rhythm"]:
			counts["rhythm"] += 1
		brain2.creature_data["pattern_counts"] = counts

		# Emotion evaluation
		var new_emotion = _evaluate_emotion(analysis)

		if brain2.creature_data.get("emotion", "neutral") != new_emotion:
			brain2.creature_data["emotion"] = new_emotion
			_apply_emotion_visuals(new_emotion)

		# Emotional trait nudges (same as Stage 0)
		match new_emotion:
			"excited":
				traits["curiosity"] += 0.002
			"calm":
				traits["trust"] += 0.002
			"focused":
				traits["understanding"] += 0.002
			"confused":
				traits["understanding"] -= 0.001

		# Pattern trait nudges
		if analysis["burst"]:
			traits["curiosity"] += 0.003
		if analysis["rhythm"]:
			traits["trust"] += 0.004
		if analysis["calm"]:
			traits["understanding"] += 0.003

		# --- STAGE 2 SPECIFIC PROCESSING ---

		# Update preferences based on experienced patterns
		brain2.update_preferences(analysis)

		# Learn anticipation timing
		brain2.update_anticipation()

		# Add stimulation from this interaction
		brain2.add_stimulation(analysis)

		# Calculate Stage 2 reaction parameters
		var delay = brain2.calculate_reaction_delay(analysis)
		reaction_strength = brain2.calculate_reaction_dampening(analysis)

		# Schedule delayed reaction instead of immediate
		_schedule_reaction(delay, reaction_strength)

	# Clamp & persist
	_clamp_traits()
	brain2.creature_data["traits"] = traits
	brain2.creature_data["interactions"] = interactions
	brain2.save_creature()

	# Check if ready for Stage 3 (future)
	if brain2.check_stage3_readiness():
		print("STAGE 2 COMPLETE — Ready to evolve to Stage 3!")


# -------------------------------------------------------
# DELAYED REACTION SYSTEM — Core Stage 2 mechanic
# -------------------------------------------------------

# Instead of reacting immediately, creature schedules reaction
# Delay and strength vary based on internal state
func _schedule_reaction(delay_seconds: float, strength: float):
	pending_reaction = true
	reaction_timer = delay_seconds
	reaction_strength = strength


# Execute reaction after delay has elapsed
func _execute_delayed_reaction():
	pending_reaction = false

	# Reset animation speed (in case restlessness modified it)
	$AnimationPlayer.speed_scale = 1.0

	# Reaction strength affects scale and duration
	var scale_max = 1.0 + (0.3 * reaction_strength)
	var duration_base = 0.1

	# Muted reactions are slower and smaller
	if reaction_strength < 0.7:
		duration_base = 0.15
		scale_max = lerp(1.0, 1.2, reaction_strength)

	# Enthusiastic reactions are faster and bigger
	elif reaction_strength > 1.2:
		duration_base = 0.08
		scale_max = lerp(1.2, 1.4, (reaction_strength - 1.2) / 0.3)

	# Execute visual reaction
	var t = create_tween()
	t.tween_property($Sprite2D, "scale", Vector2(scale_max, scale_max), duration_base)
	t.tween_property($Sprite2D, "scale", Vector2(1.0, 1.0), duration_base)

	# Adjust patience based on reaction
	var state = brain2.creature_data["stage2_internal_state"]
	if reaction_strength < 0.6:
		# Underwhelming reaction increases patience
		state["patience"] = lerp(state["patience"], 0.9, 0.05)
	else:
		# Strong reaction slightly reduces patience
		state["patience"] = lerp(state["patience"], 0.7, 0.02)

	state["patience"] = clamp(state["patience"], 0.5, 1.0)
	brain2.creature_data["stage2_internal_state"] = state


# -------------------------------------------------------
# PATTERN ANALYSIS — Same as Stage 0
# -------------------------------------------------------

func _clamp_traits():
	traits["trust"] = clamp(traits["trust"], 0.0, 1.0)
	traits["curiosity"] = clamp(traits["curiosity"], 0.0, 1.0)
	traits["understanding"] = clamp(traits["understanding"], 0.0, 1.0)


func _analyze_patterns():
	var taps = brain2.creature_data["tap_log"]
	if taps.size() < 10:
		return null

	var intervals: Array = []
	for t in taps:
		if t["interval"] != null:
			intervals.append(t["interval"])

	if intervals.size() < 5:
		return null

	# Short-term (last 20)
	var recent = intervals.slice(max(0, intervals.size() - 20), intervals.size())

	var recent_total := 0.0
	for i in recent:
		recent_total += i
	var st_avg = recent_total / recent.size()

	var st_var_sum := 0.0
	for i in recent:
		st_var_sum += pow(i - st_avg, 2)
	var st_var = st_var_sum / recent.size()

	# Update brain's long-term stats
	brain2.creature_data["tap_stats"] = _update_tap_stats(intervals)
	var lt_avg = brain2.creature_data["tap_stats"]["avg_interval"]
	var lt_var = brain2.creature_data["tap_stats"]["variance"]

	var calm_enter = st_avg > lt_avg * 1.18
	var calm_exit  = st_avg < lt_avg * 1.10

	var calm = false
	if brain2.creature_data.get("emotion") == "calm":
		calm = not calm_exit
	else:
		calm = calm_enter

	var burst = st_avg < lt_avg * 0.75
	var rhythm = st_var < lt_var * 0.9

	return {
		"short_avg": st_avg,
		"short_variance": st_var,
		"long_avg": lt_avg,
		"long_variance": lt_var,
		"burst": burst,
		"rhythm": rhythm,
		"calm": calm
	}


func _update_tap_stats(intervals: Array) -> Dictionary:
	var stats = brain2.creature_data["tap_stats"]

	if intervals.size() < 5:
		return stats

	var total := 0.0
	for i in intervals:
		total += i
	var avg = total / intervals.size()

	var var_sum := 0.0
	for i in intervals:
		var_sum += pow(i - avg, 2)
	var variance = var_sum / intervals.size()

	var norm_variance = variance / max(avg, 1)

	if stats["avg_interval"] == null:
		stats["avg_interval"] = avg
	else:
		stats["avg_interval"] = lerp(stats["avg_interval"], avg, 0.03)

	if stats["variance"] == null:
		stats["variance"] = norm_variance
	else:
		stats["variance"] = lerp(stats["variance"], norm_variance, 0.03)

	return stats


func _evaluate_emotion(patterns: Dictionary) -> String:
	var trust = traits["trust"]
	var curiosity = traits["curiosity"]
	var understanding = traits["understanding"]

	if patterns["burst"] and curiosity > 0.3:
		return "excited"

	if patterns["calm"] and trust > 0.25:
		return "calm"

	if patterns["rhythm"] and understanding > 0.15:
		return "focused"

	if (not patterns["burst"] and not patterns["calm"] and not patterns["rhythm"]) and understanding < 0.1:
		return "confused"

	return "neutral"


# -------------------------------------------------------
# VISUAL EXPRESSION — Same animations, different timing
# -------------------------------------------------------

func _apply_emotion_visuals(new_emotion: String) -> void:
	if new_emotion == current_emotion:
		return
	current_emotion = new_emotion

	var anim = $AnimationPlayer

	# Stage 2 difference: Emotion transitions are slower
	# Reset speed before changing (might have been modified by restlessness)
	anim.speed_scale = 1.0

	match new_emotion:
		"excited":
			anim.play("excited_pulse")
		"calm":
			anim.play("slow_breathe")
		"focused":
			anim.play("tight_glow")
		"confused":
			anim.play("jitters")
		"neutral":
			anim.play("pulse")

	# In Stage 2, emotions influence patience
	var state = brain2.creature_data["stage2_internal_state"]
	match new_emotion:
		"excited":
			state["patience"] = lerp(state["patience"], 0.6, 0.1)  # Less patient
		"calm":
			state["patience"] = lerp(state["patience"], 0.95, 0.1)  # More patient
		"focused":
			state["patience"] = lerp(state["patience"], 0.85, 0.05)
		_:
			state["patience"] = lerp(state["patience"], 0.75, 0.05)

	brain2.creature_data["stage2_internal_state"] = state
