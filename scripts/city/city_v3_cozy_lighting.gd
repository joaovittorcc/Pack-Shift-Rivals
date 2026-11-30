class_name CityV3CozyLighting
extends RefCounted

## Complemento de iluminação aconchegante para a Cidade V3 (G4):
## - Acende postes reais do manifesto (com distance_fade para alto FPS) ao anoitecer.
## - Cria poças de luz quente nas vitrines das lojas, bar, posto, varanda da casa e festões da praça.
## - Sincroniza todas as luzes com o DayNightSkyController (desligadas de dia, quentes à noite).


static func setup(parent: Node3D, city_root: Node3D, manifest: Dictionary) -> Dictionary:
	var sky: DayNightSkyController = _find_sky_controller(city_root)
	if sky == null:
		return {"street_spots": 0, "vitrine_lights": 0}

	var holder := Node3D.new()
	holder.name = "CityCozyNightLighting"
	parent.add_child(holder)

	var street_spots: int = _build_manifest_streetlamp_cones(holder, sky, manifest)
	var vitrine_lights: int = _build_vitrine_and_plaza_festoon_lights(holder, sky)
	_register_cozy_window_emissives(city_root, sky)

	return {
		"root": holder,
		"street_spots": street_spots,
		"vitrine_lights": vitrine_lights,
	}


static func _find_sky_controller(city_root: Node3D) -> DayNightSkyController:
	if city_root == null:
		return null
	var p: Node = city_root.get_parent()
	if p != null:
		var found: Node = p.find_child("DayNightSky", true, false)
		if found is DayNightSkyController:
			return found as DayNightSkyController
	return null


static func _build_manifest_streetlamp_cones(
	holder: Node3D,
	sky: DayNightSkyController,
	manifest: Dictionary
) -> int:
	if not manifest.has("lights") or not (manifest["lights"] is Array):
		return 0

	# Evita duplicar cones em cima dos 15 pools já existentes em DayNightSky
	var existing_pts: Array[Vector2] = [
		Vector2(-78.8, 56.0), Vector2(-56.0, 48.0), Vector2(-25.0, 48.0), Vector2(0.0, 48.0),
		Vector2(30.0, 48.0), Vector2(60.0, 52.0), Vector2(-25.0, 30.0), Vector2(0.0, 25.0),
		Vector2(25.0, 30.0), Vector2(-48.0, -12.0), Vector2(48.0, -12.0), Vector2(70.0, -55.0),
	]
	var placed_pts: Array[Vector2] = []
	var count: int = 0

	for entry: Variant in (manifest["lights"] as Array):
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var lname: String = str(d.get("name", ""))
		if not lname.begins_with("PSR Luz poste"):
			continue
		var pos_arr: Array = d.get("position", [])
		if pos_arr.size() < 3:
			continue
		var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		# Foca nas ruas principais e visíveis do bairro (dentro de ±96m)
		if absf(pos.x) > 96.0 or absf(pos.z) > 96.0:
			continue
		# Não coloca dentro do lote da Praça V4 (ela tem seus próprios 14 postes clássicos)
		if CityHubV3Controller.PLAZA_LOT_RECT.has_point(Vector2(pos.x, pos.z)):
			continue
		var p2 := Vector2(pos.x, pos.z)
		var too_close: bool = false
		for ex: Vector2 in existing_pts:
			if ex.distance_to(p2) < 9.5:
				too_close = true
				break
		if too_close:
			continue
		for pl: Vector2 in placed_pts:
			if pl.distance_to(p2) < 13.5:
				too_close = true
				break
		if too_close:
			continue

		placed_pts.append(p2)
		var sp := SpotLight3D.new()
		sp.name = "CozyStreetSpot_%02d" % count
		sp.position = Vector3(pos.x, maxf(pos.y, 5.4), pos.z)
		sp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		sp.light_color = Color(1.0, 0.77, 0.44, 1.0)
		sp.light_energy = 0.0
		sp.spot_range = 15.5
		sp.spot_angle = 62.0
		sp.spot_attenuation = 1.05
		sp.light_volumetric_fog_energy = 1.4
		sp.shadow_enabled = false
		sp.distance_fade_enabled = true
		sp.distance_fade_begin = 46.0
		sp.distance_fade_length = 18.0
		holder.add_child(sp)
		sky.register_mood_light(sp, 0.0, 3.8)
		count += 1
		if count >= 28:
			break

	return count


