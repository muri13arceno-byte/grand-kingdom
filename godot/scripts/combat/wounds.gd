class_name Wounds
extends RefCounted
## Ferimentos de um lutador: sangramento, ossos quebrados, infecção e cura.
## Ferida: {"kind": corte|perfuracao|contusao|fratura, "part": cabeca|tronco|braco|perna,
##   "grave": bool, "bleed": float (vida/s), "bandaged": bool, "treated": bool,
##   "infection": 0..1, "heal": 0..1}
## Ferida grave que sara deixa cicatriz para sempre (healed devolve a lista).
## Os números ficam aqui e em constantes, para os testes e o balanceamento.

signal changed

const PARTS: Array[StringName] = [&"cabeca", &"tronco", &"braco", &"perna"]
const PART_NAMES: Dictionary[StringName, String] = {&"cabeca": "cabeça", &"tronco": "tronco", &"braco": "braço", &"perna": "perna"}
const KIND_NAMES: Dictionary[StringName, String] = {&"corte": "Corte", &"perfuracao": "Perfuração",
	&"contusao": "Contusão", &"fratura": "Osso quebrado"}

## Golpe abaixo disto (dano) não abre ferida.
const MIN_DAMAGE: int = 6
## Fração da vida máxima a partir da qual a ferida é grave (por tipo).
const GRAVE_CUT: float = 0.25
const GRAVE_PIERCE: float = 0.22
const FRACTURE: float = 0.22
## Sangramento por ponto de dano (vida por segundo). Grave sangra o dobro e não para sozinho.
const BLEED_CUT: float = 0.025
const BLEED_PIERCE: float = 0.015
## Corte leve para de sangrar sozinho (meia-vida em segundos).
const LIGHT_BLEED_HALF_LIFE: float = 12.0
## Tempo para sarar (s de jogo): leve sozinho; grave só depois de tratado.
const HEAL_LIGHT: float = 180.0
const HEAL_BRUISE: float = 90.0
const HEAL_GRAVE: float = 600.0
## Infecção: ferida aberta grave sem tratamento chega a 1 (febre) nisto (s).
const INFECT_TIME: float = 480.0
## Preço da curandeira (cobres) por ferida.
const PRICE_FRACTURE: int = 6
const PRICE_INFECTION: int = 4
const PRICE_GRAVE: int = 3

var list: Array[Dictionary] = []


## Onde o golpe pegou pela direção (roll 0..1, sorteado por quem chama).
static func part_for(dir: int, roll: float) -> StringName:
	match dir:
		CombatRules.Dir.UP:
			return &"cabeca" if roll < 0.5 else (&"braco" if roll < 0.8 else &"tronco")
		CombatRules.Dir.DOWN:
			return &"tronco" if roll < 0.6 else &"perna"
	if roll < 0.15:
		return &"cabeca"
	return &"braco" if roll < 0.5 else (&"tronco" if roll < 0.85 else &"perna")


## A ferida que um golpe abre (vazio = só dor, sem ferida).
static func make(type: CombatRules.DmgType, amount: int, part: StringName, max_health: float) -> Dictionary:
	if amount < MIN_DAMAGE:
		return {}
	var frac: float = amount / maxf(max_health, 1.0)
	var w: Dictionary = {"kind": &"contusao", "part": part, "grave": false, "bleed": 0.0,
		"bandaged": false, "treated": false, "infection": 0.0, "heal": 0.0}
	match type:
		CombatRules.DmgType.CUT:
			w["kind"] = &"corte"
			w["grave"] = frac >= GRAVE_CUT
			w["bleed"] = amount * BLEED_CUT
		CombatRules.DmgType.PIERCE:
			w["kind"] = &"perfuracao"
			w["grave"] = frac >= GRAVE_PIERCE
			w["bleed"] = amount * BLEED_PIERCE
		CombatRules.DmgType.BLUNT:
			if frac >= FRACTURE and (part == &"braco" or part == &"perna"):
				w["kind"] = &"fratura"
				w["grave"] = true
			else:
				w["grave"] = frac >= FRACTURE
	if w["grave"]:
		w["bleed"] = float(w["bleed"]) * 2.0
	return w


