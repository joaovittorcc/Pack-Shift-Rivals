extends SceneTree

## Teste de integração e regressão da Loja 1 (RIVALS — Café & Coleções / RivalsCafeWrapper).
## Executar com: godot --headless --fixed-fps 60 --path . --script res://tests/unit/test_rivals_cafe.gd

var _passed: bool = true


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("FALHA: " + message)
		_passed = false


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _run() -> void:
	await process_frame

	# 1. Validar cena wrapper standalone (rivals_cafe.tscn)
	var cafe_packed: PackedScene = load("res://scenes/city/rivals_cafe.tscn") as PackedScene
	_check(cafe_packed != null, "res://scenes/city/rivals_cafe.tscn deve carregar.")
	if cafe_packed != null:
		var cafe: Node3D = cafe_packed.instantiate() as Node3D
		_check(cafe != null, "Instância de rivals_cafe.tscn deve ser Node3D.")
		if cafe != null:
			root.add_child(cafe)
			await process_frame
			var markers: Array[String] = [
				"Spawn_Entrada", "Door_Outside", "NPC_Vendedor", "Interact_Balcao",
				"Compra_Pacotes", "Compra_Poderes", "Desafio_01", "Desafio_02", "Desafio_03", "Desafio_04"
			]
			for m: String in markers:
				_check(cafe.call("get_marker_node", m) != null, "Marcador ausente no wrapper: %s" % m)

			# Validar toggles de calçada e teto removível
			cafe.set("show_optional_sidewalk", false)
			cafe.set("hide_roof_for_topdown", true)
			var sidewalk_node: Node3D = cafe.find_child("Calcada_Opicional__Calçada", true, false) as Node3D
			var roof_node: Node3D = cafe.find_child("Teto_REMOVIVEL__Teto creme", true, false) as Node3D
			_check(sidewalk_node != null and not sidewalk_node.visible, "Calcada_Opicional deve ocultar quando show_optional_sidewalk=false.")
			_check(roof_node != null and not roof_node.visible, "Teto_REMOVIVEL deve ocultar quando hide_roof_for_topdown=true.")

			# Validar transparência do vidro da fachada
			var glass_node: MeshInstance3D = cafe.find_child("Fachada_Vidro__Vidro transparente", true, false) as MeshInstance3D
			_check(glass_node != null, "Malha Fachada_Vidro__Vidro transparente deve existir.")
			if glass_node != null:
				var gmat: StandardMaterial3D = glass_node.get_active_material(0) as StandardMaterial3D
				_check(gmat != null and gmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "Vidro da fachada deve usar TRANSPARENCY_ALPHA.")

			cafe.queue_free()
			await process_frame

	# 2. Validar integração completa na Cidade V3
	if change_scene_to_file("res://scenes/city/city_hub_v3.tscn") != OK:
		push_error("FALHA: CityHubV3 não carregou.")
		quit(1)
		return

	await scene_changed
	await physics_frame
	await physics_frame

	var city: Node = current_scene
	var old_minibox: MeshInstance3D = city.find_child("Sector_05_Minibox", true, false) as MeshInstance3D
	_check(old_minibox == null or not old_minibox.visible, "Sector_05_Minibox antigo deve ficar oculto.")

	var cafe_in_city: Node3D = city.find_child("Loja1_RivalsCafe", true, false) as Node3D
	_check(cafe_in_city != null, "Loja1_RivalsCafe deve estar instanciada na Cidade V3.")
	if cafe_in_city != null:
		var sidewalk_in_city: Node3D = cafe_in_city.find_child("Calcada_Opicional__Calçada", true, false) as Node3D
		_check(sidewalk_in_city != null and not sidewalk_in_city.visible, "Calcada_Opicional deve ficar oculta dentro da Cidade V3.")

		var npc_vendor: Node3D = city.find_child("Npc_npc_minibox", true, false) as Node3D
		_check(npc_vendor != null, "NPC vendedor Npc_npc_minibox deve estar instanciado.")
		if npc_vendor != null:
			var expected_vendor: Vector3 = cafe_in_city.call("get_marker_global_position", "NPC_Vendedor")
			_check(npc_vendor.global_position.distance_to(expected_vendor) < 0.05, "Vendedor deve estar posicionado em NPC_Vendedor.")

		_check(city.find_child("Npc_npc_cafe_mesa_1", true, false) != null, "Desafiante da Mesa 1 do café deve estar instanciado.")
		_check(city.find_child("Npc_npc_cafe_mesa_4", true, false) != null, "Desafiante da Mesa 4 do café deve estar instanciado.")

		# Verificar raycast físico: porta de entrada livre, piso sólido e balcão com colisão
		var space: PhysicsDirectSpaceState3D = (city as Node3D).get_world_3d().direct_space_state
		var door_ray := PhysicsRayQueryParameters3D.create(Vector3(-16.0, 1.2, 55.0), Vector3(-16.0, 1.2, 60.0))
		var door_hit: Dictionary = space.intersect_ray(door_ray)
		_check(door_hit.is_empty(), "Entrada da Loja 1 não pode estar bloqueada por colisão (hit=%s)." % str(door_hit))

		var floor_ray := PhysicsRayQueryParameters3D.create(Vector3(-16.0, 1.5, 65.0), Vector3(-16.0, -1.0, 65.0))
		var floor_hit: Dictionary = space.intersect_ray(floor_ray)
		_check(not floor_hit.is_empty() and absf(floor_hit["position"].y - 0.28) < 0.08, "Piso interno da Loja 1 deve ter colisão perto de Y=0.28 (got=%s)." % str(floor_hit.get("position", Vector3.ZERO)))

		var counter_ray := PhysicsRayQueryParameters3D.create(Vector3(-16.0, 0.8, 68.5), Vector3(-16.0, 0.8, 71.5))
		var counter_hit: Dictionary = space.intersect_ray(counter_ray)
		_check(not counter_hit.is_empty(), "Balcão do vendedor deve possuir colisão física.")

		# Caminhar fisicamente com o FirstPersonPlayer de fora para dentro pela entrada aberta
		var player: CharacterBody3D = city.find_child("FirstPersonPlayer", true, false) as CharacterBody3D
		_check(player != null, "FirstPersonPlayer deve existir.")
		if player != null:
			var door_out: Vector3 = cafe_in_city.call("get_marker_global_position", "Door_Outside")
			player.position = door_out + Vector3(0.0, 0.05, 0.0)
			player.rotation.y = PI
			player.velocity = Vector3.ZERO
			for _i: int in range(6):
				await physics_frame
			var z_before: float = player.position.z
			_key(KEY_W, true)
			for _i: int in range(45):
				await physics_frame
			_key(KEY_W, false)
			_check(player.position.z > 58.5, "Jogador deve conseguir caminhar livremente para dentro da Loja 1 (z_antes=%.2f, z_depois=%.2f)." % [z_before, player.position.z])
			_check(player.position.y > 0.20 and player.position.y < 0.60, "Jogador deve permanecer no piso da Loja 1 (y=%.2f)." % player.position.y)

			# Checar prompts de interação perto do balcão e da estante de pacotes
			var balcao_pos: Vector3 = cafe_in_city.call("get_marker_global_position", "Interact_Balcao")
			player.position = balcao_pos + Vector3(0.0, 0.05, 0.0)
			for _i: int in range(4):
				await physics_frame
			var active_balcao: Dictionary = city.get("_active_interactable")
			_check(active_balcao.get("kind", "") == "shop" and active_balcao.get("shop_id", "") == "shop_minibox", "Balcão deve ativar interação da loja shop_minibox (got=%s)." % str(active_balcao))

			var pacotes_pos: Vector3 = cafe_in_city.call("get_marker_global_position", "Compra_Pacotes")
			player.position = pacotes_pos + Vector3(0.0, 0.05, 0.0)
			for _i: int in range(4):
				await physics_frame
			var active_shelf: Dictionary = city.get("_active_interactable")
			_check(active_shelf.get("kind", "") == "shop" and active_shelf.get("shop_id", "") == "shop_minibox", "Estante Compra_Pacotes deve ativar interação da loja shop_minibox (got=%s)." % str(active_shelf))

	print("TESTE RIVALS CAFE: %s" % ("PASSOU" if _passed else "FALHOU"))
	quit(0 if _passed else 1)
