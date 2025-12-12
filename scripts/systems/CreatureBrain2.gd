extends Node

# CreatureBrain2 — Stage 2 Intent Formation Brain
#
# Responsibilities:
# - Manage preference weights (which patterns creature "likes")
# - Track anticipation and expectation timing
# - Calculate soft needs that drift over time
# - Determine reaction delays and dampening
# - Persist all Stage 2 state to creature.json
#
# Does NOT:
# - Modify Stage 0 data semantics
# - Handle visual output (that's CreatureStage2's job)
# - Expose internal state to player

var save_path := "user://creature.json"
var creature_data := {}

func _ready():
	load_creature()

# -------------------------------------------------------
# SAVE / LOAD — Extends Stage 0 format
# -------------------------------------------------------

func load_creature():
	if FileAccess.file_exists(save_path):
		var file = FileAccess.open(save_path, FileAccess.READ)
		creature_data = JSON.parse_string(file.get_as_text())

		# Ensure Stage 2 data exists (backward compatible)
		_ensure_stage2_data()
	else:
		creature_data = default_creature()
		save_creature()

func save_creature():
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(creature_data, "\t"))

func _ensure_stage2_data():
	# Add Stage 2 keys if they don't exist (preserves old saves)
	if not creature_data.has("stage2_preferences"):
		creature_data["stage2_preferences"] = {
			"stimulation": 0.5,
			"calm": 0.5,
			"rhythm": 0.5
		}

	if not creature_data.has("stage2_anticipation"):
		creature_data["stage2_anticipation"] = {
			"expected_interval": null,
			"last_interaction_time": null,
			"waiting_since": null,
			"restlessness": 0.0
		}

	if not creature_data.has("stage2_reaction_memory"):
		creature_data["stage2_reaction_memory"] = {
			"recent_stimulation": 0.0,
			"dampening_factor": 1.0,
			"last_reaction_strength": 1.0
		}

	if not creature_data.has("stage2_soft_needs"):
		creature_data["stage2_soft_needs"] = {
			"need_stimulation": 0.5,
			"need_calm": 0.5,
			"need_clarity": 0.5
		}

	if not creature_data.has("stage2_internal_state"):
		creature_data["stage2_internal_state"] = {
			"satiation": 0.5,
			"patience": 0.8,
			"last_preference_update": Time.get_ticks_msec()
		}


# -------------------------------------------------------
# PREFERENCE LEARNING — Creature learns what it "likes"
# -------------------------------------------------------

# Called after pattern analysis to reinforce preferences
# Preferences shift slowly based on experienced patterns + current emotion
func update_preferences(pattern_analysis: Dictionary):
	var prefs = creature_data["stage2_preferences"]
	var emotion = creature_data.get("emotion", "neutral")
	var traits = creature_data["traits"]

	# Weight influences based on current emotional state
	var learning_rate = 0.008  # Slow drift

	# Stimulation preference (likes burst patterns)
	if pattern_analysis.get("burst", false):
		var influence = learning_rate * (1.0 + traits["curiosity"] * 0.3)
		if emotion == "excited":
			influence *= 1.4  # Reinforce if excited during burst
		prefs["stimulation"] = lerp(prefs["stimulation"], 1.0, influence)
	else:
		# Slight decay when no burst
		prefs["stimulation"] = lerp(prefs["stimulation"], 0.5, learning_rate * 0.3)

	# Calm preference (likes slow, spaced patterns)
	if pattern_analysis.get("calm", false):
		var influence = learning_rate * (1.0 + traits["trust"] * 0.3)
		if emotion == "calm":
			influence *= 1.4
		prefs["calm"] = lerp(prefs["calm"], 1.0, influence)
	else:
		prefs["calm"] = lerp(prefs["calm"], 0.5, learning_rate * 0.3)

	# Rhythm preference (likes predictable patterns)
	if pattern_analysis.get("rhythm", false):
		var influence = learning_rate * (1.0 + traits["understanding"] * 0.3)
		if emotion == "focused":
			influence *= 1.4
		prefs["rhythm"] = lerp(prefs["rhythm"], 1.0, influence)
	else:
		prefs["rhythm"] = lerp(prefs["rhythm"], 0.5, learning_rate * 0.3)

	# Clamp all preferences
	prefs["stimulation"] = clamp(prefs["stimulation"], 0.0, 1.0)
	prefs["calm"] = clamp(prefs["calm"], 0.0, 1.0)
	prefs["rhythm"] = clamp(prefs["rhythm"], 0.0, 1.0)

	creature_data["stage2_preferences"] = prefs


