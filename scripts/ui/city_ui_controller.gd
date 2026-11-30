class_name CityUIController
extends CanvasLayer

## Interface completa da cidade (V1): HUD, 3 Lojas com Preview 3D, Scanner 3D,
## Álbum com Filtros, Bar Rota 88, Campeonatos de 8 Carros, Loadout e Opções.

var city_hub: Node3D
var use_legacy_hud: bool = false
var hud_overlay: CityHudOverlay

var _ui_root: Control
var _legacy_top_panel: PanelContainer
var _legacy_obj_panel: PanelContainer
var _lbl_coins: Label
var _lbl_collection: Label
var _lbl_objective: Label
var _prompt_panel: PanelContainer
var _lbl_prompt: Label
var _toast_panel: PanelContainer
var _lbl_toast: Label
var _toast_timer: float = 0.0
var _crosshair: ColorRect

var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_content: VBoxContainer
var _modal_open: bool = false

# Animação de abertura/scan e turntables 3D ativos
var _anim_active: bool = false
var _anim_elapsed: float = 0.0
var _anim_duration: float = 1.0
var _anim_bar: ProgressBar
var _anim_on_complete: Callable
var _active_turntables: Array[Node3D] = []

# Estado de loja/álbum/rival
var _current_shop_id: String = "shop_minibox"
var _current_shop_title: String = "LOJA"
var _album_filter: String = "TODOS"
var _active_rival: RivalData
var _bar_track_id: String = ""
var _selected_car_id: String = ""
var _selected_card_ids: Array[String] = []
var _lbl_loadout_error: Label


func _ready() -> void:
	_build_hud()
	_build_modal_shell()
	refresh_hud()
	_show_post_race_banner_if_any()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false

	for tt: Node3D in _active_turntables:
		if is_instance_valid(tt):
			tt.rotate_y(delta * 1.1)

	if _anim_active:
		_anim_elapsed += delta
		var ratio: float = clampf(_anim_elapsed / maxf(_anim_duration, 0.01), 0.0, 1.0)
		if _anim_bar != null and is_instance_valid(_anim_bar):
			_anim_bar.value = ratio * 100.0
		if ratio >= 1.0:
			_anim_active = false
			if _anim_on_complete.is_valid():
				_anim_on_complete.call()


func is_modal_open() -> bool:
	return _modal_open


func is_any_ui_open() -> bool:
	return _modal_open or (hud_overlay != null and hud_overlay.is_overlay_open())


func configure_hud_city_data(manifest: Dictionary, gps_destinations: Array[Dictionary], sky: DayNightSkyController) -> void:
	if hud_overlay != null:
		hud_overlay.city_hub = city_hub
		hud_overlay.configure_city_data(manifest, gps_destinations, sky)


func update_hud_player(world_pos: Vector3, yaw_rad: float, delta: float) -> void:
	if hud_overlay != null:
		hud_overlay.update_player_state(world_pos, yaw_rad, delta)


func set_interact_prompt(text: String) -> void:
	if _prompt_panel == null or _lbl_prompt == null:
		return
	_prompt_panel.visible = not text.is_empty() and not is_any_ui_open()
	_lbl_prompt.text = text


func set_crosshair_visible(is_visible: bool) -> void:
	if _crosshair != null:
		_crosshair.visible = is_visible and not is_any_ui_open()


func show_toast(text: String, color: Color = Color(0.85, 0.95, 1.0, 1.0)) -> void:
	if _toast_panel == null or _lbl_toast == null:
		return
	_lbl_toast.text = text
	_lbl_toast.modulate = color
	_toast_panel.visible = true
	_toast_timer = 3.6


func refresh_hud() -> void:
	if GameState == null or GameState.profile == null:
		return
	if hud_overlay != null:
		hud_overlay.refresh_all()
	var prof: PlayerProfile = GameState.profile
	var total_cars: int = GameState.catalog.cars_list.size()
	var owned_unique: int = prof.owned_cars.size()
	var scanned_count: int = prof.get_scanned_car_ids().size()

	_lbl_coins.text = "MOEDAS: %d" % prof.coins
	_lbl_collection.text = "COLEÇÃO: %d/%d (%d escaneadas)  |  Vitórias: %d  |  Troféus: 🏆 %d" % [
		owned_unique,
		total_cars,
		scanned_count,
		prof.races_won,
		prof.trophies.size(),
	]

	if scanned_count == 0:
		_lbl_objective.text = "Objetivo: Entre em SUA CASA [E] para escanear sua miniatura (ou visite as 3 Lojas na rua)."
	elif prof.races_played == 0:
		_lbl_objective.text = "Objetivo: Desafie LUCAS [E], um rival da PRAÇA CENTRAL ou do BAR ROTA 88!"
	elif prof.get_unscanned_car_ids().size() > 0:
		_lbl_objective.text = "Dica: %d miniatura(s) nova(s) aguardando o SCANNER em casa! | WASD + Shift + Mouse + E" % prof.get_unscanned_car_ids().size()
	else:
		_lbl_objective.text = "1ª Pessoa 3D: WASD Andar · Shift Correr · Mouse Olhar · E Interagir · Tab Mochila · Esc Pausa"


func close_all_modals() -> void:
	_anim_active = false
	_active_turntables.clear()
	_modal_open = false
	_modal_backdrop.visible = false
	_modal_panel.visible = false
	refresh_hud()
	if city_hub != null:
		city_hub.refresh_home_shelf()
		if not is_any_ui_open():
			city_hub.recapture_mouse()


# --- 1. AS 3 LOJAS E ABERTURA DE PACOTES (COM PREVIEW 3D) ---

