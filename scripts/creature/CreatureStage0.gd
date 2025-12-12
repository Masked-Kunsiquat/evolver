extends Node2D

var tap_start_time := 0
var brain
var traits
var interactions
var last_tap_time := -1
var current_emotion := "neutral"

func _ready():
	$AnimationPlayer.play("pulse")

	brain = get_parent().get_node("CreatureBrain")
	traits = brain.creature_data["traits"]
	interactions = brain.creature_data["interactions"]


# -------------------------------------------------------
# INPUT / TAP TRACKING
# -------------------------------------------------------

func _on_area_2d_input_event(_viewport, event, _shape_idx):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			tap_start_time = Time.get_ticks_msec()
		else:
			var duration = Time.get_ticks_msec() - tap_start_time
			_register_tap(duration)


func _register_tap(duration: int) -> void:
	print("Tap registered! Duration =", duration)

	var now = Time.get_ticks_msec()
	var interval = null if last_tap_time == -1 else (now - last_tap_time)
	last_tap_time = now

	# Log entry
	var entry = {
		"time": now,
		"duration": duration,
		"interval": interval
	}

	brain.creature_data["tap_log"].append(entry)
	if brain.creature_data["tap_log"].size() > 100:
		brain.creature_data["tap_log"].pop_front()

	# Base trait growth (Stage 0 primitive learning)
	interactions["taps"] += 1
	traits["trust"] += 0.002
	traits["curiosity"] += 0.001
	traits["understanding"] += float(duration) / 2000.0

	# PATTERN LEARNING
	var analysis = analyze_patterns()
	if analysis != null:
		print("Pattern:", analysis)

		# --- Pattern counters ---
		var counts = brain.creature_data["pattern_counts"]
		if analysis["burst"]:
			counts["burst"] += 1
		if analysis["calm"]:
			counts["calm"] += 1
		if analysis["rhythm"]:
			counts["rhythm"] += 1
		brain.creature_data["pattern_counts"] = counts

		# --- Emotion evaluation ---
		var new_emotion = evaluate_emotion(analysis)

		if brain.get_emotion() != new_emotion:
			brain.set_emotion(new_emotion)
			_apply_emotion_visuals(new_emotion)
			print("Emotion ->", new_emotion)

		# Emotional nudges
		match new_emotion:
			"excited":
				traits["curiosity"] += 0.002
			"calm":
				traits["trust"] += 0.002
			"focused":
				traits["understanding"] += 0.002
			"confused":
				traits["understanding"] -= 0.001

		# Pattern nudges
		if analysis["burst"]:
			traits["curiosity"] += 0.003
		if analysis["rhythm"]:
			traits["trust"] += 0.004
		if analysis["calm"]:
			traits["understanding"] += 0.003

	# Clamp & persist
	_clamp_traits()
	brain.creature_data["traits"] = traits
	brain.creature_data["interactions"] = interactions
	brain.save_creature()

	# Stage 0 → Stage 1 evolution check
	if brain.check_stage0_evolution():
		print("STAGE 0 COMPLETE — Ready to evolve to Stage 1!")

	_react()


# -------------------------------------------------------
# ANALYSIS + EMOTION
# -------------------------------------------------------

func _clamp_traits():
	traits["trust"] = clamp(traits["trust"], 0.0, 1.0)
	traits["curiosity"] = clamp(traits["curiosity"], 0.0, 1.0)
	traits["understanding"] = clamp(traits["understanding"], 0.0, 1.0)


func analyze_patterns():
	var taps = brain.creature_data["tap_log"]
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

	# Long-term memory (from brain)
	brain.update_tap_stats(intervals)
	var lt_avg = brain.creature_data["tap_stats"]["avg_interval"]
	var lt_var = brain.creature_data["tap_stats"]["variance"]

	var calm_enter = st_avg > lt_avg * 1.18
	var calm_exit  = st_avg < lt_avg * 1.10

	var calm = false
	if brain.get_emotion() == "calm":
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


func evaluate_emotion(patterns: Dictionary) -> String:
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
# VISUALS
# -------------------------------------------------------

func _apply_emotion_visuals(new_emotion: String) -> void:
	if new_emotion == current_emotion:
		return
	current_emotion = new_emotion

	var anim = $AnimationPlayer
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


func _react() -> void:
	var t = create_tween()
	t.tween_property($Sprite2D, "scale", Vector2(1.2, 1.2), 0.1)
	t.tween_property($Sprite2D, "scale", Vector2(1.0, 1.0), 0.1)
