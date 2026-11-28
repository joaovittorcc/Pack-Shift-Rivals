class_name CityUIController
extends CanvasLayer

## Controla toda a interface da cidade (HUD, Loja/Pacotes, Scanner, Álbum, Ficha do Rival e Pausa).

var city_hub: CityHubController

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

# Estado temporário da animação de abertura/scan
var _anim_active: bool = false
var _anim_elapsed: float = 0.0
var _anim_duration: float = 1.0
var _anim_bar: ProgressBar
var _anim_on_complete: Callable

# Estado da tela de seleção de loadout do rival
var _active_rival: RivalData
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


func set_interact_prompt(text: String) -> void:
	if _prompt_panel == null or _lbl_prompt == null:
		return
	_prompt_panel.visible = not text.is_empty() and not _modal_open
	_lbl_prompt.text = text


func set_crosshair_visible(is_visible: bool) -> void:
	if _crosshair != null:
		_crosshair.visible = is_visible and not _modal_open


func show_toast(text: String, color: Color = Color(0.85, 0.95, 1.0, 1.0)) -> void:
	if _toast_panel == null or _lbl_toast == null:
		return
	_lbl_toast.text = text
	_lbl_toast.modulate = color
	_toast_panel.visible = true
	_toast_timer = 3.5


func refresh_hud() -> void:
	if GameState == null or GameState.profile == null:
		return
	var prof: PlayerProfile = GameState.profile
	var total_cars: int = GameState.catalog.cars_list.size()
	var owned_unique: int = prof.owned_cars.size()
	var scanned_count: int = prof.get_scanned_car_ids().size()

	_lbl_coins.text = "MOEDAS: %d" % prof.coins
	_lbl_collection.text = "COLEÇÃO: %d/%d miniaturas (%d escaneadas)  |  Vitórias: %d" % [
		owned_unique,
		total_cars,
		scanned_count,
		prof.races_won,
	]

	# Orientação natural do loop M2
	if scanned_count == 0:
		_lbl_objective.text = "Objetivo: Vá até SUA CASA [E] para escanear sua miniatura (ou visite a LOJA para abrir pacotes)."
	elif prof.races_played == 0:
		_lbl_objective.text = "Objetivo: Vá até LUCAS NA ESQUINA [E] para disputar sua primeira corrida 1v1!"
	elif prof.get_unscanned_car_ids().size() > 0:
		_lbl_objective.text = "Dica: Você tem %d miniatura(s) nova(s) aguardando o SCANNER em casa!" % prof.get_unscanned_car_ids().size()
	else:
		_lbl_objective.text = "1ª Pessoa 3D: WASD Andar · Shift Correr · Mouse Olhar · E Interagir · Tab Álbum · Esc Pausa"


func close_all_modals() -> void:
	_anim_active = false
	_modal_open = false
	_modal_backdrop.visible = false
	_modal_panel.visible = false
	refresh_hud()
	if city_hub != null:
		city_hub.refresh_home_shelf()
		city_hub.recapture_mouse()


# --- 1. LOJA E ABERTURA DE PACOTES ---

func open_shop() -> void:
	_open_modal("LOJA MINIBOX — PACOTES")
	var intro := Label.new()
	intro.text = "Saldo atual: %d moedas. Escolha um pacote para comprar e abrir:" % GameState.profile.coins
	intro.modulate = Color(1.0, 0.88, 0.45, 1.0)
	_modal_content.add_child(intro)

	for pack: PackData in GameState.catalog.packs_list:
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
		show_toast(result.get("reason", "Compra recusada."), Color(1.0, 0.45, 0.4, 1.0))
		open_shop()
		return

	refresh_hud()
	if city_hub != null:
		city_hub.refresh_home_shelf()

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
	_anim_duration = 0.9
	_anim_on_complete = func() -> void: _show_pack_reveal(result)
	_anim_active = true


