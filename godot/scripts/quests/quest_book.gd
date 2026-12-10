class_name QuestBook
extends RefCounted
## Missões escritas do Pátio das Levas (M5). O estado de cada uma fica em
## GameState.quests: {"id", "title", "desc", "kind", "state", "stage", "done", "log"}.
## state: "ativa", "feita" ou "falhou". A missão pessoal da ficha também entra
## lá (kind "pessoal"), mas não tem texto aqui.

const KIND_LABELS: Dictionary[String, String] = {
	"principal": "Principal", "secundaria": "Secundária", "pessoal": "Pessoal", "gerada": "Ordem do quadro",
}

const QUESTS: Dictionary[String, Dictionary] = {
	"alistamento": {
		"title": "Alistamento", "kind": "principal",
		"desc": "A Companhia do Vau aceita qualquer um que respire. Dê seu nome ao Frei Odo, na mesa do toldo azul.",
		"stages": {},
		"done": "Seu nome está no livro da Companhia do Vau. Agora fugir é deserção, e desertor vai para a forca.",
	},
	"primeiras_licoes": {
		"title": "Primeiras lições", "kind": "principal",
		"desc": "O Sargento Gamell quer três coisas antes da marcha: equipamento do armeiro, um duelo com o Mestre Dagan sem fugir e a briga das levas. Depois, voltar e contar.",
		"stages": {"relatar": "Volte ao Sargento Gamell e conte o que aprendeu."},
		"done": "O sargento ouviu. Não disse se gostou.",
	},
	"licoes_de_sela": {
		"title": "Lições de sela", "kind": "secundaria",
		"desc": "O Bertram, cavalariço da companhia, emprestou o Castanho e uma lança de freixo. Quer ver três acertos em cheio na quintana e as três argolas na ponta da lança, no campo da liça, atrás da estrebaria.",
		"stages": {"relatar": "Volte ao Bertram, na estrebaria, e conte como foi."},
		"done": "O Bertram viu tudo da cerca. O Castanho continua da companhia, mas agora é você quem monta nele.",
	},
	"taxa_de_cama": {
		"title": "Taxa de cama", "kind": "secundaria",
		"desc": "O Cabo Tibald cobra dois cobres por semana de quem quer dormir no barracão. Quem não paga dorme na lama. Ou apanha dos irmãos Pell.",
		"stages": {
			"wim": "O Wim já pagou com os cobres que eram da mãe dele. Você prometeu pegar de volta.",
			"pensar": "Você disse ao Tibald que ia pensar. Ele não vai esperar muito.",
			"ameacou": "Você jogou o nome do sargento na cara do Tibald. Ele recuou. Por enquanto.",
			"apanhou": "Os irmãos Pell te largaram na lama. O Tibald riu. Ainda dá para contar ao sargento.",
		},
		"done": "",
	},
}

## Tarefas das "Primeiras lições" (flag no GameState → texto no diário).
const LESSONS: Array[Dictionary] = [
	{"flag": &"kit_levas", "text": "Pegar o equipamento na bancada do armeiro"},
	{"flag": &"duelo_aguentou", "text": "Duelar com o Mestre Dagan sem fugir"},
	{"flag": &"briga_aguentou", "text": "Entrar na briga das levas sem fugir"},
]


## M7: o que o Bertram quer ver no campo da liça (contadores no GameState).
const SADDLE_GOALS: Array[Dictionary] = [
	{"flag": &"sela_quintana", "need": 3, "text": "Acertar a quintana em cheio"},
	{"flag": &"sela_argolas", "need": 3, "text": "Levar argolas na ponta da lança"},
]