func open_shop(shop_id: String = "shop_minibox", shop_title: String = "LOJA MINIBOX") -> void:
	_current_shop_id = shop_id
	_current_shop_title = shop_title
	_open_modal(shop_title)

	var intro := Label.new()
	intro.text = "Saldo atual: %d moedas. Probabilidades transparentes por pacote:" % GameState.profile.coins
	intro.modulate = Color(1.0, 0.88, 0.45, 1.0)
	_modal_content.add_child(intro)

	var shop_packs: Array[PackData] = GameState.catalog.get_packs_for_shop(shop_id)
	for pack: PackData in shop_packs:
		var box := PanelContainer.new()
		_modal_content.add_child(box)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		box.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s — %d moedas" % [pack.display_name, pack.price]
		name_lbl.modulate = pack.accent_color
		name_lbl.add_theme_font_size_override("font_size", 18)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = "%s\nChances: %s" % [pack.description, pack.get_rarity_probabilities_text()]
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.modulate = Color(0.84, 0.87, 0.92, 1.0)
		info.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.text = "Comprar (%d)" % pack.price
		buy_btn.custom_minimum_size = Vector2(140.0, 48.0)
		buy_btn.disabled = not GameState.profile.can_afford(pack.price)
		var captured_pack_id: String = pack.id
		buy_btn.pressed.connect(func() -> void: _on_buy_pack(captured_pack_id))
		row.add_child(buy_btn)

	_add_modal_footer_close("Sair da Loja (Esc)")


func _on_buy_pack(pack_id: String) -> void:
	var result: Dictionary = GameState.buy_and_open_pack(pack_id)
	if not result.get("ok", false):
		if AudioManager != null:
			AudioManager.play_sfx("blocked")
		show_toast(result.get("reason", "Compra recusada."), Color(1.0, 0.45, 0.4, 1.0))
		open_shop(_current_shop_id, _current_shop_title)
		return

	if AudioManager != null:
		AudioManager.play_sfx("buy")
	refresh_hud()
	if city_hub != null:
		city_hub.refresh_home_shelf()

	if GameState.settings != null and GameState.settings.auto_skip_animations:
		_show_pack_reveal(result)
		return

	var pack: PackData = result["pack"] as PackData
	_open_modal("ABRINDO: %s" % pack.display_name.to_upper())

	var status := Label.new()
	status.text = "Rasgando o pacote e revelando conteúdo..."
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 18)
	_modal_content.add_child(status)

	_anim_bar = ProgressBar.new()
	_anim_bar.min_value = 0.0
	_anim_bar.max_value = 100.0
	_anim_bar.value = 0.0
	_anim_bar.custom_minimum_size = Vector2(460.0, 28.0)
	_modal_content.add_child(_anim_bar)

	var skip_btn := Button.new()
	skip_btn.text = "Pular Animação"
	skip_btn.pressed.connect(func() -> void:
		_anim_active = false
		_show_pack_reveal(result)
	)
	_modal_content.add_child(skip_btn)

	_anim_elapsed = 0.0
	_anim_duration = 0.85
	_anim_on_complete = func() -> void: _show_pack_reveal(result)
	_anim_active = true


