class_name CitySkyCharactersStaging
extends Node3D

## Plataforma flutuante TEMPORÁRIA no céu da cidade (city_hub_v3) exibindo os 23 novos personagens
## já animados e agrupados, pronta para ser removida/alocada quando cada NPC for para seu local final.

const STAGING_ALTITUDE: float = 14.0
const STAGING_ORIGIN: Vector3 = Vector3(0.0, STAGING_ALTITUDE, 0.0)


static func attach_to(parent: Node3D) -> CitySkyCharactersStaging:
	var staging := CitySkyCharactersStaging.new()
	staging.name = "TempSkyCharactersStaging_23"
	staging.position = STAGING_ORIGIN
	parent.add_child(staging)
	staging._build_platform()
	return staging


func _build_platform() -> void:
	var deck := MeshInstance3D.new()
	deck.name = "SkyDeck"
	var box := BoxMesh.new()
	box.size = Vector3(26.0, 0.25, 11.0)
	deck.mesh = box
	deck.position = Vector3(0.0, -0.125, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.19, 0.25, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.65
	deck.material_override = mat
	add_child(deck)

	var banner := Label3D.new()
	banner.text = "ELENCO PROVISÓRIO — 23 PERSONAGENS ANIMADOS (SKY SANDBOX)"
	banner.font_size = 64
	banner.pixel_size = 0.008
	banner.modulate = Color(1.0, 0.92, 0.45)
	banner.outline_size = 12
	banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	banner.position = Vector3(0.0, 3.6, -4.5)
	add_child(banner)

	var entries: Array[Dictionary] = CharacterRosterCatalog.get_all()
	var per_row: int = 12
	var spacing_x: float = 2.0
	var row_zs: Array[float] = [-2.2, 2.2]
	var default_anims: Array[String] = ["Idle", "Idle_Talking", "Idle", "Idle", "Idle_Talking"]

	for i: int in range(entries.size()):
		var info: Dictionary = entries[i]
		var scene_path: String = String(info["scene_path"])
		if not ResourceLoader.exists(scene_path):
			continue
		var ps: PackedScene = load(scene_path) as PackedScene
		if ps == null:
			continue

		var row_idx: int = 0 if i < per_row else 1
		var col_idx: int = i if row_idx == 0 else (i - per_row)
		var row_count: int = per_row if row_idx == 0 else (entries.size() - per_row)
		var px: float = (float(col_idx) - 0.5 * float(row_count - 1)) * spacing_x
		var pz: float = row_zs[row_idx]

		var inst: Node3D = ps.instantiate() as Node3D
		inst.position = Vector3(px, 0.0, pz)
		add_child(inst)
		if inst.has_method("play_anim"):
			inst.call("play_anim", default_anims[i % default_anims.size()], true, 0.0)

		var tag := Label3D.new()
		tag.text = String(info["display_name"])
		tag.font_size = 36
		tag.pixel_size = 0.0045
		tag.modulate = info["color"]
		tag.outline_size = 8
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(px, float(info["height_m"]) + 0.35, pz)
		add_child(tag)
