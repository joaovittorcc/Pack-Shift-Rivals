class_name PackData
extends Resource

## Definição de pacote comprável em uma das lojas da cidade (M2–M5).

enum PackKind {
	CARS,
	CARDS,
}

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var shop_id: String = "shop_minibox"
@export var pack_kind: PackKind = PackKind.CARS
@export_range(10, 10000, 5) var price: int = 100
@export_range(1, 10, 1) var items_count: int = 1
## Classes permitidas no pool (vazio = todas as classes do catálogo).
@export var allowed_classes: Array[String] = []

@export var rarity_weights: Dictionary = {
	"comum": 55,
	"incomum": 28,
	"raro": 13,
	"epico": 4,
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
		if pct > 0.0:
			parts.append("%s %.0f%%" % [str(key).capitalize(), pct])
	return " · ".join(parts)