func _show_pack_reveal(result: Dictionary) -> void:
	var pack: PackData = result["pack"] as PackData
	_open_modal("REVELAÇÃO DO PACOTE")

	var best_rarity_sfx: String = "reveal_common"
	var items: Array = result.get("items", [])
	for raw_item: Variant in items:
		var item: Dictionary = raw_item as Dictionary
		var rarity: String = str(item.get("rarity", "comum")).to_lower()
		if rarity == "lendario":
			best_rarity_sfx = "reveal_legendary"
		elif rarity in ["raro", "epico"] and best_rarity_sfx != "reveal_legendary":
			best_rarity_sfx = "reveal_rare"

		var card_panel := PanelContainer.new()
		card_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_rarity_card_style(rarity))
		_modal_content.add_child(card_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card_panel.add_child(row)

		if item.get("kind", "") == "car" and item.get("resource", null) is CarData and DisplayServer.get_name() != "headless":
			var car_res: CarData = item["resource"] as CarData
			var vp_box: SubViewportContainer = CarMeshFactory.create_preview_viewport(car_res, Vector2i(190, 130))
			row.add_child(vp_box)
			if vp_box.has_meta("turntable"):
				_active_turntables.append(vp_box.get_meta("turntable") as Node3D)
		else:
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(36.0, 52.0)
			swatch.color = item.get("color", Color.WHITE)
			row.add_child(swatch)

		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_col.add_theme_constant_override("separation", 4)
		row.add_child(info_col)

		var txt := Label.new()
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var rarity_str: String = rarity.to_upper()
		if item.get("kind", "") == "car":
			var car_res: CarData = item["resource"] as CarData
			var tag: String = "★ NOVO NA COLEÇÃO! Passe no Scanner em casa." if item.get("is_new", false) else "DUPLICATA (×%d) · Venda uma cópia no Álbum." % int(item.get("owned_count", 1))
			txt.text = "%s  ·  CLASSE %s  ·  [%s]\n%s\n%s" % [
				item["name"], car_res.get_class_label(), rarity_str,
				car_res.lore_tagline if car_res != null else "",
				tag,
			]
			txt.modulate = ContentCatalog.get_rarity_color(rarity)
			info_col.add_child(txt)
			if car_res != null:
				UIThemeFactory.add_stat_bar(info_col, "Velocidade", car_res.max_speed, Color(0.28, 0.8, 1.0, 1.0))
				UIThemeFactory.add_stat_bar(info_col, "Aceleração", car_res.acceleration, Color(1.0, 0.72, 0.22, 1.0))
				UIThemeFactory.add_stat_bar(info_col, "Curvas", car_res.handling, Color(0.35, 0.92, 0.58, 1.0))
		else:
			txt.text = "CARTA: %s  ·  [%s]  ·  Estoque atual: ×%d\n%s" % [
				item["name"], rarity_str, int(item.get("new_stock", 1)), item.get("description", ""),
			]
			txt.modulate = ContentCatalog.get_rarity_color(rarity)
			info_col.add_child(txt)

	if AudioManager != null:
		AudioManager.play_sfx(best_rarity_sfx)

	var coins_lbl := Label.new()
	coins_lbl.text = "Saldo restante: %d moedas (salvo automaticamente)" % GameState.profile.coins
	coins_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_content.add_child(coins_lbl)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	_modal_content.add_child(actions)

	var btn_again := Button.new()
	btn_again.text = "Abrir Outro (%d moedas)" % pack.price
	btn_again.disabled = not GameState.profile.can_afford(pack.price)
	btn_again.pressed.connect(func() -> void: _on_buy_pack(pack.id))
	actions.add_child(btn_again)

	var btn_shop := Button.new()
	btn_shop.text = "Voltar à Loja"
	btn_shop.pressed.connect(func() -> void: open_shop(_current_shop_id, _current_shop_title))
	actions.add_child(btn_shop)

	var btn_close := Button.new()
	btn_close.text = "Fechar"
	btn_close.pressed.connect(close_all_modals)
	actions.add_child(btn_close)


# --- 2. COMPUTADOR E SCANNER 3D EM CASA ---

func open_scanner() -> void:
	_open_modal("COMPUTADOR DE CASA — SCANNER DE MINIATURAS")
	var prof: PlayerProfile = GameState.profile

	var desc := Label.new()
	desc.text = "Escaneie suas miniaturas físicas para desbloqueá-las permanentemente nas corridas e campeonatos."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(desc)

	var unscanned: Array[String] = prof.get_unscanned_car_ids()
	if unscanned.is_empty():
		var ok_lbl := Label.new()
		ok_lbl.text = "Todas as suas miniaturas já foram escaneadas! Visite as 3 lojas da cidade para ampliar a coleção."
		ok_lbl.modulate = Color(0.45, 0.92, 0.6, 1.0)
		ok_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_content.add_child(ok_lbl)
	else:
		var hdr := Label.new()
		hdr.text = "AGUARDANDO SCAN (%d):" % unscanned.size()
		hdr.modulate = Color(0.35, 0.88, 1.0, 1.0)
		_modal_content.add_child(hdr)

		for cid: String in unscanned:
			var car: CarData = GameState.catalog.get_car(cid)
			if car == null:
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			_modal_content.add_child(row)

			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(28.0, 36.0)
			swatch.color = car.body_color
			row.add_child(swatch)

			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s  ·  Classe %s  ·  %s" % [car.display_name, car.get_class_label(), car.rarity.capitalize()]
			lbl.modulate = ContentCatalog.get_rarity_color(car.rarity)
			row.add_child(lbl)

			var btn := Button.new()
			btn.text = "Escanear Agora"
			var captured_id: String = cid
			btn.pressed.connect(func() -> void: _start_scan_animation(captured_id))
			row.add_child(btn)

	var scanned: Array[String] = prof.get_scanned_car_ids()
	if not scanned.is_empty():
		var hdr2 := Label.new()
		hdr2.text = "\nDISPONÍVEIS NO SIMULADOR (%d):" % scanned.size()
		hdr2.modulate = Color(0.75, 0.84, 0.92, 1.0)
		_modal_content.add_child(hdr2)

		for cid: String in scanned:
			var car: CarData = GameState.catalog.get_car(cid)
			if car == null:
				continue
			var lbl := Label.new()
			lbl.text = "✓ %s (Classe %s · %s) — Vel %.0f | Acel %.0f | Curvas %.0f" % [
				car.display_name, car.get_class_label(), car.rarity.capitalize(),
				car.max_speed, car.acceleration, car.handling,
			]
			lbl.modulate = ContentCatalog.get_rarity_color(car.rarity)
			_modal_content.add_child(lbl)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	_modal_content.add_child(footer)

	var btn_album := Button.new()
	btn_album.text = "Ver Álbum Completo"
	btn_album.pressed.connect(open_album)
	footer.add_child(btn_album)

	var btn_close := Button.new()
	btn_close.text = "Fechar (Esc)"
	btn_close.pressed.connect(close_all_modals)
	footer.add_child(btn_close)


func _start_scan_animation(car_id: String) -> void:
	var car: CarData = GameState.catalog.get_car(car_id)
	if car == null:
		return
	if GameState.settings != null and GameState.settings.auto_skip_animations:
		_finish_scan(car_id)
		return

	_open_modal("ESCANEANDO: %s" % car.display_name.to_upper())

	if DisplayServer.get_name() != "headless":
		var center := CenterContainer.new()
		_modal_content.add_child(center)
		var vp_box: SubViewportContainer = CarMeshFactory.create_preview_viewport(car, Vector2i(280, 180))
		center.add_child(vp_box)
		if vp_box.has_meta("turntable"):
			_active_turntables.append(vp_box.get_meta("turntable") as Node3D)

	var info := Label.new()
	info.text = "Varredura 3D em andamento — convertendo miniatura para o simulador..."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.modulate = Color(0.35, 0.92, 1.0, 1.0)
	_modal_content.add_child(info)

	_anim_bar = ProgressBar.new()
	_anim_bar.min_value = 0.0
	_anim_bar.max_value = 100.0
	_anim_bar.value = 0.0
	_anim_bar.custom_minimum_size = Vector2(460.0, 26.0)
	_modal_content.add_child(_anim_bar)

	var skip := Button.new()
	skip.text = "Concluir Scan"
	skip.pressed.connect(func() -> void:
		_anim_active = false
		_finish_scan(car_id)
	)
	_modal_content.add_child(skip)

	_anim_elapsed = 0.0
	_anim_duration = 1.05
	_anim_on_complete = func() -> void: _finish_scan(car_id)
	_anim_active = true


func _finish_scan(car_id: String) -> void:
	var res: Dictionary = GameState.scan_car(car_id)
	var car: CarData = GameState.catalog.get_car(car_id)
	if res.get("ok", false) and car != null:
		if AudioManager != null:
			AudioManager.play_sfx("scan_complete")
		show_toast("✓ %s digitalizado e pronto para correr!" % car.display_name, Color(0.4, 0.95, 0.72, 1.0))
	if city_hub != null:
		city_hub.refresh_home_shelf()
	refresh_hud()
	open_scanner()


# --- 3. ÁLBUM COM FILTROS ---

func open_album() -> void:
	_open_modal("ÁLBUM DE COLEÇÃO (%d/%d MINIATURAS)" % [GameState.profile.owned_cars.size(), GameState.catalog.cars_list.size()])
	var prof: PlayerProfile = GameState.profile

	# Filtros por status / classe / raridade
	var filter_row := HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 8)
	filter_row.add_theme_constant_override("v_separation", 6)
	_modal_content.add_child(filter_row)

	for flt: String in ["TODOS", "DESCOBERTOS", "CLASSE C", "CLASSE B", "CLASSE A", "CLASSE S", "VARIANTES +", "RARO+"]:
		var fbtn := Button.new()
		fbtn.text = ("▶ " if _album_filter == flt else "") + flt
		fbtn.modulate = Color(0.4, 0.92, 1.0, 1.0) if _album_filter == flt else Color(0.82, 0.85, 0.9, 1.0)
		var captured_f: String = flt
		fbtn.pressed.connect(func() -> void:
			_album_filter = captured_f
			open_album()
		)
		filter_row.add_child(fbtn)

	for car: CarData in GameState.catalog.cars_list:
		var owned: int = prof.get_car_count(car.id)
		if _album_filter == "DESCOBERTOS" and owned <= 0:
			continue
		if _album_filter == "CLASSE C" and car.car_class != "C":
			continue
		if _album_filter == "CLASSE B" and car.car_class != "B":
			continue
		if _album_filter == "CLASSE A" and car.car_class != "A":
			continue
		if _album_filter == "CLASSE S" and car.car_class != "S":
			continue
		if _album_filter == "VARIANTES +" and not car.is_plus:
			continue
		if _album_filter == "RARO+" and not (car.rarity in ["raro", "epico", "lendario"]):
			continue

		var card_box := PanelContainer.new()
		if owned > 0:
			card_box.add_theme_stylebox_override("panel", UIThemeFactory.make_rarity_card_style(car.rarity))
		_modal_content.add_child(card_box)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card_box.add_child(row)

		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(22.0, 42.0)
		sw.color = car.body_color if owned > 0 else Color(0.22, 0.24, 0.28, 1.0)
		row.add_child(sw)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if owned > 0:
			var scan_txt: String = "ESCANEADO" if prof.is_scanned(car.id) else "NÃO ESCANEADO"
			lbl.text = "%s (×%d) · Cl.%s · %s · [%s] · V%.0f / A%.0f / C%.0f\n%s" % [
				car.display_name, owned, car.get_class_label(), car.rarity.capitalize(),
				scan_txt, car.max_speed, car.acceleration, car.handling, car.lore_tagline,
			]
			lbl.modulate = ContentCatalog.get_rarity_color(car.rarity)
			row.add_child(lbl)

			var inspect_btn := Button.new()
			inspect_btn.text = "Ver 3D"
			inspect_btn.custom_minimum_size = Vector2(82.0, 38.0)
			var captured_car: CarData = car
			inspect_btn.pressed.connect(func() -> void: open_car_inspect_3d(captured_car))
			row.add_child(inspect_btn)
			if owned > 1:
				var sell_btn := Button.new()
				sell_btn.text = "Vender 1 (+%d)" % GameState.get_duplicate_sale_price(car)
				sell_btn.pressed.connect(func() -> void:
					if _sell_duplicate_car(captured_car.id):
						open_album()
				)
				row.add_child(sell_btn)
		else:
			lbl.text = "???  ·  Classe %s  ·  %s  (encontre nos pacotes das lojas)" % [car.get_class_label(), car.rarity.capitalize()]
			lbl.modulate = Color(0.55, 0.58, 0.64, 1.0)
			row.add_child(lbl)

	var card_hdr := Label.new()
	card_hdr.text = "\nESTOQUE DE CARTAS CONSUMÍVEIS:"
	card_hdr.modulate = Color(1.0, 0.78, 0.35, 1.0)
	_modal_content.add_child(card_hdr)

	for card: CardData in GameState.catalog.cards_list:
		var qty: int = prof.get_card_count(card.id)
		var lbl := Label.new()
		lbl.text = "• %s ×%d  (Cl.%s · máx. %dx) — %s" % [card.display_name, qty, card.card_class, card.max_uses_per_race, card.description]
		lbl.modulate = card.accent_color if qty > 0 else Color(0.55, 0.58, 0.64, 1.0)
		_modal_content.add_child(lbl)

	_add_modal_footer_close("Fechar Álbum (Esc)")


