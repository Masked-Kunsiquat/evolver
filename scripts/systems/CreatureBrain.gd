extends Node

var save_path := "user://creature.json"
var creature_data := {}

func _ready():
	load_creature()

# -------------------------------------------------------
# SAVE / LOAD
# -------------------------------------------------------

func load_creature():
	if FileAccess.file_exists(save_path):
		var file = FileAccess.open(save_path, FileAccess.READ)
		creature_data = JSON.parse_string(file.get_as_text())
	else:
		creature_data = default_creature()
		save_creature()

func save_creature():
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(creature_data))


# -------------------------------------------------------
# TAP MEMORY & BASELINE LEARNING
# -------------------------------------------------------

func update_tap_stats(intervals: Array):
	if intervals.size() < 5:
		return

	# --- Short-term raw average ---
	var total := 0.0
	for i in intervals:
		total += i
	var avg = total / intervals.size()

	# --- Raw variance ---
	var var_sum := 0.0
	for i in intervals:
		var_sum += pow(i - avg, 2)
	var variance = var_sum / intervals.size()

	# --- Normalize variance ---
	var norm_variance = variance / max(avg, 1)

	var stats = creature_data["tap_stats"]

	# Long-term rolling averages (slow adaptation)
	if stats["avg_interval"] == null:
		stats["avg_interval"] = avg
	else:
		stats["avg_interval"] = lerp(stats["avg_interval"], avg, 0.03)

	if stats["variance"] == null:
		stats["variance"] = norm_variance
	else:
		stats["variance"] = lerp(stats["variance"], norm_variance, 0.03)


# -------------------------------------------------------
# EMOTION SYSTEM
# -------------------------------------------------------

func set_emotion(new_emotion: String) -> void:
	creature_data["emotion"] = new_emotion

	if not creature_data.has("emotion_history"):
		creature_data["emotion_history"] = []

	# Only store changes, not repeats
	if creature_data["emotion_history"].is_empty() or creature_data["emotion_history"].back() != new_emotion:
		creature_data["emotion_history"].append(new_emotion)

	save_creature()

func get_emotion() -> String:
	return creature_data.get("emotion", "neutral")


# -------------------------------------------------------
# EVOLUTION LOGIC — WHEN DOES STAGE 0 END?
# -------------------------------------------------------

func check_stage0_evolution() -> bool:
	var interactions = creature_data["interactions"]
	var traits = creature_data["traits"]
	var counts = creature_data["pattern_counts"]
	var history = creature_data.get("emotion_history", [])

	# Requirement 1: Enough tapping to learn
	if interactions["taps"] < 150:
		return false

	# Requirement 2: Traits matured
	if traits["trust"] < 0.25:
		return false
	if traits["curiosity"] < 0.35:
		return false
	if traits["understanding"] < 0.10:
		return false

	# Requirement 3: Emotion diversity
	if history.size() < 3:
		return false

	# Requirement 4: Pattern mastery
	if counts["burst"] < 1:
		return false
	if counts["calm"] < 1:
		return false
	if counts["rhythm"] < 1:
		return false

	return true


# -------------------------------------------------------
# DEFAULT CREATURE STATE
# -------------------------------------------------------

func default_creature():
	return {
		"version": 1,
		"stage": 0,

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
		"emotion_history": []
	}
