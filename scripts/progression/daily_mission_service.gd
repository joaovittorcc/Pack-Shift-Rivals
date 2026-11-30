extends RefCounted

const MISSION_COUNT: int = 3

# [PROPOSTA] Metas e prêmios iniciais das missões diárias.
const MISSIONS: Array[Dictionary] = [
	{"id": "race", "title": "Conclua 2 corridas", "event": "races", "target": 2, "reward": 45},
	{"id": "win", "title": "Vença 1 corrida", "event": "wins", "target": 1, "reward": 50},
	{"id": "duels", "title": "Conclua 1 duelo", "event": "duels", "target": 1, "reward": 30},
	{"id": "rookie", "title": "Conclua 2 duelos de classe C", "event": "class_c_duels", "target": 2, "reward": 55},
	{"id": "cards", "title": "Use 3 cartas em corridas", "event": "cards_spent", "target": 3, "reward": 40},
	{"id": "pack", "title": "Compre 1 pacote", "event": "packs", "target": 1, "reward": 35},
]


static func get_missions(profile: PlayerProfile) -> Array[Dictionary]:
	var missions: Array[Dictionary] = []
	var progress: Dictionary = _get_progress(profile)
	for definition: Dictionary in _get_selection(profile.game_day):
		var mission: Dictionary = definition.duplicate()
		mission["progress"] = int(progress.get(mission["id"], 0))
		mission["completed"] = mission["progress"] >= mission["target"]
		missions.append(mission)
	return missions


## Retorna as metas recém-concluídas para pagamento junto com a ação que as concluiu.
static func record_progress(profile: PlayerProfile, events: Dictionary) -> Array[Dictionary]:
	var progress: Dictionary = _get_progress(profile)
	var completed: Array[Dictionary] = []
	for definition: Dictionary in _get_selection(profile.game_day):
		var id: String = definition["id"]
		var amount: int = int(events.get(definition["event"], 0))
		var current: int = int(progress.get(id, 0))
		var target: int = int(definition["target"])
		if amount <= 0 or current >= target:
			continue
		progress[id] = mini(current + amount, target)
		if progress[id] == target:
			completed.append(definition.duplicate())
	profile.mission_state = {"day": profile.game_day, "progress": progress}
	return completed


static func reset_for_day(profile: PlayerProfile) -> void:
	profile.mission_state = {"day": profile.game_day, "progress": {}}


static func _get_progress(profile: PlayerProfile) -> Dictionary:
	if int(profile.mission_state.get("day", 0)) == profile.game_day:
		var progress: Variant = profile.mission_state.get("progress")
		if progress is Dictionary:
			return progress as Dictionary
	return {}


static func _get_selection(day: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = day
	var choices: Array[Dictionary] = MISSIONS.duplicate()
	var selected: Array[Dictionary] = []
	for i: int in range(MISSION_COUNT):
		var index: int = rng.randi_range(0, choices.size() - 1)
		selected.append(choices[index])
		choices.remove_at(index)
	return selected