## "no braço", "na cabeça".
static func part_phrase(part: StringName) -> String:
	return ("na %s" if part == &"cabeca" or part == &"perna" else "no %s") % PART_NAMES.get(part, "corpo")


static func describe(w: Dictionary) -> String:
	var text: String = "%s %s%s" % [KIND_NAMES.get(StringName(w["kind"]), "?"),
		"grave " if w["grave"] else "", part_phrase(StringName(w["part"]))]
	var notes: PackedStringArray = []
	if is_bleeding(w):
		notes.append("sangrando")
	elif w["bandaged"]:
		notes.append("enfaixado")
	if float(w["infection"]) >= 1.0:
		notes.append("infeccionado, febre")
	elif float(w["infection"]) > 0.25:
		notes.append("infeccionando")
	if w["treated"]:
		notes.append("tratado")
	if w["grave"] and not w["treated"]:
		notes.append("não sara sem tratamento")
	return text + (" (%s)" % ", ".join(notes) if not notes.is_empty() else "")


static func is_bleeding(w: Dictionary) -> bool:
	return not w["bandaged"] and float(w["bleed"]) > 0.01


static func is_open(w: Dictionary) -> bool:
	return w["kind"] == &"corte" or w["kind"] == &"perfuracao"


func add(w: Dictionary) -> void:
	if w.is_empty():
		return
	list.append(w)
	changed.emit()


func clear() -> void:
	list.clear()
	changed.emit()


## Vida perdida por segundo com o sangramento.
func bleed_rate() -> float:
	var total: float = 0.0
	for w: Dictionary in list:
		if is_bleeding(w):
			total += float(w["bleed"])
	return total


func has(kind: StringName, part: StringName = &"") -> bool:
	for w: Dictionary in list:
		if w["kind"] == kind and (part == &"" or w["part"] == part):
			return true
	return false


## A fratura que mais pesa nesse membro: uma sem tratar vale mais que uma tratada.
func _fracture(part: StringName) -> Dictionary:
	var found: Dictionary = {}
	for w: Dictionary in list:
		if w["kind"] == &"fratura" and w["part"] == part:
			if not w["treated"]:
				return w
			found = w
	return found


## Braço quebrado: bate mais fraco e mais devagar (menos se estiver tratado).
func arm_mult() -> float:
	var f: Dictionary = _fracture(&"braco")
	if f.is_empty():
		return 1.0
	return 0.85 if f["treated"] else 0.7


## Perna quebrada: anda devagar e não corre.
func leg_mult() -> float:
	var f: Dictionary = _fracture(&"perna")
	if f.is_empty():
		return 1.0
	return 0.8 if f["treated"] else 0.55


func can_sprint() -> bool:
	return _fracture(&"perna").is_empty()


func fever() -> float:
	var worst: float = 0.0
	for w: Dictionary in list:
		worst = maxf(worst, float(w["infection"]))
	return worst


## Fôlego máximo: febre e pancada grave na cabeça tiram fôlego.
func stamina_mult() -> float:
	var m: float = 1.0 - clampf((fever() - 0.5) * 2.0, 0.0, 1.0) * 0.35
	for w: Dictionary in list:
		if w["part"] == &"cabeca" and w["grave"] and not w["treated"]:
			m -= 0.1
			break
	return m


## Até onde a vida volta sozinha: cada ferida grave sem tratamento e a febre tiram um pedaço.
func health_cap(max_health: float) -> float:
	var cap: float = max_health
	for w: Dictionary in list:
		if w["grave"] and not w["treated"]:
			cap -= max_health * 0.12
	if fever() >= 1.0:
		cap -= max_health * 0.25
	return clampf(cap, max_health * 0.25, max_health)


