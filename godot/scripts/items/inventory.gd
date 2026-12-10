class_name Inventory
extends RefCounted
## O que o jogador carrega: entradas com desgaste e quantidade, o equipamento
## (arma, escudo, cabeça, corpo), o peso e o preço do conserto.
## Entrada: {"uid": int, "id": String, "dur": float, "n": int, "name": String}
## ("name" só nos objetos soltos da origem, sem dado próprio).

signal changed

const SLOTS: Array[StringName] = [&"arma", &"escudo", &"cabeca", &"corpo"]
const SLOT_NAMES: Dictionary[StringName, String] = {&"arma": "Arma", &"escudo": "Escudo", &"cabeca": "Cabeça", &"corpo": "Corpo"}
## Capacidade (kg): base mais um tanto por ponto de Força.
const CAPACITY_BASE: float = 20.0
const CAPACITY_PER_FORCA: float = 4.0
## Conserto: fração do valor do item cobrada pelo desgaste todo (mínimo 1 cobre).
const REPAIR_RATE: float = 0.35

## Peso máximo (kg) que dá para carregar (escolha 4B do M4: além disso não pega).
## INF = sem limite (testes e ferramentas). O jogo põe capacity(forca).
var capacity_kg: float = INF
var entries: Array[Dictionary] = []
## Encaixe -> uid da entrada equipada.
var equipped: Dictionary[StringName, int] = {}
var _next_uid: int = 1


static func item_of(entry: Dictionary) -> ItemData:
	return ItemCatalog.get_item(StringName(String(entry.get("id", ""))))


static func entry_name(entry: Dictionary) -> String:
	var item: ItemData = item_of(entry)
	if item == null:
		return "?"
	if item.id == ItemCatalog.MISC_ID and not String(entry.get("name", "")).is_empty():
		return String(entry["name"])
	return item.display_name


## Inventário de começo: os pertences da origem, a espada de treino na mão e
## umas ataduras (todo recruta do Pátio ganha).
func fill_start(origin_items: Array) -> void:
	from_dict({})
	var cap: float = capacity_kg
	capacity_kg = INF  # o que se traz de casa entra sempre
	equip(add(&"espada_treino"))
	add(&"ataduras", 3)
	for text: Variant in origin_items:
		if text is String:
			add_origin_item(text)
	capacity_kg = cap


## Cabe mais n desse item sem passar do limite?
func can_carry(id: StringName, n: int = 1) -> bool:
	var item: ItemData = ItemCatalog.get_item(id)
	return item != null and total_weight() + item.weight * n <= capacity_kg + 0.001


## Acrescenta n itens. condition (0..1) = como o item chega (1 = novo).
## Retorna o uid da entrada (pilhas juntam na mesma entrada), ou -1 se o item
## não existe ou passaria do peso máximo.
func add(id: StringName, n: int = 1, condition: float = 1.0, misc_name: String = "") -> int:
	var item: ItemData = ItemCatalog.get_item(id)
	if item == null or n <= 0 or not can_carry(id, n):
		return -1
	if item.stackable:
		for e: Dictionary in entries:
			if e["id"] == String(id):
				e["n"] = int(e["n"]) + n
				changed.emit()
				return int(e["uid"])
	var uid: int = -1
	for i: int in (1 if item.stackable else n):
		var e: Dictionary = {"uid": _next_uid, "id": String(id), "dur": item.max_durability * clampf(condition, 0.0, 1.0),
			"n": n if item.stackable else 1}
		if not misc_name.is_empty():
			e["name"] = misc_name
		_next_uid += 1
		entries.append(e)
		uid = int(e["uid"])
	changed.emit()
	return uid


## Item da origem do personagem (texto da ficha).
func add_origin_item(text: String) -> int:
	var id: StringName = ItemCatalog.FROM_ORIGIN.get(text, ItemCatalog.MISC_ID)
	if id == ItemCatalog.MISC_ID:
		return add(id, 1, 1.0, text)
	# Coisa de família chega gasta.
	return add(id, 1, 0.55)


func get_entry(uid: int) -> Dictionary:
	for e: Dictionary in entries:
		if int(e["uid"]) == uid:
			return e
	return {}


func count(id: StringName) -> int:
	var total: int = 0
	for e: Dictionary in entries:
		if e["id"] == String(id):
			total += int(e["n"])
	return total


## Primeira entrada com esse id (-1 = não tem).
func find_uid(id: StringName) -> int:
	for e: Dictionary in entries:
		if e["id"] == String(id):
			return int(e["uid"])
	return -1


## Tira n de uma entrada (gasta uma atadura, larga um item). Desequipa se sumir.
func remove(uid: int, n: int = 1) -> bool:
	for i: int in entries.size():
		var e: Dictionary = entries[i]
		if int(e["uid"]) != uid:
			continue
		e["n"] = int(e["n"]) - n
		if int(e["n"]) <= 0:
			for s: StringName in equipped.keys():
				if equipped[s] == uid:
					equipped.erase(s)
			entries.remove_at(i)
		changed.emit()
		return true
	return false


## Usa uma unidade do primeiro item com esse id. Retorna false se não tiver.
func consume(id: StringName) -> bool:
	for e: Dictionary in entries:
		if e["id"] == String(id):
			return remove(int(e["uid"]), 1)
	return false


