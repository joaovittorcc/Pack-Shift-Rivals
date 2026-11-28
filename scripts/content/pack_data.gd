class_name PackData
extends Resource

## Definição de pacote comprável na loja (miniaturas ou cartas).
## Valores de preço e pesos de raridade são [PROPOSTA M2] sujeitos a playtest.

enum PackKind {
	CARS,
	CARDS,
}

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var pack_kind: PackKind = PackKind.CARS
@export_range(10, 10000, 5) var price: int = 100
@export_range(1, 10, 1) var items_count: int = 1

## Pesos transparentes por raridade (ex.: {"comum": 60, "incomum": 28, "raro": 10, "epico": 2}).
@export var rarity_weights: Dictionary = {
	"comum": 60,
	"incomum": 28,
	"raro": 10,
	"epico": 2,
}
@export var accent_color: Color = Color(0.25, 0.72, 1.0, 1.0)


func get_rarity_probabilities_text() -> String:
	var total: float = 0.0
	for key: Variant in rarity_weights.keys():
		total += float(rarity_weights[key])
	if total <= 0.0:
		return ""
	var parts: Array[String] = []
	for key: Variant in rarity_weights.keys():
		var pct: float = (float(rarity_weights[key]) / total) * 100.0
		parts.append("%s %.0f%%" % [str(key).capitalize(), pct])
	return " · ".join(parts)
