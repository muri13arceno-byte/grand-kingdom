extends Node
## Save/load com slots (M2). Cada slot é um arquivo JSON em user://saves/:
##   {"version": 1, "saved_at": <unix>, "sheet": {...}, "state": {...}}
## JSON e não .tres: um .tres pode carregar scripts, então um save trocado por
## outra pessoa poderia rodar código. A ficha continua sendo um Resource
## (CharacterSheet) dentro do jogo. Saves antigos passam por migrate().

signal saved(slot: String)
signal loaded(slot: String)

const VERSION: int = 1
const SLOTS: Array[String] = ["1", "2", "3"]
const AUTO: String = "auto"
const DEFAULT_DIR: String = "user://saves"

## Pasta dos saves (os testes trocam por uma pasta temporária).
var base_dir: String = DEFAULT_DIR
## Slot em uso: salvar de novo vai para ele.
var current_slot: String = ""


func all_slots() -> Array[String]:
	var out: Array[String] = [AUTO]
	out.append_array(SLOTS)
	return out


func is_valid_slot(slot: String) -> bool:
	return slot == AUTO or SLOTS.has(slot)


func slot_path(slot: String) -> String:
	return base_dir.path_join("slot_%s.json" % slot)


func has_save(slot: String) -> bool:
	return is_valid_slot(slot) and FileAccess.file_exists(slot_path(slot))


## Salva o GameState atual. Grava num arquivo temporário e troca no fim,
## para um save pela metade nunca apagar o anterior.
func save_slot(slot: String) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	if GameState.sheet == null:
		return ERR_UNCONFIGURED
	var err: Error = DirAccess.make_dir_recursive_absolute(base_dir)
	if err != OK:
		return err
	var data: Dictionary = {
		"version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"sheet": GameState.sheet.to_dict(),
		"state": GameState.to_dict(),
	}
	var tmp: String = slot_path(slot) + ".tmp"
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	err = DirAccess.rename_absolute(tmp, slot_path(slot))
	if err != OK:
		return err
	if slot != AUTO:
		current_slot = slot
	saved.emit(slot)
	return OK


func autosave() -> Error:
	return save_slot(AUTO)


## Lê o arquivo e devolve os dados já migrados ({} se não der).
func read_slot(slot: String) -> Dictionary:
	if not has_save(slot):
		return {}
	var text: String = FileAccess.get_file_as_string(slot_path(slot))
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	return migrate(json.data)


## Carrega o slot no GameState.
func load_slot(slot: String) -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		return ERR_FILE_CORRUPT
	var sheet_data: Variant = data.get("sheet", {})
	var state: Variant = data.get("state", {})
	if not sheet_data is Dictionary or not state is Dictionary:
		return ERR_FILE_CORRUPT
	GameState.from_dict(state, CharacterSheet.from_dict(sheet_data))
	current_slot = slot if slot != AUTO else current_slot
	loaded.emit(slot)
	return OK


## Resumo para a tela de carregar: nome, dia e data.
func slot_info(slot: String) -> Dictionary:
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		return {"exists": false}
	var sheet: CharacterSheet = CharacterSheet.from_dict(data.get("sheet", {}) if data.get("sheet") is Dictionary else {})
	var state: Dictionary = data.get("state", {}) if data.get("state") is Dictionary else {}
	var when: int = int(data.get("saved_at", 0)) if data.get("saved_at") is float or data.get("saved_at") is int else 0
	return {
		"exists": true,
		"name": sheet.full_name(),
		"day": int(state.get("day", 1)) if state.get("day") is float or state.get("day") is int else 1,
		"saved_at": Time.get_datetime_string_from_unix_time(when, true) if when > 0 else "",
	}


func delete_slot(slot: String) -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	if current_slot == slot:
		current_slot = ""
	return DirAccess.remove_absolute(slot_path(slot))


## Atualiza saves antigos, um passo por versão. Save de versão mais nova
## que o jogo volta vazio (não dá para ler com segurança).
static func migrate(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var version: int = int(out.get("version", 0)) if out.get("version") is float or out.get("version") is int else 0
	if version > VERSION:
		return {}
	if version < 1:
		out = _migrate_0_to_1(out)
	out["version"] = VERSION
	return out


## Versão 0 (protótipo sem número de versão): ficha em "character" e o
## estado solto na raiz.
static func _migrate_0_to_1(data: Dictionary) -> Dictionary:
	var state: Dictionary = {}
	for key: String in ["year", "day", "coins", "flags"]:
		if data.has(key):
			state[key] = data[key]
	return {
		"version": 1,
		"saved_at": data.get("saved_at", 0),
		"sheet": data.get("sheet", data.get("character", {})),
		"state": data.get("state", state),
	}