# -------------------------------------------------------
# ANTICIPATION SYSTEM — Creature learns to expect timing
# -------------------------------------------------------

# Update expected interval based on recent tap log
func update_anticipation():
	var anticipation = creature_data["stage2_anticipation"]
	var tap_log = creature_data["tap_log"]

	# Learn expected interval from recent taps
	if tap_log.size() >= 5:
		var recent_intervals = []
		for i in range(max(0, tap_log.size() - 10), tap_log.size()):
			if tap_log[i]["interval"] != null:
				recent_intervals.append(tap_log[i]["interval"])

		if recent_intervals.size() >= 3:
			var sum := 0.0
			for interval in recent_intervals:
				sum += interval
			var avg_interval = sum / recent_intervals.size()

			# Slow learning of expectation
			if anticipation["expected_interval"] == null:
				anticipation["expected_interval"] = avg_interval
			else:
				anticipation["expected_interval"] = lerp(
					anticipation["expected_interval"],
					avg_interval,
					0.15  # Moderate learning rate
				)

	# Mark when last interaction occurred
	anticipation["last_interaction_time"] = Time.get_ticks_msec()
	creature_data["stage2_anticipation"] = anticipation


# Calculate restlessness when expected input doesn't arrive
# Called from _process in CreatureStage2
func calculate_restlessness(delta: float) -> float:
	var anticipation = creature_data["stage2_anticipation"]

	if anticipation["expected_interval"] == null:
		return 0.0  # Can't anticipate if no pattern learned

	if anticipation["last_interaction_time"] == null:
		return 0.0

	var time_since_last = Time.get_ticks_msec() - anticipation["last_interaction_time"]
	var expected = anticipation["expected_interval"]

	# Only become restless if significantly past expected time
	if time_since_last > expected * 1.3:
		var overshoot = (time_since_last - expected) / expected
		var restlessness = clamp(overshoot * 0.15, 0.0, 0.6)

		# Restlessness modified by soft needs
		var needs = creature_data["stage2_soft_needs"]
		if needs["need_stimulation"] > 0.6:
			restlessness *= 1.3  # More restless if craving stimulation
		if needs["need_calm"] > 0.6:
			restlessness *= 0.7  # Less restless if preferring calm

		anticipation["restlessness"] = restlessness
		creature_data["stage2_anticipation"] = anticipation
		return restlessness
	else:
		anticipation["restlessness"] = 0.0
		creature_data["stage2_anticipation"] = anticipation
		return 0.0


# -------------------------------------------------------
# REACTION DELAY CALCULATION
# -------------------------------------------------------

# Determines how long creature should pause before reacting
# Returns delay in seconds
func calculate_reaction_delay(pattern_analysis: Dictionary) -> float:
	var state = creature_data["stage2_internal_state"]
	var prefs = creature_data["stage2_preferences"]
	var emotion = creature_data.get("emotion", "neutral")
	var reaction_mem = creature_data["stage2_reaction_memory"]

	var base_delay = 0.05  # Minimum delay

	# Preference misalignment creates hesitation
	var alignment = calculate_preference_alignment(pattern_analysis)
	if alignment < 0.4:
		base_delay += 0.15  # Hesitate when pattern doesn't match preferences

	# Emotion influences delay
	match emotion:
		"excited":
			base_delay *= 0.6  # React faster when excited
		"calm":
			base_delay *= 1.8  # React slower when calm
		"focused":
			base_delay *= 1.2  # Slight delay, processing
		"confused":
			base_delay *= 1.5  # Hesitate when confused

	# Recent overstimulation creates longer delays
	if reaction_mem["recent_stimulation"] > 0.7:
		base_delay *= 1.6

	# Patience trait affects willingness to delay
	base_delay *= state["patience"]

	return clamp(base_delay, 0.02, 0.45)