func equip(uid: int) -> bool:
	var e: Dictionary = get_entry(uid)
	if e.is_empty():
		return false
	var s: StringName = item_of(e).slot()
	if s == &"":
		return false
	equipped[s] = uid
	changed.emit()
	return true


func unequip(s: StringName) -> void:
	if equipped.erase(s):
		changed.emit()


func is_equipped(uid: int) -> bool:
	return equipped.values().has(uid)


## Entrada equipada no encaixe (vazio = nada).
func equipped_entry(s: StringName) -> Dictionary:
	return get_entry(equipped.get(s, -1))


func equipped_item(s: StringName) -> ItemData:
	var e: Dictionary = equipped_entry(s)
	return item_of(e) if not e.is_empty() else null


## Estado do item equipado (0..1; 1 também para quem não desgasta).
func condition(s: StringName) -> float:
	var e: Dictionary = equipped_entry(s)
	return entry_condition(e)


static func entry_condition(e: Dictionary) -> float:
	if e.is_empty():
		return 0.0
	var item: ItemData = item_of(e)
	if item == null or not item.has_durability():
		return 1.0
	return clampf(float(e["dur"]) / item.max_durability, 0.0, 1.0)


## Desgasta o item equipado. Retorna true se ele quebrou agora.
func wear(s: StringName, amount: float) -> bool:
	var e: Dictionary = equipped_entry(s)
	if e.is_empty() or amount <= 0.0:
		return false
	var item: ItemData = item_of(e)
	if item == null or not item.has_durability():
		return false
	var before: float = float(e["dur"])
	e["dur"] = maxf(before - amount, 0.0)
	changed.emit()
	return before > 0.0 and float(e["dur"]) <= 0.0


# ---------------------------------------------------------------- peso

func total_weight() -> float:
	var w: float = 0.0
	for e: Dictionary in entries:
		var item: ItemData = item_of(e)
		if item != null:
			w += item.weight * int(e["n"])
	return w


## Peso no corpo (armadura e escudo equipados): pesa no fôlego.
func worn_weight() -> float:
	var w: float = 0.0
	for s: StringName in [&"escudo", &"cabeca", &"corpo"]:
		var item: ItemData = equipped_item(s)
		if item != null:
			w += item.weight
	return w


static func capacity(forca: int) -> float:
	return CAPACITY_BASE + clampi(forca, 1, 10) * CAPACITY_PER_FORCA


func load_ratio(forca: int) -> float:
	return total_weight() / capacity(forca)


## Recuperação de fôlego pelo peso vestido (6 kg = 10% mais lenta).
static func regen_mult(worn: float) -> float:
	return clampf(1.0 - worn / 60.0, 0.5, 1.0)


# ---------------------------------------------------------------- conserto

static func repair_cost(e: Dictionary) -> int:
	var item: ItemData = item_of(e)
	if item == null or not item.has_durability():
		return 0
	var missing: float = 1.0 - entry_condition(e)
	if missing <= 0.001:
		return 0
	return maxi(int(ceil(item.value * REPAIR_RATE * missing)), 1)


func repair_all_cost() -> int:
	var total: int = 0
	for e: Dictionary in entries:
		total += repair_cost(e)
	return total


func repair_all() -> void:
	for e: Dictionary in entries:
		var item: ItemData = item_of(e)
		if item != null and item.has_durability():
			e["dur"] = item.max_durability
	changed.emit()


# ---------------------------------------------------------------- save

func to_dict() -> Dictionary:
	var eq: Dictionary = {}
	for s: StringName in equipped:
		eq[String(s)] = equipped[s]
	return {"entries": entries.duplicate(true), "equipped": eq, "next_uid": _next_uid}


## Lê do save. Itens que não existem mais no catálogo somem; valores ruins viram padrão.
func from_dict(data: Variant) -> void:
	entries.clear()
	equipped.clear()
	_next_uid = 1
	if not data is Dictionary:
		changed.emit()
		return
	var list: Variant = (data as Dictionary).get("entries", [])
	if list is Array:
		for raw: Variant in list:
			if not raw is Dictionary:
				continue
			var id: String = str(raw.get("id", ""))
			var item: ItemData = ItemCatalog.get_item(StringName(id))
			var uid: Variant = raw.get("uid", null)
			if item == null or not (uid is int or uid is float) or not get_entry(int(uid)).is_empty():
				continue
			var dur: Variant = raw.get("dur", item.max_durability)
			var n: Variant = raw.get("n", 1)
			var e: Dictionary = {"uid": int(uid), "id": id,
				"dur": clampf(float(dur) if (dur is int or dur is float) else item.max_durability, 0.0, item.max_durability),
				"n": maxi(int(n) if (n is int or n is float) else 1, 1)}
			if raw.get("name", null) is String:
				e["name"] = raw["name"]
			# Carta de uma ordem (despacho): de qual ordem ela é.
			if raw.get("order", null) is String:
				e["order"] = raw["order"]
			entries.append(e)
			_next_uid = maxi(_next_uid, int(uid) + 1)
	var eq: Variant = (data as Dictionary).get("equipped", {})
	if eq is Dictionary:
		for k: Variant in eq:
			var s: StringName = StringName(str(k))
			var v: Variant = eq[k]
			if not SLOTS.has(s) or not (v is int or v is float):
				continue
			var e: Dictionary = get_entry(int(v))
			if not e.is_empty() and item_of(e).slot() == s:
				equipped[s] = int(v)
	changed.emit()
