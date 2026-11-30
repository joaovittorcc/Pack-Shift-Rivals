class_name CarData
extends Resource

## Dados de uma miniatura/carro (M1–M5).
## Raridade é independente de desempenho (um raro classe C existe sem precisar ser mais rápido que um comum classe A).

enum BodyStyle {
	COMPACT,
	SPORT_COUPE,
	RALLY_HATCH,
	SUPERCAR,
	HYPERCAR,
}

@export var id: String = ""
@export var display_name: String = ""
@export var lore_tagline: String = ""
@export var car_class: String = "B"
@export var rarity: String = "comum"
## Variante "+": raridade com pintura especial. Mesmos atributos e mesmas provas da classe base.
@export var is_plus: bool = false
@export var body_style: BodyStyle = BodyStyle.SPORT_COUPE

@export_range(1.0, 100.0, 1.0) var max_speed: float = 70.0
@export_range(1.0, 100.0, 1.0) var acceleration: float = 65.0
@export_range(1.0, 100.0, 1.0) var handling: float = 70.0

@export var body_color: Color = Color(0.2, 0.6, 1.0, 1.0)
@export var trim_color: Color = Color(0.95, 0.95, 0.98, 1.0)
## Opcional: caminho para um modelo .glb ou .tscn customizado (vazio usa o .glb padrão do BodyStyle).
@export var custom_model_path: String = ""


func get_class_label() -> String:
	return car_class + ("+" if is_plus else "")