static func _build_vitrine_and_plaza_festoon_lights(holder: Node3D, sky: DayNightSkyController) -> int:
	# [nome, pos, cor, range, energy_dia, energy_noite, fade_begin]
	var specs: Array[Array] = [
		# Vitrines Loja 1 — Rivals Café (calor de cafeteria/colecionáveis derramando na calçada)
		["Vitrine_RivalsCafe_Centro", Vector3(-16.0, 2.35, 53.6), Color(1.0, 0.76, 0.42), 9.5, 0.0, 2.35, 42.0],
		["Vitrine_RivalsCafe_Oeste", Vector3(-21.2, 2.25, 54.2), Color(1.0, 0.74, 0.40), 7.5, 0.0, 1.75, 38.0],
		["Vitrine_RivalsCafe_Leste", Vector3(-10.8, 2.25, 54.2), Color(1.0, 0.74, 0.40), 7.5, 0.0, 1.75, 38.0],

		# Vitrines Loja 2 — Garagem Turbo Pro (brilho ciano-quente esportivo na calçada oeste)
		["Vitrine_TurboPro_Centro", Vector3(-49.6, 2.55, -12.0), Color(0.62, 0.88, 1.0), 10.5, 0.0, 2.15, 42.0],
		["Vitrine_TurboPro_Sul", Vector3(-49.6, 2.30, -6.4), Color(1.0, 0.82, 0.56), 7.5, 0.0, 1.50, 36.0],

		# Vitrines Loja 3 — Boutique Colecionador (brilho dourado-lavanda na calçada leste)
		["Vitrine_Boutique_Centro", Vector3(51.4, 2.55, -12.0), Color(1.0, 0.82, 0.52), 10.5, 0.0, 2.25, 42.0],
		["Vitrine_Boutique_Norte", Vector3(51.4, 2.30, -17.4), Color(0.88, 0.68, 1.0), 7.5, 0.0, 1.50, 36.0],

		# Fachada Bar Rota 88 (derrame âmbar acolhedor para a calçada da avenida)
		["Vitrine_BarRota88_Oeste", Vector3(54.8, 2.50, 52.6), Color(1.0, 0.68, 0.34), 9.5, 0.0, 2.30, 44.0],
		["Vitrine_BarRota88_Leste", Vector3(65.2, 2.50, 52.6), Color(1.0, 0.68, 0.34), 9.5, 0.0, 2.30, 44.0],

		# Posto Octane (cobertura quente iluminando o pátio à noite)
		["Vitrine_Posto_Octane_A", Vector3(66.5, 4.40, -52.0), Color(1.0, 0.80, 0.48), 14.0, 0.0, 2.40, 52.0],
		["Vitrine_Posto_Octane_B", Vector3(76.5, 4.40, -52.0), Color(1.0, 0.74, 0.44), 14.0, 0.0, 2.20, 52.0],

		# Casa Principal (varanda, garagem e jardim frontal aconchegantes à noite)
		["Vitrine_Casa_Varanda", Vector3(-83.0, 2.55, 59.8), Color(1.0, 0.77, 0.45), 9.0, 0.0, 1.85, 42.0],
		["Vitrine_Casa_Jardim", Vector3(-73.5, 2.80, 56.8), Color(1.0, 0.78, 0.48), 10.5, 0.0, 1.65, 42.0],
		["Vitrine_Casa_Oeste", Vector3(-90.5, 2.60, 57.5), Color(1.0, 0.76, 0.46), 9.5, 0.0, 1.50, 40.0],

		# Praça Central V4 — poças suaves dos festões de luzes penduradas e fonte à noite
		["Festao_Praca_AlamedaSul", Vector3(0.0, 3.60, 19.8), Color(1.0, 0.79, 0.45), 11.5, 0.0, 2.10, 48.0],
		["Festao_Praca_Pergolado", Vector3(22.0, 3.55, -24.0), Color(1.0, 0.76, 0.42), 11.5, 0.0, 2.30, 48.0],
		["Festao_Praca_Terraco", Vector3(-22.0, 3.30, -22.5), Color(1.0, 0.78, 0.45), 11.5, 0.0, 2.25, 48.0],
		["Festao_Praca_Fonte", Vector3(21.0, 2.60, 3.0), Color(0.84, 0.90, 0.96), 9.5, 0.0, 1.35, 46.0],

		# Vitrines dos prédios comerciais da avenida (espalha vida noturna ao longo da rua!)
		["Vitrine_Avenida_CruzOeste", Vector3(-39.5, 5.20, 40.0), Color(1.0, 0.78, 0.46), 16.5, 0.0, 2.40, 50.0],
		["Vitrine_Avenida_CruzLeste", Vector3(39.5, 5.20, 40.0), Color(1.0, 0.78, 0.46), 16.5, 0.0, 2.40, 50.0],
		["Vitrine_Avenida_Aurora", Vector3(17.0, 2.80, 54.5), Color(1.0, 0.76, 0.44), 10.5, 0.0, 1.75, 44.0],
	]

	for spec: Array in specs:
		var o := OmniLight3D.new()
		o.name = str(spec[0])
		o.position = spec[1] as Vector3
		o.light_color = spec[2] as Color
		o.omni_range = float(spec[3])
		o.omni_attenuation = 1.25
		o.light_energy = float(spec[4])
		o.light_volumetric_fog_energy = 0.85
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = float(spec[6])
		o.distance_fade_length = 16.0
		holder.add_child(o)
		sky.register_mood_light(o, float(spec[4]), float(spec[5]))

	return specs.size()


static func _register_cozy_window_emissives(city_root: Node3D, sky: DayNightSkyController) -> void:
	if city_root == null or sky == null:
		return
	var visited: Dictionary = {}
	_scan_window_mats(city_root, sky, visited)


static func _scan_window_mats(node: Node, sky: DayNightSkyController, visited: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s_idx: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s_idx)
				if mat is StandardMaterial3D:
					var sm: StandardMaterial3D = mat as StandardMaterial3D
					var rid_id: int = sm.get_instance_id()
					if visited.has(rid_id):
						continue
					visited[rid_id] = true
					var mname: String = sm.resource_name.to_lower()
					# Janelas emissivas de prédios e vitrines: desligadas/discretas de dia, quentes à noite
					if ("window" in mname or "vidro" in mname or "vitrine" in mname) and sm.emission_enabled:
						sm.emission = Color(1.0, 0.80, 0.48, 1.0)
						sky.register_night_window_material(sm, 0.08, 2.35)
	for child: Node in node.get_children():
		_scan_window_mats(child, sky, visited)