func _sell_duplicate_car(car_id: String) -> bool:
	var result: Dictionary = GameState.sell_duplicate_car(car_id)
	if not result.get("ok", false):
		show_toast(result.get("reason", "Venda recusada."), Color(1.0, 0.45, 0.4, 1.0))
		return false
	refresh_hud()
	show_toast("Cópia vendida por %d moedas." % int(result["coins_earned"]))
	return true


func open_car_inspect_3d(car: CarData) -> void:
	if car == null:
		return
	_open_modal("INSPEÇÃO 3D — %s" % car.display_name.to_upper())

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIThemeFactory.make_rarity_card_style(car.rarity))
	_modal_content.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	if DisplayServer.get_name() != "headless":
		var center := CenterContainer.new()
		vbox.add_child(center)
		var vp_box: SubViewportContainer = CarMeshFactory.create_preview_viewport(car, Vector2i(360, 210))
		center.add_child(vp_box)
		if vp_box.has_meta("turntable"):
			_active_turntables.append(vp_box.get_meta("turntable") as Node3D)

	var badge := Label.new()
	badge.text = "CLASSE %s  ·  %s  ·  %s" % [
		car.get_class_label(),
		car.rarity.to_upper(),
		"ESCANEADO ✓" if GameState.profile.is_scanned(car.id) else "AGUARDANDO SCAN",
	]
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.modulate = ContentCatalog.get_rarity_color(car.rarity)
	vbox.add_child(badge)

	var lore := Label.new()
	lore.text = car.lore_tagline
	lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(lore)

	UIThemeFactory.add_stat_bar(vbox, "Velocidade", car.max_speed, Color(0.28, 0.8, 1.0, 1.0))
	UIThemeFactory.add_stat_bar(vbox, "Aceleração", car.acceleration, Color(1.0, 0.72, 0.22, 1.0))
	UIThemeFactory.add_stat_bar(vbox, "Curvas", car.handling, Color(0.35, 0.92, 0.58, 1.0))

	var btn_back := Button.new()
	btn_back.text = "Voltar ao Álbum"
	btn_back.pressed.connect(open_album)
	_modal_content.add_child(btn_back)


