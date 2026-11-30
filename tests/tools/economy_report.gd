extends SceneTree

## Simulador simples de economia [PROPOSTA]: ganho por corrida, custo das cartas e corridas por pacote.
## Premissas: taxa de vitória de 55% e 2 cartas gastas por corrida.
## Executar com: godot --headless --path . --script res://tests/tools/economy_report.gd

const WIN_RATE: float = 0.55
const CARDS_PER_RACE: float = 2.0


func _initialize() -> void:
	var catalog := ContentCatalog.new()
	catalog.load_all()

	var card_cost: float = INF
	for pack: PackData in catalog.packs_list:
		if pack.pack_kind == PackData.PackKind.CARDS:
			card_cost = minf(card_cost, float(pack.price) / float(pack.items_count))
	print("CUSTO por carta (pacote mais barato): %.1f" % card_cost)

	var net_by_class: Dictionary = {}
	for car_class: String in ["C", "B", "A", "S"]:
		var total: float = 0.0
		var count: int = 0
		for rival: RivalData in catalog.rivals_list:
			if rival.is_championship or rival.max_class != car_class:
				continue
			total += WIN_RATE * rival.win_reward + (1.0 - WIN_RATE) * rival.participation_reward
			count += 1
		if count == 0:
			continue
		var gross: float = total / count
		net_by_class[car_class] = gross - CARDS_PER_RACE * card_cost
		print("CLASSE %s rivais=%d ganho_medio=%.0f liquido=%.0f" % [car_class, count, gross, net_by_class[car_class]])

	var money_loop: bool = false
	for pack: PackData in catalog.packs_list:
		var cells: PackedStringArray = []
		for car_class: String in net_by_class.keys():
			var net: float = net_by_class[car_class]
			cells.append("%s=%s" % [car_class, "%.1f" % (pack.price / net) if net > 0.0 else "nunca"])
		var resale: float = _best_resale(pack)
		money_loop = money_loop or resale >= float(pack.price)
		print("PACOTE %s preco=%d revenda_esperada=%.0f corridas: %s" % [pack.id, pack.price, resale, " ".join(cells)])
	print("RESULTADO: %s" % ("ALERTA: revender paga o pacote" if money_loop else "nenhum pacote se paga só revendendo"))
	quit(1 if money_loop else 0)


## Teto de revenda: supõe que toda miniatura do pacote é duplicata.
func _best_resale(pack: PackData) -> float:
	var total_weight: float = 0.0
	var value: float = 0.0
	var prices: Dictionary = {"comum": 15.0, "incomum": 25.0, "raro": 45.0, "epico": 80.0, "lendario": 150.0}
	for key: Variant in pack.rarity_weights.keys():
		var weight: float = maxf(float(pack.rarity_weights[key]), 0.0)
		total_weight += weight
		value += weight * float(prices.get(str(key), 0.0))
	return 0.0 if total_weight <= 0.0 else value / total_weight * pack.get_car_count()
