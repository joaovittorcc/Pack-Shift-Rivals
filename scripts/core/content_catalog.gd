class_name ContentCatalog
extends RefCounted

## Catálogo centralizado de conteúdo do jogo (carros, cartas, pistas, pacotes e rivais).

const CAR_PATHS: Array[String] = [
	"res://data/cars/car_breeze_c1.tres",
	"res://data/cars/car_vento_gt.tres",
	"res://data/cars/car_apex_rs.tres",
	"res://data/cars/car_kuro_s2.tres",
	"res://data/cars/car_sirocco_gt.tres",
	"res://data/cars/car_solaris_v8.tres",
]

const CARD_PATHS: Array[String] = [
	"res://data/cards/card_turbo.tres",
	"res://data/cards/card_missile.tres",
	"res://data/cards/card_freeze.tres",
	"res://data/cards/card_shield.tres",
	"res://data/cards/card_recovery.tres",
]

const TRACK_PATHS: Array[String] = [
	"res://data/tracks/track_oval_greybox.tres",
	"res://data/tracks/track_port_highway.tres",
	"res://data/tracks/track_plaza_technical.tres",
]

const PACK_PATHS: Array[String] = [
	"res://data/packs/pack_cars_basic.tres",
	"res://data/packs/pack_cards_basic.tres",
]

const RIVAL_PATHS: Array[String] = [
	"res://data/challenges/rival_corner_01.tres",
	"res://data/challenges/rival_port_02.tres",
	"res://data/challenges/rival_tech_03.tres",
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
	"epico": Color(0.98, 0.78, 0.22, 1.0),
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


func get_pack(pack_id: String) -> PackData:
	return packs_by_id.get(pack_id, null) as PackData


func get_rival(rival_id: String) -> RivalData:
	return rivals_by_id.get(rival_id, null) as RivalData


func get_cars_by_rarity(rarity: String) -> Array[CarData]:
	var result: Array[CarData] = []
	for car: CarData in cars_list:
		if car.rarity == rarity:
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