# --- 4. BAR ROTA 88 (DESAFIANTES CLASSES C, B & A) ---

func open_bar_rivals() -> void:
	_open_modal("BAR ROTA 88 — MESA DOS DESAFIANTES")
	var intro := Label.new()
	intro.text = "Rivais de diferentes classes e estilos de jogo se reúnem aqui. Escolha quem desafiar:"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(intro)

	for rival: RivalData in GameState.get_active_bar_rivals():
		var panel := PanelContainer.new()
		_modal_content.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)

		var car: CarData = GameState.catalog.get_car(rival.car_id)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.text = "%s  ·  Teto Classe %s  ·  Estilo: %s\nCarro: %s  |  Vitória: +%d moedas" % [
			rival.display_name,
			rival.max_class,
			rival.get_personality_label(),
			car.display_name if car != null else rival.car_id,
			rival.win_reward,
		]
		info.modulate = rival.accent_color
		row.add_child(info)

		var btn := Button.new()
		btn.text = "Inspecionar"
		btn.custom_minimum_size = Vector2(125.0, 44.0)
		var captured_id: String = rival.id
		btn.pressed.connect(func() -> void: open_rival_challenge(captured_id))
		row.add_child(btn)

	_add_modal_footer_close("Sair do Bar (Esc)")


# --- 5. PRAÇA DE CAMPEONATOS (8 CARRINHOS) ---

func open_championships() -> void:
	_open_modal("PRAÇA CENTRAL — CAMPEONATOS (8 CARRINHOS)")
	var intro := Label.new()
	intro.text = "Enfrente 7 rivais simultâneos na Arena do Campeonato! Pódio (1º, 2º e 3º) paga bônus e o 1º lugar conquista um Troféu permanente para sua casa."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(intro)

	for event: RivalData in GameState.catalog.get_championships():
		var panel := PanelContainer.new()
		_modal_content.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)

		var has_trophy: bool = GameState.profile.trophies.has(event.id)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.text = "%s%s\nTeto: até Classe %s  |  8 Carros · 3 Voltas  |  1º Lugar: +%d moedas" % [
			"🏆 " if has_trophy else "",
			event.display_name,
			event.max_class,
			event.win_reward,
		]
		info.modulate = event.accent_color
		row.add_child(info)

		var btn := Button.new()
		btn.text = "Inscrever-se"
		btn.custom_minimum_size = Vector2(130.0, 46.0)
		var captured_id: String = event.id
		btn.pressed.connect(func() -> void: open_rival_challenge(captured_id))
		row.add_child(btn)

	_add_modal_footer_close("Fechar (Esc)")


# --- 6. FICHA DO RIVAL / CAMPEONATO + SELEÇÃO DE LOADOUT ---

func open_rival_challenge(rival_id: String) -> void:
	var rival: RivalData = GameState.catalog.get_rival(rival_id)
	var unavailable: String = GameState.get_rival_unavailability(rival)
	if not unavailable.is_empty():
		show_toast(unavailable, Color(1.0, 0.68, 0.45))
		return

	_active_rival = rival
	_bar_track_id = _active_rival.track_id if _active_rival.location_tag == RivalData.BAR_LOCATION else ""
	_selected_car_id = ""
	for cid: String in GameState.profile.get_scanned_car_ids():
		var car: CarData = GameState.catalog.get_car(cid)
		if car != null and ContentCatalog.is_class_allowed(car.car_class, _active_rival.max_class):
			_selected_car_id = cid
			break

	_selected_card_ids.clear()
	for card: CardData in GameState.catalog.cards_list:
		if _selected_card_ids.size() >= PlayerProfile.MAX_LOADOUT_CARDS:
			break
		if GameState.profile.get_card_count(card.id) > 0 and ContentCatalog.is_class_allowed(card.card_class, _active_rival.max_class):
			_selected_card_ids.append(card.id)

	_render_rival_modal()