## Tarefas de uma missão para o diário: [{"text", "done"}] (vazio = sem tarefas).
static func tasks(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if id == "primeiras_licoes":
		for lesson: Dictionary in LESSONS:
			out.append({"text": lesson["text"], "done": GameState.get_flag(lesson["flag"], false) == true})
	elif not Orders.find(id).is_empty():
		var o: Dictionary = Orders.find(id)
		if o["kind"] == "caca":
			out.append({"text": "Achar os bandidos no trecho", "done": o.get("stage") == "vencido"})
		elif o["kind"] == "mantimentos":
			var item: StringName = StringName(String(o["item"]))
			var have: int = mini(GameState.inventory.count(item), int(o["qty"]))
			var label: String = "%s na mochila (%d de %d)" % [ItemCatalog.get_item(item).display_name, have, int(o["qty"])]
			out.append({"text": label, "done": have >= int(o["qty"])})
		var who: String = String(Orders.CONTACTS.get(StringName(String(o["to"])), "?"))
		out.append({"text": "Entregar a %s (até o dia %d)" % [who, int(o["deadline"])], "done": false})
	elif id == "licoes_de_sela":
		for goal: Dictionary in SADDLE_GOALS:
			var n: int = mini(int(GameState.get_flag(goal["flag"], 0)), int(goal["need"]))
			out.append({"text": "%s (%d de %d)" % [goal["text"], n, goal["need"]], "done": n >= int(goal["need"])})
	return out


static func has(id: String) -> bool:
	return QUESTS.has(id)


static func title(id: String) -> String:
	return String(QUESTS[id]["title"]) if QUESTS.has(id) else id


static func stage_text(id: String, stage: String) -> String:
	if not QUESTS.has(id):
		return ""
	var stages: Dictionary = QUESTS[id]["stages"]
	return String(stages.get(stage, ""))


# ---------------------------------------------------------------- regras do pátio

## Fim do duelo com o Dagan: aguentar conta, ganhar conta mais (só na primeira
## vez); fugir pesa contra sempre. O Dagan conta tudo ao sargento na cerveja.
static func on_duel(result: String) -> void:
	if result == "fugiu":
		GameState.add_merit(-2)
		Factions.change(&"companhia", -2)
		return
	if not GameState.get_flag(&"duelo_aguentou", false):
		GameState.set_flag(&"duelo_aguentou", true)
		GameState.add_merit(1)
	if result == "venceu" and not GameState.get_flag(&"duelo_venceu", false):
		GameState.set_flag(&"duelo_venceu", true)
		GameState.add_merit(2)
		Factions.change(&"companhia", 4)
	update_lessons()


static func on_brawl(result: String) -> void:
	if result == "fugiu":
		GameState.add_merit(-2)
		Factions.change(&"companhia", -4)
		return
	if not GameState.get_flag(&"briga_aguentou", false):
		GameState.set_flag(&"briga_aguentou", true)
		GameState.add_merit(1)
	if result == "venceu" and not GameState.get_flag(&"briga_venceu", false):
		GameState.set_flag(&"briga_venceu", true)
		GameState.add_merit(1)
		Factions.change(&"companhia", 5)
	update_lessons()


static func lessons_done() -> bool:
	for lesson: Dictionary in LESSONS:
		if GameState.get_flag(lesson["flag"], false) != true:
			return false
	return true


## As três tarefas feitas: hora de voltar ao sargento.
static func update_lessons() -> void:
	if GameState.quest_state("primeiras_licoes") == "ativa" and lessons_done():
		GameState.set_quest_stage("primeiras_licoes", "relatar")


# ---------------------------------------------------------------- campo da liça (M7)

## Um acerto na quintana (em cheio ou torto) ou uma argola na lança.
static func on_quintain(clean: bool) -> void:
	if clean:
		_count(&"sela_quintana")


## index = qual das três argolas. Cada uma conta uma vez só para a missão;
## levar a mesma de novo é só treino.
static func on_ring(index: int) -> void:
	var seen: StringName = StringName("sela_argola_%d" % index)
	if GameState.get_flag(seen, false):
		return
	GameState.set_flag(seen, true)
	_count(&"sela_argolas")


static func _count(flag: StringName) -> void:
	GameState.set_flag(flag, int(GameState.get_flag(flag, 0)) + 1)
	update_saddle()


static func saddle_done() -> bool:
	for goal: Dictionary in SADDLE_GOALS:
		if int(GameState.get_flag(goal["flag"], 0)) < int(goal["need"]):
			return false
	return true


## Tudo feito: hora de voltar ao Bertram.
static func update_saddle() -> void:
	var q: Dictionary = GameState.find_quest("licoes_de_sela")
	if not q.is_empty() and q["state"] == "ativa" and String(q.get("stage", "")) == "" and saddle_done():
		GameState.set_quest_stage("licoes_de_sela", "relatar")
