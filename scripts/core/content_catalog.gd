class_name ContentCatalog
extends RefCounted

## Catálogo centralizado de carros, cartas, pistas, pacotes e desafios.

const CAR_PATHS: Array[String] = [
	"res://data/cars/car_breeze_c1.tres",
	"res://data/cars/car_pebble_rally.tres",
	"res://data/cars/car_kitsune_kei.tres",
	"res://data/cars/car_vento_gt.tres",
	"res://data/cars/car_apex_rs.tres",
	"res://data/cars/car_kuro_s2.tres",
	"res://data/cars/car_sirocco_gt.tres",
	"res://data/cars/car_solaris_v8.tres",
	"res://data/cars/car_tempesta_strada.tres",
	"res://data/cars/car_valkyrie_aero.tres",
	"res://data/cars/car_aether_hyper.tres",
	"res://data/cars/car_nova_specter.tres",
	"res://data/cars/car_zenith_flux.tres",
	"res://data/cars/car_nacre_vector.tres",
	"res://data/cars/car_umbra_phase.tres",
	"res://data/cars/car_quasar_spindle.tres",
	"res://data/cars/car_breeze_c1_plus.tres",
	"res://data/cars/car_apex_rs_plus.tres",
	"res://data/cars/car_valkyrie_aero_plus.tres",
	"res://data/cars/car_zenith_flux_plus.tres",
]

const CARD_PATHS: Array[String] = [
	"res://data/cards/card_turbo.tres",
	"res://data/cards/card_missile.tres",
	"res://data/cards/card_freeze.tres",
	"res://data/cards/card_shield.tres",
	"res://data/cards/card_recovery.tres",
	"res://data/cards/card_final_surge.tres",
]

const TRACK_PATHS: Array[String] = [
	"res://data/tracks/track_oval_greybox.tres",
	"res://data/tracks/track_port_highway.tres",
	"res://data/tracks/track_plaza_technical.tres",
	"res://data/tracks/track_championship_arena.tres",
]

const PACK_PATHS: Array[String] = [
	"res://data/packs/pack_cars_basic.tres",
	"res://data/packs/pack_cards_basic.tres",
	"res://data/packs/pack_cars_turbo.tres",
	"res://data/packs/pack_cards_pro.tres",
	"res://data/packs/pack_collector_special.tres",
	"res://data/packs/pack_cars_trio.tres",
	"res://data/packs/pack_mixed_basic.tres",
]

const RIVAL_PATHS: Array[String] = [
	"res://data/challenges/rival_corner_01.tres",
	"res://data/challenges/rival_cafe_class_c.tres",
	"res://data/challenges/rival_port_02.tres",
	"res://data/challenges/rival_tech_03.tres",
	"res://data/challenges/rival_plaza_b_ivo.tres",
	"res://data/challenges/rival_plaza_b_lia.tres",
	"res://data/challenges/rival_plaza_a_nina.tres",
	"res://data/challenges/rival_plaza_a_bento.tres",
	"res://data/challenges/rival_plaza_a_iris.tres",
	"res://data/challenges/rival_plaza_a_caetano.tres",
	"res://data/challenges/rival_plaza_s_yara.tres",
	"res://data/challenges/rival_plaza_s_tomas.tres",
	"res://data/challenges/rival_plaza_s_maia.tres",
	"res://data/challenges/rival_plaza_s_luiz.tres",
	"res://data/challenges/rival_bar_class_c.tres",
	"res://data/challenges/rival_bar_class_b.tres",
	"res://data/challenges/rival_bar_class_a.tres",
	"res://data/challenges/rival_bar_class_s.tres",
	"res://data/challenges/championship_plaza_b.tres",
	"res://data/challenges/championship_plaza_a.tres",
	"res://data/challenges/championship_plaza_s.tres",
]

const CLASS_ORDER: Dictionary = {
	"C": 1,
	"B": 2,
	"A": 3,
	"S": 4,
}

const RARITY_COLORS: Dictionary = {
	"comum": Color(0.75, 0.78, 0.84, 1.0),
	"incomum": Color(0.32, 0.86, 0.48, 1.0),
	"raro": Color(0.35, 0.68, 1.0, 1.0),
	"epico": Color(0.98, 0.74, 0.22, 1.0),
	"lendario": Color(1.0, 0.52, 0.96, 1.0),
}

