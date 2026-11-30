extends RefCounted

const SLOT_CLASSES: Array[String] = ["B", "A", "S"]


static func get_active_rivals(catalog: ContentCatalog, profile: PlayerProfile) -> Array[RivalData]:
	var active: Array[RivalData] = []
	for slot_class: String in SLOT_CLASSES:
		var roster: Array[RivalData] = _get_roster(catalog, slot_class)
		if not roster.is_empty():
			active.append(roster[_active_index(roster, profile, slot_class)])
	return active


static func apply_race_result(catalog: ContentCatalog, profile: PlayerProfile, rival: RivalData, player_won: bool) -> void:
	if not player_won or rival.roster_pool != RivalData.PLAZA_POOL:
		return
	var slot_class: String = rival.max_class
	var roster: Array[RivalData] = _get_roster(catalog, slot_class)
	if roster.size() < 2:
		return
	var current: int = _active_index(roster, profile, slot_class)
	if roster[current].id == rival.id:
		profile.praca_state[slot_class] = roster[(current + 1) % roster.size()].id


static func _get_roster(catalog: ContentCatalog, slot_class: String) -> Array[RivalData]:
	var roster: Array[RivalData] = []
	for rival: RivalData in catalog.rivals_list:
		if rival.roster_pool == RivalData.PLAZA_POOL and rival.max_class == slot_class:
			roster.append(rival)
	return roster


static func _active_index(roster: Array[RivalData], profile: PlayerProfile, slot_class: String) -> int:
	# A ordem do catálogo é o ciclo. O save guarda o ID atual para suportar saves sem esse campo.
	var active_id: String = str(profile.praca_state.get(slot_class, ""))
	for i: int in range(roster.size()):
		if roster[i].id == active_id:
			return i
	return 0
