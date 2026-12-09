class_name DialogueData
extends Resource
## Uma conversa inteira com um NPC: pontos de entrada (o primeiro cuja condição
## passa), nós e o que cada lembrança do NPC quer dizer (para o diário).
## Escrita como dicionário em data/dialogues/*.gd e montada aqui em Resources.

@export var id: String = ""
## Id do NPC (memória e relação no GameState).
@export var npc: StringName = &""
@export var speaker: String = ""
## [{"if": [...], "node": id}]
@export var entries: Array[Dictionary] = []
@export var nodes: Dictionary = {}
## Chave da memória → frase para o diário ("Lembra que você ...").
@export var memories: Dictionary = {}


func node(node_id: String) -> DialogueNode:
	return nodes.get(node_id) as DialogueNode


static func from_dict(d: Dictionary) -> DialogueData:
	var data: DialogueData = DialogueData.new()
	data.id = String(d.get("id", ""))
	data.npc = StringName(d.get("npc", data.id))
	data.speaker = String(d.get("speaker", ""))
	for e: Variant in d.get("entries", []):
		data.entries.append((e as Dictionary).duplicate(true))
	var nodes: Dictionary = d.get("nodes", {})
	for node_id: String in nodes:
		var nd: Dictionary = nodes[node_id]
		var n: DialogueNode = DialogueNode.new()
		n.id = node_id
		n.speaker = String(nd.get("speaker", ""))
		n.text = String(nd.get("text", ""))
		n.alt = (nd.get("alt", {}) as Dictionary).duplicate()
		for cd: Variant in nd.get("choices", []):
			n.choices.append(_choice(cd as Dictionary))
		data.nodes[node_id] = n
	data.memories = (d.get("memories", {}) as Dictionary).duplicate()
	return data


static func _choice(cd: Dictionary) -> DialogueChoice:
	var c: DialogueChoice = DialogueChoice.new()
	c.text = String(cd.get("text", ""))
	c.alt = (cd.get("alt", {}) as Dictionary).duplicate()
	c.effects = _effects(cd.get("effects", []))
	c.fail_effects = _effects(cd.get("fail_effects", []))
	c.requires = PackedStringArray(cd.get("requires", []))
	c.why = String(cd.get("why", ""))
	var nx: Variant = cd.get("next", "")
	c.next = (nx as Array).duplicate(true) if nx is Array else String(nx)
	c.check = (cd.get("check", {}) as Dictionary).duplicate()
	c.reply = String(cd.get("reply", ""))
	return c


## [tipo, alvo, valor] → {"tipo", "alvo", "valor"} (GDD: cada fala tem lista de efeitos).
static func _effects(list: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in list:
		var a: Array = e
		out.append({"tipo": String(a[0]), "alvo": String(a[1]) if a.size() > 1 else "",
			"valor": a[2] if a.size() > 2 else 0})
	return out
