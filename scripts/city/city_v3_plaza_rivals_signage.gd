class_name CityV3PlazaRivalsSignage
extends RefCounted

## Mural da Praça Central e sinalização visual por classe (B / A / S) das vagas de rivais (G5).
## Lê dinamicamente GameState.get_active_plaza_rivals() e GameState.profile.get_rival_record(id).

const SLOT_ZONE_LABELS: Array[String] = [
	"VAGA 1 · SUDESTE (FONTE)",
	"VAGA 2 · NORDESTE (PERGOLADO)",
	"VAGA 3 · OESTE (TERRAÇO)",
]


static func get_class_color(car_class: String) -> Color:
	match car_class.to_upper():
		"B":
			return Color(0.22, 0.72, 1.0, 1.0)
		"A":
			return Color(0.80, 0.42, 1.0, 1.0)
		"S":
			return Color(1.0, 0.78, 0.16, 1.0)
		_:
			return Color(1.0, 0.56, 0.24, 1.0)


static func format_record(rival_id: String) -> String:
	if GameState == null or GameState.profile == null:
		return "0V - 0D"
	var rec: Dictionary = GameState.profile.get_rival_record(rival_id)
	var wins: int = int(rec.get("wins", 0))
	var losses: int = int(rec.get("losses", 0))
	return "%dV - %dD" % [wins, losses]


static func build(
	parent: Node3D,
	plaza_v4: Node3D,
	sky_controller: DayNightSkyController,
	active_rivals: Array[RivalData]
) -> Node3D:
	var holder := Node3D.new()
	holder.name = "PlazaRivalsMuralAndBadges"
	parent.add_child(holder)

	_build_south_entry_mural(holder, sky_controller, active_rivals)
	if plaza_v4 != null:
		_build_rival_slot_class_badges(holder, plaza_v4, active_rivals)

	return holder


# --- 1. MURAL DE RIVAIS NA ENTRADA SUL DA PRAÇA ---

