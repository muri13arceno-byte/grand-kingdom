class_name QuestBook
extends RefCounted
## Missões escritas do Pátio das Levas (M5). O estado de cada uma fica em
## GameState.quests: {"id", "title", "desc", "kind", "state", "stage", "done", "log"}.
## state: "ativa", "feita" ou "falhou". A missão pessoal da ficha também entra
## lá (kind "pessoal"), mas não tem texto aqui.

const KIND_LABELS: Dictionary[String, String] = {
	"principal": "Principal", "secundaria": "Secundária", "pessoal": "Pessoal",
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
