class_name RivalData
extends Resource

## Ficha de um NPC desafiante ou evento de Campeonato (1v1 ou 8 carrinhos).

const PLAZA_POOL: String = "praca"
const BAR_LOCATION: String = "Bar Rota 88"


enum BotPersonality {
	BALANCED,
	AGGRESSIVE,
	DEFENSIVE,
	OPPORTUNIST,
}

@export var id: String = ""
@export var display_name: String = ""
@export var title_tagline: String = ""
@export var location_tag: String = "Esquina"
@export var roster_pool: String = ""
@export var max_class: String = "B"
@export var track_id: String = "track_oval_greybox"
@export var is_championship: bool = false
@export var personality: BotPersonality = BotPersonality.BALANCED

@export var car_id: String = "car_apex_rs"
@export var card_ids: Array[String] = ["card_turbo", "card_missile", "card_freeze"]
@export var card_stocks: Array[int] = [2, 1, 1]

## Para campeonatos de 8 carrinhos: os 7 adversários (car_ids e nomes).
@export var championship_car_ids: Array[String] = []
@export var championship_bot_names: Array[String] = []

@export_range(10, 5000, 5) var win_reward: int = 120
@export_range(0, 1000, 5) var participation_reward: int = 35
@export var accent_color: Color = Color(0.95, 0.35, 0.25, 1.0)


func get_personality_label() -> String:
	match personality:
		BotPersonality.AGGRESSIVE:
			return "Agressivo"
		BotPersonality.DEFENSIVE:
			return "Defensivo"
		BotPersonality.OPPORTUNIST:
			return "Oportunista"
		_:
			return "Equilibrado"