static func _build_south_entry_mural(
	parent: Node3D,
	sky_controller: DayNightSkyController,
	active_rivals: Array[RivalData]
) -> void:
	var mural := Node3D.new()
	mural.name = "MuralRivaisPracaSul"
	# Lado leste da alameda sul, voltado para quem entra pelo Portal Sul (caminho 100% livre)
	mural.position = Vector3(6.65, 0.27, 15.8)
	mural.rotation.y = -0.38
	parent.add_child(mural)

	var mat_stone: StandardMaterial3D = _make_mat(Color(0.74, 0.65, 0.53), 0.86)
	var mat_wood_dark: StandardMaterial3D = _make_mat(Color(0.28, 0.16, 0.08), 0.72)
	var mat_wood_warm: StandardMaterial3D = _make_mat(Color(0.54, 0.33, 0.16), 0.64)
	var mat_navy: StandardMaterial3D = _make_mat(Color(0.07, 0.09, 0.20), 0.58)
	var mat_card_bg: StandardMaterial3D = _make_mat(Color(0.11, 0.14, 0.27), 0.55)
	var mat_gold: StandardMaterial3D = _make_mat(Color(0.95, 0.72, 0.20), 0.30, 0.72)
	var mat_roof: StandardMaterial3D = _make_mat(Color(0.68, 0.18, 0.14), 0.78)
	var mat_lamp: StandardMaterial3D = _make_mat(Color(1.0, 0.82, 0.48), 0.25, 0.0, 3.0)
	if sky_controller != null:
		sky_controller.register_night_emissive_material(mat_lamp)

	# Pilares de madeira com zoco de pedra creme
	for sx: float in [-1.85, 1.85]:
		_add_box(mural, Vector3(sx, 0.20, 0.0), Vector3(0.36, 0.40, 0.36), mat_stone)
		_add_box(mural, Vector3(sx, 1.56, 0.0), Vector3(0.18, 2.75, 0.18), mat_wood_dark)

	# Moldura e painel principal azul-marinho (legível a longa distância)
	_add_box(mural, Vector3(0.0, 1.72, 0.0), Vector3(3.64, 1.92, 0.12), mat_wood_warm)
	_add_box(mural, Vector3(0.0, 1.72, 0.02), Vector3(3.46, 1.74, 0.12), mat_navy)
	_add_box(mural, Vector3(0.0, 2.66, 0.05), Vector3(3.68, 0.09, 0.16), mat_gold)
	_add_box(mural, Vector3(0.0, 0.78, 0.05), Vector3(3.68, 0.09, 0.16), mat_gold)

	# Telhadinho aconchegante de abrigo sobre o mural
	var roof_f: MeshInstance3D = _add_box(mural, Vector3(0.0, 2.94, 0.24), Vector3(4.18, 0.10, 0.68), mat_roof)
	roof_f.rotation.x = 0.32
	var roof_b: MeshInstance3D = _add_box(mural, Vector3(0.0, 2.94, -0.24), Vector3(4.18, 0.10, 0.68), mat_roof)
	roof_b.rotation.x = -0.32
	_add_box(mural, Vector3(0.0, 3.05, 0.0), Vector3(4.24, 0.11, 0.16), mat_wood_dark)

	# 2 Luminárias quentes iluminando o mural à noite
	for lx: float in [-1.05, 1.05]:
		_add_box(mural, Vector3(lx, 2.76, 0.24), Vector3(0.28, 0.06, 0.28), mat_wood_dark)
		_add_box(mural, Vector3(lx, 2.70, 0.28), Vector3(0.20, 0.07, 0.14), mat_lamp)

	if sky_controller != null:
		var ml := OmniLight3D.new()
		ml.name = "MuralNightGlow"
		ml.position = Vector3(0.0, 2.45, 0.85)
		ml.light_color = Color(1.0, 0.82, 0.50, 1.0)
		ml.omni_range = 6.5
		ml.shadow_enabled = false
		ml.distance_fade_enabled = true
		ml.distance_fade_begin = 34.0
		ml.distance_fade_length = 12.0
		mural.add_child(ml)
		sky_controller.register_mood_light(ml, 0.0, 1.95)

	# Cabeçalho do mural
	var day_num: int = GameState.profile.game_day if (GameState != null and GameState.profile != null) else 1
	_add_label(
		mural,
		"RIVALS CUP · MURAL DE RIVAIS (DIA %d)" % day_num,
		Vector3(0.0, 2.42, 0.105),
		40,
		0.0046,
		Color(1.0, 0.84, 0.28, 1.0),
		8
	)
	_add_label(
		mural,
		"DESAFIANTES ATIVOS NAS 3 VAGAS DA PRAÇA",
		Vector3(0.0, 2.22, 0.105),
		24,
		0.0040,
		Color(0.88, 0.92, 0.98, 1.0),
		5
	)

	# 3 Cartões lado a lado para as vagas B, A e S
	var slot_classes: Array[String] = ["B", "A", "S"]
	for i: int in range(3):
		var cx: float = (float(i) - 1.0) * 1.10
		var rival: RivalData = active_rivals[i] if i < active_rivals.size() else null
		var cls: String = rival.max_class if rival != null else slot_classes[i]
		var cls_col: Color = get_class_color(cls)
		var mat_cls: StandardMaterial3D = _make_mat(cls_col, 0.35, 0.15, 0.45)

		_add_box(mural, Vector3(cx, 1.48, 0.075), Vector3(1.00, 1.18, 0.04), mat_card_bg)
		_add_box(mural, Vector3(cx, 1.98, 0.095), Vector3(1.00, 0.22, 0.03), mat_cls)

		_add_label(
			mural,
			"CLASSE %s" % cls.to_upper(),
			Vector3(cx, 1.98, 0.125),
			34,
			0.0043,
			Color(0.06, 0.07, 0.12, 1.0),
			3
		)

		var r_name: String = rival.display_name.to_upper() if rival != null else "VAGA ABERTA"
		var car_name: String = ""
		var track_name: String = ""
		var rec_text: String = "0V - 0D"
		if rival != null and GameState != null and GameState.catalog != null:
			var car: CarData = GameState.catalog.get_car(rival.car_id)
			if car != null:
				car_name = car.display_name
			var trk: TrackData = GameState.catalog.get_track(rival.track_id)
			if trk != null:
				track_name = trk.display_name
			rec_text = format_record(rival.id)

		_add_label(
			mural,
			r_name,
			Vector3(cx, 1.72, 0.115),
			28,
			0.0040,
			Color(1.0, 0.97, 0.90, 1.0),
			6
		)
		var info_txt: String = "%s\n%s" % [car_name, track_name] if not car_name.is_empty() else "Aguardando desafiante"
		var info_lbl: Label3D = _add_label(
			mural,
			info_txt,
			Vector3(cx, 1.46, 0.115),
			20,
			0.0033,
			Color(0.86, 0.90, 0.96, 1.0),
			4
		)
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_lbl.width = 275.0
		_add_label(
			mural,
			"HISTÓRICO: %s" % rec_text,
			Vector3(cx, 1.14, 0.115),
			24,
			0.0038,
			cls_col.lightened(0.22),
			5
		)
		_add_label(
			mural,
			SLOT_ZONE_LABELS[i],
			Vector3(cx, 0.96, 0.115),
			17,
			0.0032,
			Color(0.76, 0.80, 0.88, 1.0),
			3
		)

	# Colisão física simples da estrutura do mural
	var body := StaticBody3D.new()
	body.name = "MuralCollider"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.9, 3.0, 0.55)
	col.shape = shape
	col.position = Vector3(0.0, 1.5, 0.0)
	body.add_child(col)
	mural.add_child(body)


# --- 2. IDENTIFICAÇÃO VISUAL DAS 3 VAGAS DE RIVAL POR CLASSE (B / A / S) ---