# Determines strength/intensity of reaction (0.3 to 1.5)
func calculate_reaction_dampening(pattern_analysis: Dictionary) -> float:
	var reaction_mem = creature_data["stage2_reaction_memory"]
	var prefs = creature_data["stage2_preferences"]
	var needs = creature_data["stage2_soft_needs"]

	var strength = 1.0

	# Preference alignment boosts reaction
	var alignment = calculate_preference_alignment(pattern_analysis)
	if alignment > 0.7:
		strength *= 1.3  # Enthusiastic reaction to preferred pattern
	elif alignment < 0.3:
		strength *= 0.6  # Muted reaction to non-preferred pattern

	# Recent overstimulation dampens
	if reaction_mem["recent_stimulation"] > 0.6:
		strength *= 0.7

	# Soft needs influence
	if needs["need_stimulation"] > 0.7 and pattern_analysis.get("burst", false):
		strength *= 1.2  # Bigger reaction if craving matched

	if needs["need_calm"] > 0.7 and pattern_analysis.get("burst", false):
		strength *= 0.5  # Suppress reaction if craving calm but getting burst

	# Update dampening factor
	reaction_mem["dampening_factor"] = clamp(strength, 0.3, 1.5)
	reaction_mem["last_reaction_strength"] = strength
	creature_data["stage2_reaction_memory"] = reaction_mem

	return reaction_mem["dampening_factor"]


# Helper: How well does current pattern match preferences?
func calculate_preference_alignment(pattern_analysis: Dictionary) -> float:
	var prefs = creature_data["stage2_preferences"]
	var score = 0.0
	var count = 0

	if pattern_analysis.get("burst", false):
		score += prefs["stimulation"]
		count += 1

	if pattern_analysis.get("calm", false):
		score += prefs["calm"]
		count += 1

	if pattern_analysis.get("rhythm", false):
		score += prefs["rhythm"]
		count += 1

	return score / max(count, 1)


# -------------------------------------------------------
# SOFT NEEDS DRIFT — Autonomous internal state changes
# -------------------------------------------------------

# Called periodically (every few seconds) to drift needs
# Needs change based on time, recent patterns, and current satiation
func drift_soft_needs(delta: float):
	var needs = creature_data["stage2_soft_needs"]
	var state = creature_data["stage2_internal_state"]
	var reaction_mem = creature_data["stage2_reaction_memory"]

	var drift_rate = 0.002 * delta  # Very slow drift

	# Need for stimulation increases when understimulated
	if reaction_mem["recent_stimulation"] < 0.3:
		needs["need_stimulation"] += drift_rate * 2.0
	else:
		needs["need_stimulation"] -= drift_rate * 0.5

	# Need for calm increases when overstimulated
	if reaction_mem["recent_stimulation"] > 0.7:
		needs["need_calm"] += drift_rate * 2.0
	else:
		needs["need_calm"] -= drift_rate * 0.5

	# Need for clarity influenced by understanding trait
	var understanding = creature_data["traits"]["understanding"]
	if understanding > 0.5:
		needs["need_clarity"] += drift_rate * 1.5
	else:
		needs["need_clarity"] -= drift_rate * 0.3

	# Clamp all needs
	needs["need_stimulation"] = clamp(needs["need_stimulation"], 0.0, 1.0)
	needs["need_calm"] = clamp(needs["need_calm"], 0.0, 1.0)
	needs["need_clarity"] = clamp(needs["need_clarity"], 0.0, 1.0)

	creature_data["stage2_soft_needs"] = needs