func _render_rival_modal() -> void:
	if _active_rival == null:
		return
	var rival: RivalData = _active_rival
	var track: TrackData = GameState.catalog.get_track(_bar_track_id if not _bar_track_id.is_empty() else rival.track_id)

	var title_prefix: String = "CAMPEONATO 8 CARROS — " if rival.is_championship else "DESAFIO 1v1 — "
	_open_modal(title_prefix + rival.display_name.to_upper())

	var rival_box := PanelContainer.new()
	_modal_content.add_child(rival_box)
	var rival_info := VBoxContainer.new()
	rival_box.add_child(rival_info)

	var quote := Label.new()
	quote.text = rival.title_tagline
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.modulate = Color(1.0, 0.85, 0.62, 1.0)
	rival_info.add_child(quote)

	var details := Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if rival.is_championship:
		details.text = "Pista: %s (%d voltas)  |  Teto: ATÉ CLASSE %s\nParticipantes: Você + 7 Rivais na Arena\nPrêmios: 1º +%d moedas + Troféu 🏆  ·  2º +%d  ·  3º +%d  ·  Participação +%d" % [
			track.display_name if track != null else rival.track_id,
			track.total_laps if track != null else 3,
			rival.max_class,
			rival.win_reward,
			int(round(float(rival.win_reward) * 0.62)),
			int(round(float(rival.win_reward) * 0.42)),
			rival.participation_reward,
		]
	else:
		var rival_car: CarData = GameState.catalog.get_car(rival.car_id)
		var r_card_names: Array[String] = []
		for cid: String in rival.card_ids:
			var c: CardData = GameState.catalog.get_card(cid)
			if c != null:
				r_card_names.append(c.display_name)
		var track_line: String = "Pista: %s  |  " % (track.display_name if track != null else rival.track_id)
		if rival.location_tag == RivalData.BAR_LOCATION:
			track_line = ""
		details.text = "%sTeto: ATÉ CLASSE %s  |  Estilo: %s\nCarrinho do Rival: %s (Cl.%s · V%.0f / A%.0f / C%.0f)\nCartas do Rival: %s\nPrêmio: +%d moedas (Vitória)  ·  +%d moedas (Participação)" % [
			track_line,
			rival.max_class,
			rival.get_personality_label(),
			rival_car.display_name if rival_car != null else rival.car_id,
			rival_car.get_class_label() if rival_car != null else "?",
			rival_car.max_speed if rival_car != null else 0.0,
			rival_car.acceleration if rival_car != null else 0.0,
			rival_car.handling if rival_car != null else 0.0,
			" | ".join(r_card_names),
			rival.win_reward,
			rival.participation_reward,
		]
	rival_info.add_child(details)

	if rival.location_tag == RivalData.BAR_LOCATION:
		var track_picker := OptionButton.new()
		for duel_track: TrackData in GameState.catalog.get_duel_tracks():
			var index: int = track_picker.item_count
			track_picker.add_item("%s · %d voltas" % [duel_track.display_name, duel_track.total_laps])
			track_picker.set_item_metadata(index, duel_track.id)
			if duel_track.id == _bar_track_id:
				track_picker.select(index)
		var track_label := Label.new()
		track_label.text = "Pista do duelo"
		rival_info.add_child(track_label)
		rival_info.add_child(track_picker)
		track_picker.item_selected.connect(func(index: int) -> void:
			_bar_track_id = str(track_picker.get_item_metadata(index))
		)

	var car_hdr := Label.new()
	car_hdr.text = "1. ESCOLHA SEU CARRINHO ESCANEADO (até Classe %s):" % rival.max_class
	car_hdr.modulate = Color(0.4, 0.86, 1.0, 1.0)
	_modal_content.add_child(car_hdr)

	var scanned_ids: Array[String] = GameState.profile.get_scanned_car_ids()
	if scanned_ids.is_empty():
		var warn := Label.new()
		warn.text = "Nenhum carrinho escaneado ainda! Volte à SUA CASA e passe uma miniatura no Scanner."
		warn.modulate = Color(1.0, 0.45, 0.4, 1.0)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_modal_content.add_child(warn)
	else:
		var car_row := HFlowContainer.new()
		car_row.add_theme_constant_override("h_separation", 8)
		car_row.add_theme_constant_override("v_separation", 8)
		_modal_content.add_child(car_row)

		for cid: String in scanned_ids:
			var car: CarData = GameState.catalog.get_car(cid)
			if car == null:
				continue
			var allowed: bool = ContentCatalog.is_class_allowed(car.car_class, rival.max_class)
			var btn := Button.new()
			var selected: bool = (cid == _selected_car_id)
			btn.text = "%s%s (Cl.%s · V%.0f/A%.0f/C%.0f)%s" % [
				"▶ " if selected else "",
				car.display_name, car.get_class_label(),
				car.max_speed, car.acceleration, car.handling,
				"" if allowed else " [ACIMA DO TETO]",
			]
			btn.modulate = Color(0.4, 0.95, 0.72, 1.0) if selected else (Color(0.86, 0.88, 0.92, 1.0) if allowed else Color(0.6, 0.45, 0.45, 0.8))
			btn.disabled = not allowed
			var captured_cid: String = cid
			btn.pressed.connect(func() -> void:
				_selected_car_id = captured_cid
				_render_rival_modal()
			)
			car_row.add_child(btn)

	var card_hdr := Label.new()
	card_hdr.text = "2. SUAS CARTAS (%d/3 equipadas — só consome se usar na corrida):" % _selected_card_ids.size()
	card_hdr.modulate = Color(1.0, 0.78, 0.35, 1.0)
	_modal_content.add_child(card_hdr)

	var card_row := HFlowContainer.new()
	card_row.add_theme_constant_override("h_separation", 10)
	card_row.add_theme_constant_override("v_separation", 8)
	_modal_content.add_child(card_row)

	for card: CardData in GameState.catalog.cards_list:
		var qty: int = GameState.profile.get_card_count(card.id)
		var is_equipped: bool = _selected_card_ids.has(card.id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(225.0, 56.0)
		btn.text = "%s%s ×%d\n%s" % [
			"[EQUIPADA] " if is_equipped else "",
			card.display_name,
			qty,
			"Sem estoque" if qty <= 0 else ("Clique para remover" if is_equipped else "Clique para equipar"),
		]
		btn.tooltip_text = card.description
		btn.disabled = (qty <= 0 and not is_equipped)
		btn.modulate = card.accent_color if is_equipped else Color(0.75, 0.78, 0.84, 1.0)
		var captured_card_id: String = card.id
		btn.pressed.connect(func() -> void:
			if _selected_card_ids.has(captured_card_id):
				_selected_card_ids.erase(captured_card_id)
			elif _selected_card_ids.size() < PlayerProfile.MAX_LOADOUT_CARDS:
				_selected_card_ids.append(captured_card_id)
			_render_rival_modal()
		)
		card_row.add_child(btn)

	_lbl_loadout_error = Label.new()
	_lbl_loadout_error.modulate = Color(1.0, 0.45, 0.4, 1.0)
	_lbl_loadout_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(_lbl_loadout_error)

	var validation: Dictionary = GameState.profile.validate_race_loadout(GameState.catalog, rival, _selected_car_id, _selected_card_ids)
	if not validation.get("ok", false):
		var reasons: Array = validation.get("reasons", [])
		_lbl_loadout_error.text = "Atenção: " + " | ".join(reasons)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	_modal_content.add_child(actions)

	var btn_go := Button.new()
	btn_go.text = "CONFIRMAR E CORRER"
	btn_go.custom_minimum_size = Vector2(220.0, 46.0)
	btn_go.disabled = not validation.get("ok", false)
	btn_go.pressed.connect(_on_confirm_race)
	actions.add_child(btn_go)

	var btn_cancel := Button.new()
	btn_cancel.text = "Cancelar (Esc)"
	btn_cancel.pressed.connect(close_all_modals)
	actions.add_child(btn_cancel)


func _on_confirm_race() -> void:
	if _active_rival == null:
		return
	var return_pos: Vector3 = city_hub.get_player_position() if city_hub != null else Vector3.ZERO
	var res: Dictionary = GameState.launch_race_against_rival(
		_active_rival, _selected_car_id, _selected_card_ids, return_pos, _bar_track_id
	)
	if not res.get("ok", false):
		var reasons: Array = res.get("reasons", [])
		_lbl_loadout_error.text = "Erro: " + " | ".join(reasons)


func open_sleep_confirmation(sky: DayNightSkyController) -> void:
	_open_modal("DORMIR")
	var prompt := Label.new()
	prompt.text = "Dormir até o Dia %d? As missões diárias serão renovadas." % (GameState.profile.game_day + 1)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(prompt)

	var confirm := Button.new()
	confirm.text = "Dormir até amanhã"
	confirm.pressed.connect(func() -> void:
		if confirm.disabled:
			return
		var result: Dictionary = GameState.sleep_until_tomorrow()
		if not result.get("ok", false):
			prompt.text = str(result.get("reason", "Não foi possível salvar o novo dia."))
			return
		confirm.disabled = true
		if sky != null:
			sky.set_time_of_day(7.5)
		close_all_modals()
		show_toast("Dia %d · Novas missões no celular [J]." % GameState.profile.game_day)
	)
	_modal_content.add_child(confirm)
	_add_modal_footer_close("Cancelar (Esc)")


# --- 7. OPÇÕES E PAUSA ---

func open_pause_menu() -> void:
	_open_modal("PAUSA")

	var btn_resume := Button.new()
	btn_resume.text = "Continuar na Cidade"
	btn_resume.custom_minimum_size = Vector2(280.0, 44.0)
	btn_resume.pressed.connect(close_all_modals)
	_modal_content.add_child(btn_resume)

	var btn_opts := Button.new()
	btn_opts.text = "Opções (Áudio, Tela e Mouse)"
	btn_opts.custom_minimum_size = Vector2(280.0, 44.0)
	btn_opts.pressed.connect(open_settings)
	_modal_content.add_child(btn_opts)

	var btn_save := Button.new()
	btn_save.text = "Salvar Progresso Agora"
	btn_save.custom_minimum_size = Vector2(280.0, 44.0)
	btn_save.pressed.connect(func() -> void:
		var r: Dictionary = GameState.save_now()
		close_all_modals()
		show_toast("Progresso salvo!" if r.get("ok", false) else "Erro ao salvar.", Color(0.45, 0.95, 0.65, 1.0))
	)
	_modal_content.add_child(btn_save)

	var btn_menu := Button.new()
	btn_menu.text = "Salvar e Voltar ao Menu Principal"
	btn_menu.custom_minimum_size = Vector2(280.0, 44.0)
	btn_menu.pressed.connect(func() -> void: GameState.go_to_main_menu())
	_modal_content.add_child(btn_menu)


func open_settings() -> void:
	_open_modal("OPÇÕES DO JOGO")
	var s: SettingsService = GameState.settings

	_add_slider_row("Volume Geral", s.master_volume, 0.0, 1.0, func(v: float) -> void:
		s.master_volume = v
		GameState.save_settings()
	)
	_add_slider_row("Volume Música", s.music_volume, 0.0, 1.0, func(v: float) -> void:
		s.music_volume = v
		GameState.save_settings()
	)
	_add_slider_row("Volume Efeitos (SFX)", s.sfx_volume, 0.0, 1.0, func(v: float) -> void:
		s.sfx_volume = v
		GameState.save_settings()
		if AudioManager != null:
			AudioManager.play_sfx("click")
	)
	_add_slider_row("Volume Ambiente", s.ambient_volume, 0.0, 1.0, func(v: float) -> void:
		s.ambient_volume = v
		GameState.save_settings()
	)
	_add_slider_row("Sensibilidade do Mouse (1ª Pessoa)", s.mouse_sensitivity, 0.3, 2.5, func(v: float) -> void:
		s.mouse_sensitivity = v
		GameState.save_settings()
	)

	var chk_fs := CheckButton.new()
	chk_fs.text = "Tela Cheia (Fullscreen)"
	chk_fs.button_pressed = s.fullscreen
	chk_fs.toggled.connect(func(on: bool) -> void:
		s.fullscreen = on
		GameState.save_settings()
	)
	_modal_content.add_child(chk_fs)

	var chk_skip := CheckButton.new()
	chk_skip.text = "Pular animações de pacote, scan e contagem automaticamente"
	chk_skip.button_pressed = s.auto_skip_animations
	chk_skip.toggled.connect(func(on: bool) -> void:
		s.auto_skip_animations = on
		GameState.save_settings()
	)
	_modal_content.add_child(chk_skip)

	var btn_back := Button.new()
	btn_back.text = "Voltar"
	btn_back.pressed.connect(open_pause_menu)
	_modal_content.add_child(btn_back)


func _add_slider_row(label_text: String, initial: float, min_v: float, max_v: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_modal_content.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(280.0, 24.0)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 0.05
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(on_change)
	row.add_child(slider)


# --- Construção da HUD e Modal ---

func _build_hud() -> void:
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = UIThemeFactory.create_game_theme()
	add_child(_ui_root)

	# Nova HUD Retrô Moderna + Celular + Mochila [Tab] + Mapa [M]
	hud_overlay = CityHudOverlay.new()
	hud_overlay.name = "RetroCityHudOverlay"
	hud_overlay.city_hub = city_hub
	hud_overlay.visible = not use_legacy_hud
	hud_overlay.overlay_state_changed.connect(func(blocking: bool) -> void:
		if blocking:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			set_interact_prompt("")
			set_crosshair_visible(false)
		elif city_hub != null and not _modal_open:
			city_hub.recapture_mouse()
	)
	hud_overlay.sell_duplicate_car_requested.connect(func(car_id: String) -> void:
		_sell_duplicate_car(car_id)
	)
	hud_overlay.inspect_car_3d_requested.connect(func(car: CarData) -> void:
		open_car_inspect_3d(car)
	)
	_ui_root.add_child(hud_overlay)

	# Fallback de desenvolvimento da HUD antiga (oculto por padrão)
	_legacy_top_panel = PanelContainer.new()
	_legacy_top_panel.anchor_left = 0.0
	_legacy_top_panel.anchor_right = 1.0
	_legacy_top_panel.offset_left = 14.0
	_legacy_top_panel.offset_top = 10.0
	_legacy_top_panel.offset_right = -14.0
	_legacy_top_panel.offset_bottom = 60.0
	_legacy_top_panel.visible = use_legacy_hud
	_ui_root.add_child(_legacy_top_panel)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	_legacy_top_panel.add_child(top_row)

	_lbl_coins = Label.new()
	_lbl_coins.modulate = Color(1.0, 0.86, 0.3, 1.0)
	_lbl_coins.add_theme_font_size_override("font_size", 18)
	top_row.add_child(_lbl_coins)

	_lbl_collection = Label.new()
	_lbl_collection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_lbl_collection)

	var btn_album := Button.new()
	btn_album.text = "Álbum (Tab)"
	btn_album.pressed.connect(open_album)
	top_row.add_child(btn_album)

	var btn_menu := Button.new()
	btn_menu.text = "Menu (Esc)"
	btn_menu.pressed.connect(open_pause_menu)
	top_row.add_child(btn_menu)

	_legacy_obj_panel = PanelContainer.new()
	_legacy_obj_panel.anchor_left = 0.0
	_legacy_obj_panel.anchor_right = 1.0
	_legacy_obj_panel.offset_left = 14.0
	_legacy_obj_panel.offset_top = 66.0
	_legacy_obj_panel.offset_right = -14.0
	_legacy_obj_panel.offset_bottom = 102.0
	_legacy_obj_panel.visible = use_legacy_hud
	_ui_root.add_child(_legacy_obj_panel)

	_lbl_objective = Label.new()
	_lbl_objective.modulate = Color(0.84, 0.92, 1.0, 1.0)
	_legacy_obj_panel.add_child(_lbl_objective)

	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -280.0
	_toast_panel.offset_right = 280.0
	_toast_panel.offset_top = 24.0
	_toast_panel.offset_bottom = 66.0
	_toast_panel.z_index = 1
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_pill_cyan.png", 14, 16, 6))
	_toast_panel.visible = false
	_ui_root.add_child(_toast_panel)

	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_lbl_toast)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -240.0
	_prompt_panel.offset_right = 240.0
	_prompt_panel.offset_top = -66.0
	_prompt_panel.offset_bottom = -20.0
	_prompt_panel.add_theme_stylebox_override("panel", RetroHudTheme.make_ninepatch_style("frame_pill_purple.png", 14, 16, 6, RetroHudTheme.COL_NAVY, RetroHudTheme.COL_PURPLE))
	_prompt_panel.visible = false
	_ui_root.add_child(_prompt_panel)

	_lbl_prompt = Label.new()
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_prompt.add_theme_font_size_override("font_size", 17)
	_lbl_prompt.modulate = RetroHudTheme.COL_GOLD
	_prompt_panel.add_child(_lbl_prompt)

	_crosshair = ColorRect.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -2.5
	_crosshair.offset_right = 2.5
	_crosshair.offset_top = -2.5
	_crosshair.offset_bottom = 2.5
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.78)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_crosshair)


