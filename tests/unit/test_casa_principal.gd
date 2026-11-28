extends SceneTree

## Regressão da casa V3. Executar com --headless --fixed-fps 60 --script.
var _passed: bool = true


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_passed = false


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _place(player: CharacterBody3D, point: Vector3, yaw: float) -> void:
	player.position = point
	player.rotation.y = yaw
	player.velocity = Vector3.ZERO
	for frame: int in range(8):
		await physics_frame


func _walk(player: CharacterBody3D, frames: int) -> float:
	var last_height: float = player.position.y
	var maximum_change: float = 0.0
	_key(KEY_W, true)
	for frame: int in range(frames):
		await physics_frame
		maximum_change = maxf(maximum_change, absf(player.position.y - last_height))
		last_height = player.position.y
	_key(KEY_W, false)
	return maximum_change


func _interact(city: Node, player: CharacterBody3D, marker: String) -> void:
	var point: Vector3 = city.call("_marker_vec", marker)
	await _place(player, point + Vector3(0.0, 0.03, 0.0), PI)
	_key(KEY_E, true)
	_key(KEY_E, false)
	await process_frame


func _run() -> void:
	await process_frame
	var previous_aa: Viewport.ScreenSpaceAA = root.screen_space_aa
	if change_scene_to_file("res://scenes/city/city_hub_v3.tscn") != OK:
		push_error("A Cidade V3 não carregou.")
		quit(1)
		return

	await scene_changed
	var city: Node = current_scene
	var furniture := city.find_child("CasaPrincipalDetalhes", true, false) as MeshInstance3D
	var furniture_collision := city.find_child("CasaPrincipalColisao", true, false) as MeshInstance3D
	if furniture == null or furniture_collision == null:
		push_error("A casa está sem a malha ou a colisão do mobiliário.")
		quit(1)
		return
	_check(not furniture_collision.visible, "O proxy de colisão deve ficar oculto.")
	_check(furniture.mesh.get_surface_count() >= 20, "Os materiais dos cômodos não foram importados.")
	var textured := 0
	for index: int in range(furniture.mesh.get_surface_count()):
		var material := furniture.mesh.surface_get_material(index) as StandardMaterial3D
		if material != null and material.albedo_texture != null:
			textured += 1
	_check(textured >= 12, "As texturas de acabamento e das telas precisam estar no GLB.")

	var mounts: Node3D = city.find_child("SuportesExposicao", true, false) as Node3D
	_check(mounts != null and mounts.get_child_count() == 29, "A estante precisa de 24 posições de carros e cinco de troféus.")
	var profile: PlayerProfile = root.get_node("GameState").get("profile")
	var trophies_before: Array[String] = profile.trophies.duplicate()
	profile.trophies.assign(["championship_plaza_b", "championship_plaza_a"])
	city.call("refresh_home_shelf")
	await process_frame
	var trophies: Node3D = city.get("_trophy_root")
	_check(trophies.get_child_count() == 2, "Duas conquistas precisam exibir duas taças.")
	for cup: Node in trophies.get_children():
		var surfaces := cup.find_children("*", "MeshInstance3D", true, false)
		_check(surfaces.size() == 1, "A taça precisa usar a malha importada.")
		if surfaces.size() == 1:
			var trophy_mesh: MeshInstance3D = surfaces[0] as MeshInstance3D
			var trophy_top: float = (trophy_mesh.global_transform * trophy_mesh.get_aabb()).end.y
			_check(trophy_top < 3.345 and trophy_top > 3.25, "A taça precisa ficar abaixo do teto da garagem.")
	profile.trophies.assign(trophies_before)
	city.call("refresh_home_shelf")

	var player: CharacterBody3D = city.get("_player")
	await _place(player, Vector3(-83.0, .38, 60.83), PI)
	await _walk(player, 32)
	_check(player.position.z > 64.55 and player.position.y > .26, "A entrada da sala está obstruída.")

	await _place(player, Vector3(-84.65, .38, 67.92), PI)
	await _walk(player, 20)
	_check(player.position.z > 70.1, "A cozinha precisa de passagem ao redor da mesa.")

	await _place(player, Vector3(-88.8, .37, 63.28), PI)
	var max_step: float = await _walk(player, 78)
	_check(player.position.y > 3.55 and player.position.z > 69.7, "O personagem travou antes do patamar.")
	_check(max_step < .135, "A subida ainda dá trancos entre degraus.")
	player.rotation.y = 0.0
	await _walk(player, 78)
	_check(player.position.y < .42 and player.position.z < 64.0, "A descida ficou bloqueada.")

	await _place(player, Vector3(-85.78, 3.67, 71.13), -PI * .5)
	await _walk(player, 17)
	_check(player.position.x > -84.0 and player.position.y > 3.5, "A entrada do banheiro está obstruída.")

	var garage_open: bool = city.get("_garage_door_open")
	await _interact(city, player, "INTERACT_GARAGE_DOOR")
	await create_timer(.58).timeout
	_check(city.get("_garage_door_open") != garage_open, "O portão da garagem não respondeu a E.")
	await _place(player, Vector3(-78.8, .38, 61.07), PI)
	await _walk(player, 22)
	_check(player.position.z < 62.3, "O portão fechado precisa bloquear a passagem.")
	await _interact(city, player, "INTERACT_GARAGE_DOOR")
	await create_timer(.58).timeout
	_check(city.get("_garage_door_open") == garage_open, "O portão não retornou ao estado inicial.")

	await _interact(city, player, "PORTA_INTERACAO_CASA_JOGADOR")
	await create_timer(.38).timeout
	await _place(player, Vector3(-83.0, .38, 61.09), PI)
	await _walk(player, 24)
	_check(player.position.z < 62.5, "A porta da frente fechada precisa bloquear o acesso à sala.")
	await _interact(city, player, "PORTA_INTERACAO_CASA_JOGADOR")
	await create_timer(.38).timeout
	_check(city.get("_front_door_open"), "A porta não voltou a abrir.")

	await _interact(city, player, "INTERACT_SCANNER")
	var ui: Node = city.get("_ui")
	_check(ui.call("is_modal_open"), "O scanner não abriu com a nova bancada.")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)

	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await scene_changed
	_check(root.screen_space_aa == previous_aa, "O antisserrilhamento específico da cidade escapou da cena.")
	if _passed:
		print("Casa V3: materiais, colisão, entrada, cozinha, escada, banheiro, portão e scanner passaram.")
	quit(0 if _passed else 1)
