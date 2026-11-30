extends RefCounted

const STATE_KEY: String = "bar"
const TABLE_COUNT: int = 3


static func get_active_rivals(catalog: ContentCatalog, profile: PlayerProfile) -> Array[RivalData]:
	var roster: Array[RivalData] = catalog.get_bar_rivals()
	var active: Array[RivalData] = []
	var start: int = _start_index(roster, profile)
	for slot: int in range(mini(TABLE_COUNT, roster.size())):
		active.append(roster[(start + slot) % roster.size()])
	return active


static func apply_race_result(catalog: ContentCatalog, profile: PlayerProfile, rival: RivalData) -> void:
	if rival.location_tag != RivalData.BAR_LOCATION:
		return
	var roster: Array[RivalData] = catalog.get_bar_rivals()
	if roster.size() <= TABLE_COUNT:
		return
	var start: int = _start_index(roster, profile)
	for slot: int in range(TABLE_COUNT):
		if roster[(start + slot) % roster.size()].id == rival.id:
			profile.praca_state[STATE_KEY] = roster[(start + 1) % roster.size()].id
			return


static func _start_index(roster: Array[RivalData], profile: PlayerProfile) -> int:
	var first_id: String = str(profile.praca_state.get(STATE_KEY, ""))
	for i: int in range(roster.size()):
		if roster[i].id == first_id:
			return i
	return 0