## Passa o tempo: corte leve para de sangrar, ferida aberta infecciona, ferida sara.
## Retorna as feridas graves que saram (viram cicatriz).
func tick(delta: float) -> Array[Dictionary]:
	var healed: Array[Dictionary] = []
	var dirty: bool = false
	for i: int in range(list.size() - 1, -1, -1):
		var w: Dictionary = list[i]
		if not w["grave"] and float(w["bleed"]) > 0.0:
			w["bleed"] = float(w["bleed"]) * pow(0.5, delta / LIGHT_BLEED_HALF_LIFE)
			if float(w["bleed"]) < 0.01:
				w["bleed"] = 0.0
				dirty = true
		if is_open(w) and w["grave"] and not w["treated"] and float(w["infection"]) < 1.0:
			var rate: float = (0.5 if w["bandaged"] else 1.0) / INFECT_TIME
			var before: float = float(w["infection"])
			w["infection"] = minf(before + rate * delta, 1.0)
			if int(before * 4.0) != int(float(w["infection"]) * 4.0):
				dirty = true
		var time: float = HEAL_GRAVE if w["grave"] else (HEAL_BRUISE if w["kind"] == &"contusao" else HEAL_LIGHT)
		# Grave sem tratamento não sara; aberta ainda sangrando também não.
		if (w["grave"] and not w["treated"]) or is_bleeding(w):
			continue
		w["heal"] = float(w["heal"]) + delta / time
		if float(w["heal"]) >= 1.0:
			list.remove_at(i)
			dirty = true
			if w["grave"]:
				healed.append(w)
	if dirty:
		changed.emit()
	return healed


## Enfaixa a ferida que mais sangra. Retorna false se nenhuma sangra.
func bandage() -> bool:
	var worst: Dictionary = {}
	for w: Dictionary in list:
		if is_bleeding(w) and (worst.is_empty() or float(w["bleed"]) > float(worst["bleed"])):
			worst = w
	if worst.is_empty():
		return false
	worst["bandaged"] = true
	changed.emit()
	return true


## Preço para a curandeira tratar tudo o que precisa (0 = nada a tratar).
func treat_cost() -> int:
	var total: int = 0
	for w: Dictionary in list:
		if w["treated"]:
			continue
		if w["kind"] == &"fratura":
			total += PRICE_FRACTURE
		elif w["grave"]:
			total += PRICE_GRAVE
		if float(w["infection"]) > 0.0:
			total += PRICE_INFECTION
	return total


## A curandeira limpa, enfaixa, põe tala e tira a infecção.
func treat_all() -> void:
	for w: Dictionary in list:
		if w["grave"] or float(w["infection"]) > 0.0:
			w["treated"] = true
			w["bandaged"] = true
			w["infection"] = 0.0
		elif is_bleeding(w):
			w["bandaged"] = true
	changed.emit()


# ---------------------------------------------------------------- save

func to_array() -> Array:
	var out: Array = []
	for w: Dictionary in list:
		var d: Dictionary = w.duplicate()
		d["kind"] = String(w["kind"])
		d["part"] = String(w["part"])
		out.append(d)
	return out


func from_array(data: Variant) -> void:
	list.clear()
	if data is Array:
		for raw: Variant in data:
			if not raw is Dictionary:
				continue
			var kind: StringName = StringName(str(raw.get("kind", "")))
			var part: StringName = StringName(str(raw.get("part", "")))
			if not KIND_NAMES.has(kind) or not PARTS.has(part):
				continue
			list.append({"kind": kind, "part": part, "grave": raw.get("grave", false) == true,
				"bleed": maxf(_num(raw.get("bleed")), 0.0), "bandaged": raw.get("bandaged", false) == true,
				"treated": raw.get("treated", false) == true, "infection": clampf(_num(raw.get("infection")), 0.0, 1.0),
				"heal": clampf(_num(raw.get("heal")), 0.0, 1.0)})
	changed.emit()


static func _num(v: Variant) -> float:
	return float(v) if v is int or v is float else 0.0