static func _build_rival_slot_class_badges(
	parent: Node3D,
	plaza_v4: Node3D,
	active_rivals: Array[RivalData]
) -> void:
	var slot_classes: Array[String] = ["B", "A", "S"]
	var mat_navy: StandardMaterial3D = _make_mat(Color(0.07, 0.09, 0.22), 0.52)
	var mat_iron: StandardMaterial3D = _make_mat(Color(0.10, 0.11, 0.14), 0.48, 0.50)

	for i: int in range(3):
		var slot: int = i + 1
		var ped_node: Node3D = plaza_v4.find_child("PEDESTAL_RIVAL_PRACA_%d" % slot, true, false) as Node3D
		var npc_node: Node3D = plaza_v4.find_child("RIVAL_PRACA_%d" % slot, true, false) as Node3D
		if ped_node == null:
			continue

		var ped_pos: Vector3 = ped_node.global_position
		var npc_pos: Vector3 = npc_node.global_position if npc_node != null else ped_pos + Vector3(-3.0, 0.0, 3.0)
		var rival: RivalData = active_rivals[i] if i < active_rivals.size() else null
		var cls: String = rival.max_class if rival != null else slot_classes[i]
		var cls_col: Color = get_class_color(cls)
		var mat_glow: StandardMaterial3D = _make_mat(cls_col, 0.24, 0.20, 1.65)
		var mat_accent: StandardMaterial3D = _make_mat(cls_col, 0.36, 0.25, 0.35)

		var slot_root := Node3D.new()
		slot_root.name = "RivalSlotClassBadge_%d_%s" % [slot, cls]
		parent.add_child(slot_root)

		# 1) Anel luminoso de classe em volta do pedestal giratório do carro
		var torus := TorusMesh.new()
		torus.inner_radius = 1.88
		torus.outer_radius = 2.02
		torus.rings = 32
		torus.ring_segments = 10
		var ring_mi := MeshInstance3D.new()
		ring_mi.name = "PedestalClassRing"
		ring_mi.mesh = torus
		ring_mi.position = Vector3(ped_pos.x, ped_pos.y - 0.04, ped_pos.z)
		ring_mi.material_override = mat_glow
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot_root.add_child(ring_mi)

		# 2) Arco/Totem elevado de classe atrás do pedestal (legível de longe na praça!)
		var to_npc: Vector3 = Vector3(npc_pos.x - ped_pos.x, 0.0, npc_pos.z - ped_pos.z)
		var forward_dir: Vector3 = to_npc.normalized() if to_npc.length_squared() > 0.01 else Vector3(-0.707, 0.0, 0.707)
		var back_pos: Vector3 = Vector3(ped_pos.x, 0.27, ped_pos.z) - forward_dir * 3.15
		var face_yaw: float = atan2(forward_dir.x, forward_dir.z)

		var sign_root := Node3D.new()
		sign_root.name = "ClassSignBoard_%s" % cls
		sign_root.position = back_pos
		sign_root.rotation.y = face_yaw
		slot_root.add_child(sign_root)

		# Dois postes de suporte + placa alta (4.25m) com separação limpa sobre o NPC
		for sx: float in [-1.22, 1.22]:
			_add_box(sign_root, Vector3(sx, 2.25, 0.0), Vector3(0.11, 4.50, 0.11), mat_iron)
		_add_box(sign_root, Vector3(0.0, 4.24, 0.0), Vector3(3.10, 1.22, 0.14), mat_accent)
		_add_box(sign_root, Vector3(0.0, 4.24, 0.0), Vector3(2.92, 1.06, 0.17), mat_navy)
		_add_box(sign_root, Vector3(0.0, 4.86, 0.0), Vector3(3.18, 0.12, 0.20), mat_glow)

		var r_name: String = rival.display_name.to_upper() if rival != null else "RIVAL %d" % slot
		var rec_str: String = format_record(rival.id) if rival != null else "0V - 0D"
		var title_line: String = "VAGA CLASSE %s" % cls.to_upper()
		var sub_line: String = "%s · %s" % [r_name, rec_str]

		# Letreiro dupla-face legível tanto de frente quanto do passeio atrás
		for side_z: float in [0.105, -0.105]:
			var l_cls: Label3D = _add_label(sign_root, title_line, Vector3(0.0, 4.46, side_z), 56, 0.0056, cls_col.lightened(0.18), 10)
			var l_sub: Label3D = _add_label(sign_root, sub_line, Vector3(0.0, 3.98, side_z), 34, 0.0046, Color(1.0, 0.97, 0.90, 1.0), 7)
			if side_z < 0.0:
				l_cls.rotation.y = PI
				l_sub.rotation.y = PI


# --- HELPERS ---

static func _make_mat(col: Color, rough: float = 0.7, metal: float = 0.0, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_energy
	return m


static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = size
	mi.mesh = bx
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 95.0
	parent.add_child(mi)
	return mi


static func _add_label(
	parent: Node3D,
	text_str: String,
	pos: Vector3,
	font_sz: int,
	px_size: float,
	col: Color,
	outline_sz: int
) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text_str
	lbl.position = pos
	lbl.font_size = font_sz
	lbl.pixel_size = px_size
	lbl.modulate = col
	lbl.outline_size = outline_sz
	lbl.outline_modulate = Color(0.03, 0.04, 0.08, 0.96)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.shaded = false
	lbl.visibility_range_end = 85.0
	parent.add_child(lbl)
	return lbl