func _show_pack_reveal(result: Dictionary) -> void:
	var pack: PackData = result["pack"] as PackData
	_open_modal("REVELAÇÃO DO PACOTE")

	var items: Array = result.get("items", [])
	for raw_item: Variant in items:
		var item: Dictionary = raw_item as Dictionary
		var card_panel := PanelContainer.new()
		_modal_content.add_child(card_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card_panel.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(36.0, 48.0)
		swatch.color = item.get("color", Color.WHITE)
		row.add_child(swatch)

		var txt := Label.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rarity_str: String = str(item.get("rarity", "comum")).to_upper()
		if item.get("kind", "") == "car":
			var tag: String = "NOVO NA COLEÇÃO! (Vá ao Scanner em casa)" if item.get("is_new", false) else "DUPLICATA (×%d) · +%d moedas bônus" % [int(item.get("owned_count", 1)), int(item.get("duplicate_bonus", 0))]
			txt.text = "%s  ·  CLASSE %s  ·  [%s]\n%s" % [item["name"], item["car_class"], rarity_str, tag]
		else:
			txt.text = "CARTA: %s  ·  [%s]  ·  Estoque atual: ×%d\n%s" % [item["name"], rarity_str, int(item.get("new_stock", 1)), item.get("description", "")]
		txt.modulate = ContentCatalog.get_rarity_color(str(item.get("rarity", "comum")))
		row.add_child(txt)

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
	btn_shop.pressed.connect(open_shop)
	actions.add_child(btn_shop)

	var btn_close := Button.new()
	btn_close.text = "Fechar"
	btn_close.pressed.connect(close_all_modals)
	actions.add_child(btn_close)


# --- 2. COMPUTADOR E SCANNER EM CASA ---

func open_scanner() -> void:
	_open_modal("COMPUTADOR DE CASA — SCANNER DE MINIATURAS")
	var prof: PlayerProfile = GameState.profile

	var desc := Label.new()
	desc.text = "Coloque suas miniaturas físicas no scanner para desbloqueá-las permanentemente nas corridas digitais."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_content.add_child(desc)

	var unscanned: Array[String] = prof.get_unscanned_car_ids()
	if unscanned.is_empty():
		var ok_lbl := Label.new()
		ok_lbl.text = "Todas as suas miniaturas já foram escaneadas! Visite a Loja MiniBox para conseguir novos modelos."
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
			lbl.text = "%s  ·  Classe %s  ·  %s" % [car.display_name, car.car_class, car.rarity.capitalize()]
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
				car.display_name, car.car_class, car.rarity.capitalize(),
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
	_open_modal("ESCANEANDO: %s" % car.display_name.to_upper())

	var info := Label.new()
	info.text = "Digitalizando chassi, peso e telemetria para o simulador..."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.modulate = Color(0.35, 0.92, 1.0, 1.0)
	_modal_content.add_child(info)

	_anim_bar = ProgressBar.new()
	_anim_bar.min_value = 0.0
	_anim_bar.max_value = 100.0
	_anim_bar.value = 0.0
	_anim_bar.custom_minimum_size = Vector2(460.0, 28.0)
	_modal_content.add_child(_anim_bar)

	var skip := Button.new()
	skip.text = "Concluir Scan"
	skip.pressed.connect(func() -> void:
		_anim_active = false
		_finish_scan(car_id)
	)
	_modal_content.add_child(skip)

	_anim_elapsed = 0.0
	_anim_duration = 1.0
	_anim_on_complete = func() -> void: _finish_scan(car_id)
	_anim_active = true


func _finish_scan(car_id: String) -> void:
	var res: Dictionary = GameState.scan_car(car_id)
	var car: CarData = GameState.catalog.get_car(car_id)
	if res.get("ok", false) and car != null:
		show_toast("✓ %s digitalizado e pronto para correr!" % car.display_name, Color(0.4, 0.95, 0.72, 1.0))
	if city_hub != null:
		city_hub.refresh_home_shelf()
	refresh_hud()
	open_scanner()


# --- 3. ÁLBUM E INVENTÁRIO ---

func open_album() -> void:
	_open_modal("ÁLBUM DE MINIATURAS & ESTOQUE DE CARTAS")
	var prof: PlayerProfile = GameState.profile

	var car_hdr := Label.new()
	car_hdr.text = "MINIATURAS (%d/%d descobertas):" % [prof.owned_cars.size(), GameState.catalog.cars_list.size()]
	car_hdr.modulate = Color(0.45, 0.85, 1.0, 1.0)
	_modal_content.add_child(car_hdr)

	for car: CarData in GameState.catalog.cars_list:
		var owned: int = prof.get_car_count(car.id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_modal_content.add_child(row)

		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(20.0, 24.0)
		sw.color = car.body_color if owned > 0 else Color(0.22, 0.24, 0.28, 1.0)
		row.add_child(sw)

		var lbl := Label.new()
		if owned > 0:
			var scan_txt: String = "ESCANEADO" if prof.is_scanned(car.id) else "NÃO ESCANEADO"
			lbl.text = "%s (×%d) · Classe %s · %s · [%s] · V%.0f / A%.0f / C%.0f" % [
				car.display_name, owned, car.car_class, car.rarity.capitalize(),
				scan_txt, car.max_speed, car.acceleration, car.handling,
			]
			lbl.modulate = ContentCatalog.get_rarity_color(car.rarity)
		else:
			lbl.text = "???  ·  Classe %s  ·  %s  (ainda não descoberto)" % [car.car_class, car.rarity.capitalize()]
			lbl.modulate = Color(0.55, 0.58, 0.64, 1.0)
		row.add_child(lbl)

	var card_hdr := Label.new()
	card_hdr.text = "\nCARTAS CONSUMÍVEIS EM ESTOQUE:"
	card_hdr.modulate = Color(1.0, 0.78, 0.35, 1.0)
	_modal_content.add_child(card_hdr)

	for card: CardData in GameState.catalog.cards_list:
		var qty: int = prof.get_card_count(card.id)
		var lbl := Label.new()
		lbl.text = "• %s ×%d  (Classe %s · máx. %dx/corrida) — %s" % [
			card.display_name, qty, card.card_class, card.max_uses_per_race, card.description,
		]
		lbl.modulate = card.accent_color if qty > 0 else Color(0.55, 0.58, 0.64, 1.0)
		_modal_content.add_child(lbl)

	_add_modal_footer_close("Fechar Álbum (Esc)")


# --- 4. FICHA DO RIVAL + SELEÇÃO DE LOADOUT ---

func open_rival_challenge(rival_id: String) -> void:
	_active_rival = GameState.catalog.get_rival(rival_id)
	if _active_rival == null:
		return

	# Pré-seleciona o primeiro carro escaneado elegível e até 3 cartas em estoque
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
	var rival_car: CarData = GameState.catalog.get_car(rival.car_id)
	var track: TrackData = GameState.catalog.get_track(rival.track_id)

	_open_modal("DESAFIO 1v1 — %s" % rival.display_name.to_upper())

	# Ficha de inspeção do rival (Seção 58)
	var rival_box := PanelContainer.new()
	_modal_content.add_child(rival_box)
	var rival_info := VBoxContainer.new()
	rival_box.add_child(rival_info)

	var quote := Label.new()
	quote.text = rival.title_tagline
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.modulate = Color(1.0, 0.82, 0.62, 1.0)
	rival_info.add_child(quote)

	var r_card_names: Array[String] = []
	for cid: String in rival.card_ids:
		var c: CardData = GameState.catalog.get_card(cid)
		if c != null:
			r_card_names.append(c.display_name)

	var details := Label.new()
	details.text = "Pista: %s  |  Teto: ATÉ CLASSE %s\nCarrinho do Rival: %s (Classe %s · V%.0f / A%.0f / C%.0f)\nCartas do Rival: %s\nPrêmio: +%d moedas (Vitória)  ·  +%d moedas (Participação)" % [
		track.display_name if track != null else rival.track_id,
		rival.max_class,
		rival_car.display_name if rival_car != null else rival.car_id,
		rival_car.car_class if rival_car != null else "?",
		rival_car.max_speed if rival_car != null else 0.0,
		rival_car.acceleration if rival_car != null else 0.0,
		rival_car.handling if rival_car != null else 0.0,
		" | ".join(r_card_names),
		rival.win_reward,
		rival.participation_reward,
	]
	rival_info.add_child(details)

	# Seleção do carrinho escaneado
	var car_hdr := Label.new()
	car_hdr.text = "1. ESCOLHA SEU CARRINHO ESCANEADO (até Classe %s):" % rival.max_class
	car_hdr.modulate = Color(0.4, 0.86, 1.0, 1.0)
	_modal_content.add_child(car_hdr)

	var scanned_ids: Array[String] = GameState.profile.get_scanned_car_ids()
	if scanned_ids.is_empty():
		var warn := Label.new()
		warn.text = "Nenhum carrinho escaneado ainda! Volte à SUA CASA e passe uma miniatura no Scanner primeiro."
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
			var btn := Button.new()
			var selected: bool = (cid == _selected_car_id)
			btn.text = "%s%s (Cl.%s · V%.0f/A%.0f/C%.0f)" % [
				"▶ " if selected else "",
				car.display_name, car.car_class,
				car.max_speed, car.acceleration, car.handling,
			]
			btn.modulate = Color(0.4, 0.95, 0.72, 1.0) if selected else Color(0.86, 0.88, 0.92, 1.0)
			var captured_cid: String = cid
			btn.pressed.connect(func() -> void:
				_selected_car_id = captured_cid
				_render_rival_modal()
			)
			car_row.add_child(btn)

	# Seleção de até 3 cartas consumíveis
	var card_hdr := Label.new()
	card_hdr.text = "2. SUAS CARTAS (%d/3 equipadas — só consome se usar na pista):" % _selected_card_ids.size()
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
		btn.custom_minimum_size = Vector2(220.0, 56.0)
		btn.text = "%s%s ×%d\n%s" % [
			"[EQUIPADA] " if is_equipped else "",
			card.display_name,
			qty,
			"Sem estoque" if qty <= 0 else ("Clique para remover" if is_equipped else "Clique para equipar"),
		]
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
	var res: Dictionary = GameState.launch_race_against_rival(_active_rival, _selected_car_id, _selected_card_ids, return_pos)
	if not res.get("ok", false):
		var reasons: Array = res.get("reasons", [])
		_lbl_loadout_error.text = "Erro: " + " | ".join(reasons)


# --- 5. MENU DE PAUSA ---

func open_pause_menu() -> void:
	_open_modal("PAUSA")

	var btn_resume := Button.new()
	btn_resume.text = "Continuar na Cidade"
	btn_resume.custom_minimum_size = Vector2(280.0, 44.0)
	btn_resume.pressed.connect(close_all_modals)
	_modal_content.add_child(btn_resume)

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


# --- Construção da HUD e Modal ---

func _build_hud() -> void:
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 14.0
	top_panel.offset_top = 10.0
	top_panel.offset_right = -14.0
	top_panel.offset_bottom = 60.0
	add_child(top_panel)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	top_panel.add_child(top_row)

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

	# Faixa de objetivo/orientação
	var obj_panel := PanelContainer.new()
	obj_panel.anchor_left = 0.0
	obj_panel.anchor_right = 1.0
	obj_panel.offset_left = 14.0
	obj_panel.offset_top = 66.0
	obj_panel.offset_right = -14.0
	obj_panel.offset_bottom = 98.0
	add_child(obj_panel)

	_lbl_objective = Label.new()
	_lbl_objective.modulate = Color(0.84, 0.92, 1.0, 1.0)
	obj_panel.add_child(_lbl_objective)

	# Toast de notificação
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -280.0
	_toast_panel.offset_right = 280.0
	_toast_panel.offset_top = 108.0
	_toast_panel.offset_bottom = 148.0
	_toast_panel.visible = false
	add_child(_toast_panel)

	_lbl_toast = Label.new()
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_lbl_toast)

	# Prompt de interação [E]
	_prompt_panel = PanelContainer.new()
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -220.0
	_prompt_panel.offset_right = 220.0
	_prompt_panel.offset_top = -68.0
	_prompt_panel.offset_bottom = -20.0
	_prompt_panel.visible = false
	add_child(_prompt_panel)

	_lbl_prompt = Label.new()
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_prompt.add_theme_font_size_override("font_size", 18)
	_lbl_prompt.modulate = Color(1.0, 0.92, 0.45, 1.0)
	_prompt_panel.add_child(_lbl_prompt)

	# Mira central discreta para exploração em primeira pessoa
	_crosshair = ColorRect.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -3.0
	_crosshair.offset_right = 3.0
	_crosshair.offset_top = -3.0
	_crosshair.offset_bottom = 3.0
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.78)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)


