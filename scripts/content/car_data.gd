class_name CarData
extends Resource

## Dados mínimos de um carrinho para simulação e apresentação (M1).
## Valores iniciais são [PROPOSTA] para validação do protótipo greybox.

@export var id: String = ""
@export var display_name: String = ""
@export var car_class: String = "B"
@export var rarity: String = "comum"

## Atributos de 0 a 100 (provisórios para M1).
@export_range(1.0, 100.0, 1.0) var max_speed: float = 70.0
@export_range(1.0, 100.0, 1.0) var acceleration: float = 65.0
@export_range(1.0, 100.0, 1.0) var handling: float = 70.0

## Cor placeholder usada na cena greybox.
@export var body_color: Color = Color(0.2, 0.6, 1.0, 1.0)
