class_name DialogueLibrary
extends RefCounted
## Todas as conversas do jogo, montadas uma vez a partir de data/dialogues/*.gd.

const SOURCES: Array[Script] = [
	preload("res://data/dialogues/frei_odo.gd"),
	preload("res://data/dialogues/gamell.gd"),
	preload("res://data/dialogues/tibald.gd"),
	preload("res://data/dialogues/wim.gd"),
	preload("res://data/dialogues/ansel.gd"),
	preload("res://data/dialogues/edric.gd"),
	preload("res://data/dialogues/gunilde.gd"),
	preload("res://data/dialogues/orrin.gd"),
	preload("res://data/dialogues/bertram.gd"),
	preload("res://data/dialogues/yesun.gd"),
	preload("res://data/dialogues/hanne.gd"),
	preload("res://data/dialogues/corvin.gd"),
	preload("res://data/dialogues/haskel.gd"),
]

## Lembranças de NPCs sem conversa própria (ou comuns a todos).
const EXTRA_MEMORIES: Dictionary = {
	"dagan": {"arrogante": "Ficou sabendo que você o chamou de caolho."},
	"*": {"crime": "Viu você cometer um crime no acampamento."},
}

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		for src: Script in SOURCES:
			var d: Dictionary = src.get_script_constant_map()["DATA"]
			var data: DialogueData = DialogueData.from_dict(d)
			_all[data.id] = data
	return _all


static func get_dialogue(id: String) -> DialogueData:
	return all().get(id) as DialogueData


## Frase do diário para uma lembrança de um NPC ("" = sem texto).
static func memory_text(npc: StringName, key: String) -> String:
	for data: DialogueData in all().values():
		if data.npc == npc and data.memories.has(key):
			return DialogueRunner.fill(String(data.memories[key]), GameState.sheet)
	for group: String in [String(npc), "*"]:
		var extra: Dictionary = EXTRA_MEMORIES.get(group, {})
		if extra.has(key):
			return String(extra[key])
	return ""
