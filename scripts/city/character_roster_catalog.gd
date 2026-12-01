class_name CharacterRosterCatalog
extends RefCounted

## Catálogo central dos 23 personagens 3D animados (UAL1_Standard + SkeletonProfileHumanoid).
## Organizado conforme classificação narrativa do criador para staging/sandbox e futura alocação.

const CHAR_DIR: String = "res://assets/models/npcs/characters/"

const GROUP_COLORS: Dictionary = {
	"vilao": Color(0.95, 0.28, 0.30, 1.0),
	"rival_amigo": Color(0.28, 0.85, 0.55, 1.0),
	"rival_inimigo": Color(1.0, 0.58, 0.22, 1.0),
	"cole": Color(0.96, 0.86, 0.24, 1.0),
	"equipe": Color(0.36, 0.72, 1.0, 1.0),
}

const PREVIEW_ANIMATIONS: Array[Dictionary] = [
	{"key": "1", "anim": "Idle", "label": "Idle"},
	{"key": "2", "anim": "Idle_Talking", "label": "Conversando"},
	{"key": "3", "anim": "Walk", "label": "Andando"},
	{"key": "4", "anim": "Walk_Formal", "label": "Formal"},
	{"key": "5", "anim": "Jog_Fwd", "label": "Corrida"},
	{"key": "6", "anim": "Sitting_Idle", "label": "Sentado"},
	{"key": "7", "anim": "Sitting_Talking", "label": "Sent. Falando"},
	{"key": "8", "anim": "Interact", "label": "Interagir"},
	{"key": "9", "anim": "Dance", "label": "Dançando"},
	{"key": "0", "anim": "Fixing_Kneeling", "label": "Mecânica"},
]


static func get_all() -> Array[Dictionary]:
	return [
		# --- VILÕES (4) ---
		_entry("ethan", "Ethan Graves", "vilao", "Vilão (Chefe)", 1.85),
		_entry("noah", "Noah Walker", "vilao", "Vilão", 1.79),
		_entry("roxy", "Roxy Blake", "vilao", "Vilã", 1.73),
		_entry("andre", "Andre Cole", "vilao", "Vilão", 1.84),

		# --- RIVAIS AMIGOS (8) ---
		_entry("ayana", "Ayana Brooks", "rival_amigo", "Rival Amiga · Casal c/ Dante", 1.70),
		_entry("mika", "Mika Sakamoto", "rival_amigo", "Rival Amiga", 1.62),
		_entry("kiara", "Kiara Vance", "rival_amigo", "Rival Amiga", 1.72),
		_entry("marcus_reed", "Marcus Reed", "rival_amigo", "Rival Amigo", 1.83),
		_entry("haruki", "Haruki Nakamura", "rival_amigo", "Rival Amigo · Casal c/ Yuki", 1.74),
		_entry("yuki", "Yuki Tanaka", "rival_amigo", "Rival Amiga · Casal c/ Haruki", 1.70),
		_entry("hana", "Hana Mori", "rival_amigo", "Rival Amiga", 1.60),
		_entry("jade", "Jade Parker", "rival_amigo", "Rival Amiga", 1.71),

		# --- RIVAIS INIMIGOS (7) ---
		_entry("dante", "Dante Rocha", "rival_inimigo", "Rival Inimigo · Casal c/ Ayana", 1.82),
		_entry("tyler", "Tyler Frost", "rival_inimigo", "Rival Inimigo", 1.77),
		_entry("ruby", "Ruby Sinclair", "rival_inimigo", "Rival Inimiga", 1.79),
		_entry("jay", "Jay Rivera", "rival_inimigo", "Rival Inimigo", 1.76),
		_entry("aisha", "Aisha Karim", "rival_inimigo", "Rival Inimiga", 1.70),
		_entry("juno", "Juno Kim", "rival_inimigo", "Rival Inimigo", 1.73),
		_entry("leo", "Leo Vega", "rival_inimigo", "Rival Inimigo", 1.76),

		# --- COLE (1) ---
		_entry("cole_bennett", "Cole Bennett", "cole", "Rival (Falastrão)", 1.78),

		# --- EQUIPE & LOJAS (3) ---
		_entry("treinador", "Treinador", "equipe", "Treinador", 1.78),
		_entry("vendedor_loja_1", "Vendedor da Loja 1", "equipe", "Loja 1", 1.76),
		_entry("geisla", "Geisla", "equipe", "Vendedora Loja 2", 1.69),
	]


static func _entry(
	cid: String,
	display_name: String,
	group: String,
	subtitle: String,
	height_m: float
) -> Dictionary:
	return {
		"id": cid,
		"display_name": display_name,
		"group": group,
		"subtitle": subtitle,
		"height_m": height_m,
		"scene_path": "%s%s.tscn" % [CHAR_DIR, cid],
		"color": GROUP_COLORS.get(group, Color.WHITE),
	}


static func get_by_group(group: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in get_all():
		if String(item["group"]) == group:
			result.append(item)
	return result
