extends Node
## Save/load com slots (M2). Cada slot é um arquivo JSON em user://saves/:
##   {"version": 1, "saved_at": <unix>, "sheet": {...}, "state": {...}}
## JSON e não .tres: um .tres pode carregar scripts, então um save trocado por
## outra pessoa poderia rodar código. A ficha continua sendo um Resource
## (CharacterSheet) dentro do jogo. Saves antigos passam por migrate().

signal saved(slot: String)
signal loaded(slot: String)

const VERSION: int = 2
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


func backup_path(slot: String) -> String:
	return slot_path(slot) + ".bak"


## Existe arquivo no slot (mesmo que esteja quebrado).
func has_save(slot: String) -> bool:
	return is_valid_slot(slot) and (FileAccess.file_exists(slot_path(slot)) \
			or FileAccess.file_exists(backup_path(slot)))


## Salva o GameState atual. Grava num arquivo temporário e só troca se a
## gravação deu certo. O save antigo vira ".bak" durante a troca (no Windows o
## Godot apaga o destino antes de renomear), então sempre sobra um save inteiro.
## Um save de versão mais nova do jogo só é substituído com replace_newer
## (a tela pede confirmação); sem isso volta ERR_ALREADY_EXISTS.
func save_slot(slot: String, replace_newer: bool = false) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	if GameState.sheet == null:
		return ERR_UNCONFIGURED
	if is_newer(slot) and not replace_newer:
		return ERR_ALREADY_EXISTS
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
	var wrote: bool = file.store_string(JSON.stringify(data, "\t"))
	var write_err: Error = file.get_error()
	file.close()
	if not wrote or write_err != OK:
		DirAccess.remove_absolute(tmp)
		return write_err if write_err != OK else ERR_FILE_CANT_WRITE
	var path: String = slot_path(slot)
	var bak: String = backup_path(slot)
	if FileAccess.file_exists(path):
		err = DirAccess.rename_absolute(path, bak)
		if err != OK:
			DirAccess.remove_absolute(tmp)
			return err
	err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		if FileAccess.file_exists(bak):
			DirAccess.rename_absolute(bak, path)
		return err
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	if slot != AUTO:
		current_slot = slot
	saved.emit(slot)
	return OK


## O arquivo do slot é de uma versão do jogo mais nova que esta.
func is_newer(slot: String) -> bool:
	if not has_save(slot):
		return false
	var path: String = slot_path(slot)
	if not FileAccess.file_exists(path):
		path = backup_path(slot)
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return false
	var v: Variant = (json.data as Dictionary).get("version")
	return (v is float or v is int) and int(v) > VERSION


func autosave() -> Error:
	return save_slot(AUTO)


## Lê o arquivo e devolve os dados já migrados ({} se não der).
## Se a troca do arquivo parou no meio, lê o ".bak".
func read_slot(slot: String) -> Dictionary:
	if not has_save(slot):
		return {}
	var path: String = slot_path(slot)
	if not FileAccess.file_exists(path):
		path = backup_path(slot)
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	return migrate(json.data)


## Dados do slot só se der para carregar ({} se faltar ficha, nome ou estado).
func read_valid(slot: String) -> Dictionary:
	var data: Dictionary = read_slot(slot)
	return data if is_loadable(data) else {}


## Save completo: ficha com nome e estado, ambos dicionários.
static func is_loadable(data: Dictionary) -> bool:
	var sheet_data: Variant = data.get("sheet")
	var state: Variant = data.get("state")
	if not sheet_data is Dictionary or not state is Dictionary:
		return false
	if (sheet_data as Dictionary).is_empty():
		return false
	return not CharacterSheet.from_dict(sheet_data).first_name.strip_edges().is_empty()


## Carrega o slot no GameState.
func load_slot(slot: String) -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	var data: Dictionary = read_valid(slot)
	if data.is_empty():
		return ERR_FILE_CORRUPT
	GameState.from_dict(data["state"], CharacterSheet.from_dict(data["sheet"]))
	current_slot = slot if slot != AUTO else current_slot
	loaded.emit(slot)
	return OK


## Resumo para a tela de carregar: nome, dia e data. "exists" diz se há
## arquivo (dá para apagar); "valid" diz se dá para carregar.
func slot_info(slot: String) -> Dictionary:
	var data: Dictionary = read_valid(slot)
	if data.is_empty():
		return {"exists": has_save(slot), "valid": false, "newer": is_newer(slot)}
	var sheet: CharacterSheet = CharacterSheet.from_dict(data["sheet"])
	var state: Dictionary = data["state"]
	var when: int = int(data.get("saved_at", 0)) if data.get("saved_at") is float or data.get("saved_at") is int else 0
	return {
		"exists": true,
		"valid": true,
		"newer": false,
		"name": sheet.full_name(),
		"day": int(state.get("day", 1)) if state.get("day") is float or state.get("day") is int else 1,
		"saved_at": Time.get_datetime_string_from_unix_time(when, true) if when > 0 else "",
	}


## Texto curto do slot para os menus.
static func slot_label(slot_info: Dictionary) -> String:
	if slot_info.get("valid", false):
		return slot_info["name"]
	if slot_info.get("newer", false):
		return "save de versão mais nova do jogo"
	if slot_info.get("exists", false):
		return "save danificado"
	return "vazio"


func delete_slot(slot: String) -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	if current_slot == slot:
		current_slot = ""
	var err: Error = OK
	for path: String in [slot_path(slot), backup_path(slot), slot_path(slot) + ".tmp"]:
		if FileAccess.file_exists(path):
			var e: Error = DirAccess.remove_absolute(path)
			if e != OK:
				err = e
	return err


## Atualiza saves antigos, um passo por versão. Save de versão mais nova
## que o jogo volta vazio (não dá para ler com segurança).
static func migrate(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var version: int = int(out.get("version", 0)) if out.get("version") is float or out.get("version") is int else 0
	if version > VERSION:
		return {}
	if version < 1:
		out = _migrate_0_to_1(out)
	if version < 2:
		out = _migrate_1_to_2(out)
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


## Versão 1 (até o M3): pertences eram só nomes em "items". Viram o inventário
## do M4 (os mesmos pertences, mais a espada de treino e as ataduras do Pátio).
static func _migrate_1_to_2(data: Dictionary) -> Dictionary:
	var state: Variant = data.get("state", {})
	if not state is Dictionary:
		return data
	if not (state as Dictionary).has("inventory"):
		var inv: Inventory = Inventory.new()
		var items: Variant = state.get("items", [])
		inv.fill_start(items if items is Array else [])
		state["inventory"] = inv.to_dict()
	(state as Dictionary).erase("items")
	data["version"] = 2
	return data