var cars_by_id: Dictionary = {}
var cards_by_id: Dictionary = {}
var tracks_by_id: Dictionary = {}
var packs_by_id: Dictionary = {}
var rivals_by_id: Dictionary = {}

var cars_list: Array[CarData] = []
var cards_list: Array[CardData] = []
var packs_list: Array[PackData] = []
var rivals_list: Array[RivalData] = []


func load_all() -> void:
	cars_by_id.clear()
	cards_by_id.clear()
	tracks_by_id.clear()
	packs_by_id.clear()
	rivals_by_id.clear()
	cars_list.clear()
	cards_list.clear()
	packs_list.clear()
	rivals_list.clear()

	for p: String in CAR_PATHS:
		var car := load(p) as CarData
		if car != null:
			cars_by_id[car.id] = car
			cars_list.append(car)

	for p: String in CARD_PATHS:
		var card := load(p) as CardData
		if card != null:
			cards_by_id[card.id] = card
			cards_list.append(card)

	for p: String in TRACK_PATHS:
		var track := load(p) as TrackData
		if track != null:
			tracks_by_id[track.id] = track

	for p: String in PACK_PATHS:
		var pack := load(p) as PackData
		if pack != null:
			packs_by_id[pack.id] = pack
			packs_list.append(pack)

	for p: String in RIVAL_PATHS:
		var rival := load(p) as RivalData
		if rival != null:
			rivals_by_id[rival.id] = rival
			rivals_list.append(rival)


func get_car(car_id: String) -> CarData:
	return cars_by_id.get(car_id, null) as CarData


func get_card(card_id: String) -> CardData:
	return cards_by_id.get(card_id, null) as CardData


func get_track(track_id: String) -> TrackData:
	return tracks_by_id.get(track_id, null) as TrackData


func get_duel_tracks() -> Array[TrackData]:
	var tracks: Array[TrackData] = []
	for track: TrackData in tracks_by_id.values():
		if track.layout_shape != TrackData.LayoutShape.CHAMPIONSHIP_ARENA:
			tracks.append(track)
	return tracks


func get_pack(pack_id: String) -> PackData:
	return packs_by_id.get(pack_id, null) as PackData


func get_rival(rival_id: String) -> RivalData:
	return rivals_by_id.get(rival_id, null) as RivalData


func get_packs_for_shop(shop_id: String) -> Array[PackData]:
	var result: Array[PackData] = []
	for pack: PackData in packs_list:
		if pack.shop_id == shop_id:
			result.append(pack)
	return result


func get_bar_rivals() -> Array[RivalData]:
	var result: Array[RivalData] = []
	for rival: RivalData in rivals_list:
		if rival.location_tag == RivalData.BAR_LOCATION:
			result.append(rival)
	return result


func get_championships() -> Array[RivalData]:
	var result: Array[RivalData] = []
	for rival: RivalData in rivals_list:
		if rival.is_championship:
			result.append(rival)
	return result


func get_cars_by_rarity_and_classes(rarity: String, allowed_classes: Array[String]) -> Array[CarData]:
	var result: Array[CarData] = []
	for car: CarData in cars_list:
		if car.rarity != rarity:
			continue
		if not allowed_classes.is_empty() and not allowed_classes.has(car.car_class):
			continue
		result.append(car)
	return result


func get_cars_by_classes(allowed_classes: Array[String]) -> Array[CarData]:
	if allowed_classes.is_empty():
		return cars_list.duplicate()
	var result: Array[CarData] = []
	for car: CarData in cars_list:
		if allowed_classes.has(car.car_class):
			result.append(car)
	return result


func get_cards_by_rarity(rarity: String) -> Array[CardData]:
	var result: Array[CardData] = []
	for card: CardData in cards_list:
		if card.rarity == rarity:
			result.append(card)
	return result


static func is_class_allowed(item_class: String, max_class: String) -> bool:
	var item_rank: int = CLASS_ORDER.get(item_class.to_upper(), 99)
	var max_rank: int = CLASS_ORDER.get(max_class.to_upper(), 99)
	return item_rank <= max_rank


static func get_rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity.to_lower(), Color.WHITE)
