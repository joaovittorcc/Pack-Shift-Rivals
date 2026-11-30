extends SceneTree

## Ferramenta de balanceamento: tempo de cada carro sozinho, sem cartas, em cada pista.
## Executar com: godot --headless --path . --script res://tests/tools/class_balance.gd

const MAX_TICKS: int = 60 * 600


func _initialize() -> void:
	var catalog := ContentCatalog.new()
	catalog.load_all()
	var track_ids: Array = catalog.tracks_by_id.keys()
	track_ids.sort()

	var by_class: Dictionary = {}
	for car: CarData in catalog.cars_list:
		var total: float = 0.0
		var cells: PackedStringArray = []
		for track_id: String in track_ids:
			var seconds: float = solo_time(catalog.get_track(track_id), car)
			total += seconds
			cells.append("%s=%.2f" % [track_id.trim_prefix("track_"), seconds])
		if not by_class.has(car.car_class):
			by_class[car.car_class] = []
		by_class[car.car_class].append({"id": car.id, "total": total, "plus": car.is_plus})
		print("CAR %s %-4s total=%.2f | %s" % [car.id, car.get_class_label(), total, " ".join(cells)])

	var previous_mean: float = 0.0
	for car_class: String in ["C", "B", "A", "S"]:
		if not by_class.has(car_class):
			continue
		var times: Array[float] = []
		for row: Dictionary in by_class[car_class]:
			times.append(float(row["total"]))
		times.sort()
		var mean: float = 0.0
		for t: float in times:
			mean += t
		mean /= float(times.size())
		var step: String = "" if previous_mean <= 0.0 else " degrau=%.2f%%" % ((previous_mean - mean) / previous_mean * 100.0)
		print("CLASS %s n=%d melhor=%.2f media=%.2f pior=%.2f%s" % [car_class, times.size(), times[0], mean, times[-1], step])
		previous_mean = mean
	quit(0)


static func solo_time(track: TrackData, car: CarData) -> float:
	var sim := RaceSimulation.new()
	var cars: Array[CarData] = [car]
	sim.setup(track, cars)
	var ticks: int = 0
	while not sim.race_finished and ticks < MAX_TICKS:
		sim.step_tick()
		ticks += 1
	return sim.competitors[0].finish_time