func _build_modal_shell() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.04, 0.08, 0.65)
	_modal_backdrop.visible = false
	_ui_root.add_child(_modal_backdrop)

	_modal_panel = PanelContainer.new()
	_modal_panel.anchor_left = 0.5
	_modal_panel.anchor_right = 0.5
	_modal_panel.anchor_top = 0.5
	_modal_panel.anchor_bottom = 0.5
	_modal_panel.offset_left = -430.0
	_modal_panel.offset_right = 430.0
	_modal_panel.offset_top = -295.0
	_modal_panel.offset_bottom = 295.0
	_modal_panel.visible = false
	_ui_root.add_child(_modal_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_modal_panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 22)
	_modal_title.modulate = Color(0.4, 0.88, 1.0, 1.0)
	root_vbox.add_child(_modal_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	_modal_content = VBoxContainer.new()
	_modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_modal_content)


func _open_modal(title: String) -> void:
	_modal_open = true
	if hud_overlay != null and hud_overlay.is_overlay_open():
		hud_overlay.close_overlay()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_anim_active = false
	_active_turntables.clear()
	_modal_backdrop.visible = true
	_modal_panel.visible = true
	_modal_title.text = title
	for child: Node in _modal_content.get_children():
		_modal_content.remove_child(child)
		child.queue_free()
	set_interact_prompt("")
	set_crosshair_visible(false)


func _add_modal_footer_close(label: String) -> void:
	var btn := Button.new()
	btn.text = label
	btn.pressed.connect(close_all_modals)
	_modal_content.add_child(btn)


func _show_post_race_banner_if_any() -> void:
	if GameState == null or GameState.last_race_report.is_empty():
		return
	var rep: Dictionary = GameState.last_race_report
	var won: bool = bool(rep.get("player_won", false))
	var placement: int = int(rep.get("player_placement", 2))
	var coins: int = int(rep.get("coins_earned", 0))
	var rival_name: String = str(rep.get("rival_name", "Rival"))
	var new_trophy: bool = bool(rep.get("earned_new_trophy", false))
	if won:
		var trophy_txt: String = " 🏆 Troféu na sua casa!" if new_trophy else ""
		show_toast("VITÓRIA em %s! +%d moedas%s" % [rival_name, coins, trophy_txt], Color(0.42, 0.96, 0.62, 1.0))
	else:
		show_toast("%dº lugar em %s · +%d moedas (progresso salvo)" % [placement, rival_name, coins], Color(1.0, 0.82, 0.45, 1.0))
	GameState.last_race_report.clear()
