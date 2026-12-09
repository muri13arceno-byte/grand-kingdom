class_name ItemCatalog
extends RefCounted
## Todos os tipos de item do jogo (data/items/*.tres), por id.
## Coisas da origem do personagem que ainda não têm dado próprio (pão, odre...)
## viram itens soltos de 0,5 kg com o nome guardado na entrada do inventário.

const DIR: String = "res://data/items"
const MISC_ID: StringName = &"objeto"

static var _items: Dictionary[StringName, ItemData] = {}


static func get_item(id: StringName) -> ItemData:
	_load()
	return _items.get(id, null)


static func has(id: StringName) -> bool:
	_load()
	return _items.has(id)


static func all_ids() -> Array[StringName]:
	_load()
	var out: Array[StringName] = []
	out.assign(_items.keys())
	return out


## Item da origem (texto da ficha) para o id do catálogo, quando existe um.
const FROM_ORIGIN: Dictionary[String, StringName] = {
	"Espada velha da família": &"espada_velha",
	"Gibão de boa lã": &"gibao_la",
}


static func _load() -> void:
	if not _items.is_empty():
		return
	var dir: DirAccess = DirAccess.open(DIR)
	if dir == null:
		push_error("Pasta de itens não encontrada: %s" % DIR)
		return
	for f: String in dir.get_files():
		# No export os .tres viram .tres.remap.
		var file: String = f.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var item: ItemData = load(DIR.path_join(file)) as ItemData
		if item != null and item.id != &"":
			_items[item.id] = item