func _build_modal_shell() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.04, 0.08, 0.65)
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	_modal_panel = PanelContainer.new()
	_modal_panel.anchor_left = 0.5
	_modal_panel.anchor_right = 0.5
	_modal_panel.anchor_top = 0.5
	_modal_panel.anchor_bottom = 0.5
	_modal_panel.offset_left = -390.0
	_modal_panel.offset_right = 390.0
	_modal_panel.offset_top = -270.0
	_modal_panel.offset_bottom = 270.0
	_modal_panel.visible = false
	add_child(_modal_panel)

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
	_anim_active = false
	_modal_open = true
	_modal_backdrop.visible = true
	_modal_panel.visible = true
	_modal_title.text = title
	for child: Node in _modal_content.get_children():
		child.queue_free()
	set_interact_prompt("")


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
	var coins: int = int(rep.get("coins_earned", 0))
	var rival_name: String = str(rep.get("rival_name", "Rival"))
	if won:
		show_toast("VITÓRIA sobre %s! +%d moedas (salvo automaticamente)" % [rival_name, coins], Color(0.42, 0.96, 0.62, 1.0))
	else:
		show_toast("Corrida contra %s concluída · +%d moedas de participação (salvo)" % [rival_name, coins], Color(1.0, 0.82, 0.45, 1.0))
	GameState.last_race_report.clear()