# Decay recent stimulation over time (creature "forgets" intensity)
func decay_stimulation(delta: float):
	var reaction_mem = creature_data["stage2_reaction_memory"]
	reaction_mem["recent_stimulation"] = lerp(
		reaction_mem["recent_stimulation"],
		0.0,
		delta * 0.08  # Slow decay
	)
	creature_data["stage2_reaction_memory"] = reaction_mem


# Add stimulation from a tap (intensity depends on pattern)
func add_stimulation(pattern_analysis: Dictionary):
	var reaction_mem = creature_data["stage2_reaction_memory"]
	var intensity = 0.1  # Base

	if pattern_analysis.get("burst", false):
		intensity = 0.3
	elif pattern_analysis.get("calm", false):
		intensity = 0.05
	else:
		intensity = 0.15

	reaction_mem["recent_stimulation"] = clamp(
		reaction_mem["recent_stimulation"] + intensity,
		0.0,
		1.0
	)
	creature_data["stage2_reaction_memory"] = reaction_mem


# -------------------------------------------------------
# STAGE TRANSITION CHECK
# -------------------------------------------------------

# Check if ready to evolve to Stage 3 (future)
# Sets evolution flag when ready
func check_stage3_readiness() -> bool:
	var interactions = creature_data["interactions"]
	var traits = creature_data["traits"]
	var prefs = creature_data["stage2_preferences"]
	var needs = creature_data["stage2_soft_needs"]

	# Must have significant Stage 2 experience
	if interactions["taps"] < 400:
		return false

	# Traits must be well developed
	if traits["trust"] < 0.5:
		return false

	if traits["curiosity"] < 0.6:
		return false

	if traits["understanding"] < 0.3:
		return false

	# Preferences must have diverged from baseline (creature has opinions)
	var pref_divergence = abs(prefs["stimulation"] - 0.5) + abs(prefs["calm"] - 0.5) + abs(prefs["rhythm"] - 0.5)
	if pref_divergence < 0.4:
		return false

	# Soft needs should be actively varying
	var needs_variance = abs(needs["need_stimulation"] - 0.5) + abs(needs["need_calm"] - 0.5) + abs(needs["need_clarity"] - 0.5)
	if needs_variance < 0.3:
		return false

	# Set flag and persist
	creature_data["evolution_flags"]["ready_for_stage_3"] = true
	save_creature()
	return true


# -------------------------------------------------------
# DEFAULT CREATURE — Stage 2 included
# -------------------------------------------------------

func default_creature():
	return {
		"version": 1,
		"stage": 2,  # Start at Stage 2

		"traits": {
			"trust": 0.1,
			"curiosity": 0.5,
			"understanding": 0.01
		},

		"interactions": {
			"taps": 0,
			"time_alive": 0.0
		},

		"tap_log": [],

		"evolution_flags": {
			"ready_for_stage_1": false,
			"ready_for_stage_2": false,
			"ready_for_stage_3": false
		},

		"tap_stats": {
			"avg_interval": null,
			"variance": null
		},

		"pattern_counts": {
			"burst": 0,
			"calm": 0,
			"rhythm": 0
		},

		"emotion": "neutral",
		"emotion_history": [],

		# Stage 2 additions
		"stage2_preferences": {
			"stimulation": 0.5,
			"calm": 0.5,
			"rhythm": 0.5
		},

		"stage2_anticipation": {
			"expected_interval": null,
			"last_interaction_time": null,
			"waiting_since": null,
			"restlessness": 0.0
		},

		"stage2_reaction_memory": {
			"recent_stimulation": 0.0,
			"dampening_factor": 1.0,
			"last_reaction_strength": 1.0
		},

		"stage2_soft_needs": {
			"need_stimulation": 0.5,
			"need_calm": 0.5,
			"need_clarity": 0.5
		},

		"stage2_internal_state": {
			"satiation": 0.5,
			"patience": 0.8,
			"last_preference_update": 0
		}
	}
