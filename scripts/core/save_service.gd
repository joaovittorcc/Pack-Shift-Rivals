class_name SaveService
extends RefCounted

## Serviço de persistência offline em user:// com escrita segura (tmp + backup).

const DEFAULT_SAVE_PATH: String = "user://save_v1.json"


static func save_profile(profile: PlayerProfile, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if profile == null:
		return {"ok": false, "reason": "Perfil nulo."}

	var json_text: String = JSON.stringify(profile.to_dict(), "\t")
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"

	var tmp_file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		return {"ok": false, "reason": "Falha ao abrir arquivo temporário de save."}
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	# Faz backup da versão anterior íntegra, se existir.
	if FileAccess.file_exists(path):
		var old_bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var bak_file := FileAccess.open(bak_path, FileAccess.WRITE)
		if bak_file != null:
			bak_file.store_buffer(old_bytes)
			bak_file.flush()
			bak_file.close()

	# Substitui o arquivo principal pelo temporário validado.
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_dst)
	var rename_err: Error = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		return {"ok": false, "reason": "Falha ao mover arquivo de save (erro %d)." % rename_err}

	return {"ok": true, "reason": "", "path": path}


static func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func load_profile(catalog: ContentCatalog, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var primary: Dictionary = _try_read_json(path)
	if primary.get("ok", false):
		var prof: PlayerProfile = PlayerProfile.from_dict(primary["data"], catalog)
		return {"ok": true, "profile": prof, "from_backup": false, "reason": ""}

	var bak_path: String = path + ".bak"
	var backup: Dictionary = _try_read_json(bak_path)
	if backup.get("ok", false):
		var prof_bak: PlayerProfile = PlayerProfile.from_dict(backup["data"], catalog)
		return {"ok": true, "profile": prof_bak, "from_backup": true, "reason": "Recuperado do backup."}

	return {"ok": false, "profile": null, "from_backup": false, "reason": primary.get("reason", "Save inexistente.")}


static func delete_save(path: String = DEFAULT_SAVE_PATH) -> void:
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "Arquivo não encontrado."}
	var text: String = FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return {"ok": false, "reason": "Arquivo vazio."}
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "JSON inválido ou corrompido."}
	return {"ok": true, "data": parsed as Dictionary}
