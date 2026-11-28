class_name RivalData
extends Resource

## Ficha de um NPC desafiante e regras do desafio (M2).

@export var id: String = ""
@export var display_name: String = ""
@export var title_tagline: String = ""
@export var max_class: String = "B"
@export var track_id: String = "track_oval_greybox"
@export var car_id: String = "car_apex_rs"
@export var card_ids: Array[String] = ["card_turbo", "card_missile", "card_freeze"]
@export var card_stocks: Array[int] = [2, 1, 1]
@export_range(10, 5000, 5) var win_reward: int = 120
@export_range(0, 1000, 5) var participation_reward: int = 35
@export var accent_color: Color = Color(0.95, 0.35, 0.25, 1.0)
