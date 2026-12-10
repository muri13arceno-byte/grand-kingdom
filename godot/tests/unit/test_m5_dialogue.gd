extends TestCase
## Testes do M5: conversas (sempre 4 falas, ícones saem dos efeitos, cadeados,
## variações pela ficha), missões, diário, mérito e patente, memória dos NPCs.

const KNOWN_HEADS: Array[String] = ["quest", "flag", "mem", "rel", "skill", "temp", "faith", "class",
	"kingdom", "reason", "sex", "secret", "craft", "merit", "rank", "coins",
	"rep", "season", "weather", "aberto", "noite", "cabe", "estoque"]


func before_each() -> void:
	GameState.reset()
	GameState.start_new_game(CharacterOptions.murilo())


func after_each() -> void:
	GameState.reset()
	await tree.process_frame


func _conds_of(list: Variant) -> Array[String]:
	var out: Array[String] = []
	for c: Variant in list:
		out.append(String(c))
	return out


## GDD: "um teste headless falha se algum ponto de escolha não tiver exatamente 4 falas".
func test_every_choice_point_has_exactly_four_lines() -> void:
	var all: Dictionary = DialogueLibrary.all()
	check(all.size() >= 6, "conversas carregadas: %d" % all.size())
	for id: String in all:
		var data: DialogueData = all[id]
		check(not data.nodes.is_empty(), "%s sem nós" % id)
		for node_id: String in data.nodes:
			var n: DialogueNode = data.node(node_id)
			check_eq(n.choices.size(), 4, "%s/%s falas:" % [id, node_id])


func test_dialogue_data_is_consistent() -> void:
	for id: String in DialogueLibrary.all():
		var data: DialogueData = DialogueLibrary.get_dialogue(id)
		var conds: Array[String] = []
		for e: Dictionary in data.entries:
			check(data.nodes.has(String(e["node"])), "%s: entrada para nó que não existe: %s" % [id, e["node"]])
			conds.append_array(_conds_of(e.get("if", [])))
		check(not data.entries.back().has("if"), "%s: a última entrada deve valer sempre" % id)
		for node_id: String in data.nodes:
			var n: DialogueNode = data.node(node_id)
			check(not n.text.is_empty(), "%s/%s sem texto" % [id, node_id])
			for c: DialogueChoice in n.choices:
				var where: String = "%s/%s \"%s\"" % [id, node_id, c.text.left(30)]
				check(not c.text.is_empty(), "%s: fala vazia" % where)
				conds.append_array(_conds_of(c.requires))
				var targets: Array[String] = []
				if c.next is Array:
					for opt: Dictionary in c.next:
						targets.append(String(opt["node"]))
						conds.append_array(_conds_of(opt.get("if", [])))
				elif not String(c.next).is_empty():
					targets.append(String(c.next))
				if not c.check.is_empty():
					targets.append(String(c.check.get("fail", "")))
					check(CharacterOptions.SKILLS.has(StringName(c.check.get("skill", ""))), "%s: habilidade do teste" % where)
				for t: String in targets:
					check(t.is_empty() or data.nodes.has(t), "%s: próximo nó não existe: %s" % [where, t])
				for e: Dictionary in c.effects + c.fail_effects:
					check(DialogueEffects.TYPES.has(e["tipo"]), "%s: efeito desconhecido %s" % [where, e["tipo"]])
					if e["tipo"] == "missao":
						check(QuestBook.has(e["alvo"]), "%s: missão desconhecida %s" % [where, e["alvo"]])
					if e["tipo"] == "mem":
						check(not DialogueLibrary.memory_text(StringName(e["alvo"]), str(e["valor"])).is_empty(),
							"%s: lembrança sem texto %s:%s" % [where, e["alvo"], e["valor"]])
					if e["tipo"] == "briga":
						check(LevasCamp.FIGHTS.has(e["alvo"]), "%s: briga desconhecida %s" % [where, e["alvo"]])
				if not c.requires.is_empty() and c.why.is_empty():
					for cond: String in c.requires:
						check(not DialogueCond.lock_reason(cond).is_empty(), "%s: cadeado sem motivo para %s" % [where, cond])
		for cond: String in conds:
			var head: String = cond.trim_prefix("!").get_slice(":", 0)
			for op: String in [">=", "<=", ">", "<", "="]:
				head = head.get_slice(op, 0)
			check(KNOWN_HEADS.has(head), "%s: condição desconhecida %s" % [id, cond])


func test_icons_come_from_effects() -> void:
	var c: DialogueChoice = DialogueData._choice({"text": "x", "effects": [
		["rep", "valdoria", 12], ["mem", "wim", "prometeu"], ["rel", "wim", -1], ["briga", "pell", 0],
		["moedas", "", -2], ["missao", "taxa_de_cama", "comeca"], ["fe", "", 1], ["crime", "gamell", 1],
		["depois", "x", 0], ["marca", "y", 0], ["merito", "", 2], ["flag", "z", true]],
		"check": {"skill": "fala", "dc": 20, "fail": ""}})
	var icons: Array[Dictionary] = DialogueEffects.icons(c)
	var kinds: Array[String] = []
	for i: Dictionary in icons:
		kinds.append(String(i["kind"]))
		check(not String(i["tip"]).is_empty(), "ícone %s sem texto" % i["kind"])
	check_eq(kinds, ["brasao", "olho", "rosto", "espadas", "moeda", "pergaminho", "chama", "testemunha",
		"ampulheta", "coroa", "divisa", "livro"], "ícones:")
	check_eq(int(icons[0]["dir"]), 1, "reputação sobe")
	check_eq(int(icons[0]["size"]), 3, "reputação grande = 3 setas")
	check_eq(int(icons[2]["dir"]), -1, "relação desce")
	check_eq(int(icons[2]["size"]), 1, "relação pequena = 1 seta")
	check(String(icons[11]["tip"]).contains("Fala"), "livro diz a habilidade")
	# Fala sem efeito nenhum: sem ícone.
	check(DialogueEffects.icons(DialogueData._choice({"text": "x"})).is_empty(), "fala neutra sem ícones")


func test_locked_line_shows_reason_and_cannot_be_chosen() -> void:
	GameState.coins = 0
	var r: DialogueRunner = DialogueRunner.new()
	check(r.start(DialogueLibrary.get_dialogue("frei_odo")), "começa com o frei")
	var opts: Array[Dictionary] = r.options()
	check_eq(opts.size(), 4, "4 falas")
	check(opts[1]["locked"], "suborno trancado sem cobres")
	check_eq(opts[1]["why"], "Exige 5 cobres", "motivo:")
	check(opts[2]["locked"], "ler a lista trancado para quem não sabe ler")
	check_eq(opts[2]["why"], "Só quem sabe ler", "motivo:")
	check(not r.choose(1), "não escolhe fala trancada")
	check_eq(GameState.quest_state("alistamento"), "ativa", "nada mudou")


func test_text_changes_with_the_sheet() -> void:
	var r: DialogueRunner = DialogueRunner.new()
	r.start(DialogueLibrary.get_dialogue("frei_odo"))
	var plain: String = r.text()
	check(plain.contains("filho"), "Murilo é tratado como filho: %s" % plain)
	var opts: Array[Dictionary] = r.options()
	check(String(opts[0]["text"]).contains("Sem enrolar"), "teimoso usa o texto padrão")
	GameState.sheet.temperament = &"esquentado"
	check(String(r.options()[0]["text"]).begins_with("Murilo."), "esquentado: fala dura com o nome")
	GameState.sheet.faith = &"devoto"
	GameState.sheet.sex = &"feminino"
	check(r.text().contains("filha"), "devota: variação da fé, no feminino")
	check(r.text().contains("Livro"), "texto do devoto")


func test_enlistment_honest_path() -> void:
	check_eq(GameState.quest_state("alistamento"), "ativa", "começa sem nome no livro")
	var r: DialogueRunner = DialogueRunner.new()
	r.start(DialogueLibrary.get_dialogue("frei_odo"))
	check(r.choose(0), "dá o nome")
	check_eq(GameState.quest_state("alistamento"), "feita", "alistado")
	check(GameState.remembers(&"frei_odo", "honesto"), "o frei lembra")
	check_eq(GameState.merit, 1, "mérito")
	check_eq(r.node.id, "escrito", "próximo nó")
	check(r.notices.size() > 0 and r.notices[0].contains("Alistamento"), "aviso de missão")
	check(r.choose(2), "provoca o frei")
	check(not r.is_open(), "conversa fechou")
	check(r.reply.contains("riam"), "o frei responde: %s" % r.reply)
	check_eq(GameState.relation(&"frei_odo"), -2, "relação caiu")
	# Depois de alistado, o sargento dá as primeiras lições.
	r.start(DialogueLibrary.get_dialogue("gamell"))
	check_eq(r.node.id, "ordens", "o sargento dá as ordens")
	r.choose(0)
	check_eq(GameState.quest_state("primeiras_licoes"), "ativa", "primeiras lições")


func test_bribe_has_a_later_cost() -> void:
	GameState.coins = 7
	var r: DialogueRunner = DialogueRunner.new()
	r.start(DialogueLibrary.get_dialogue("frei_odo"))
	var icons: Array = r.options()[1]["icons"]
	var kinds: Array = icons.map(func(i: Dictionary) -> String: return i["kind"])
	check(kinds.has("ampulheta") and kinds.has("moeda") and kinds.has("olho"), "suborno mostra moeda, olho e ampulheta: %s" % str(kinds))
	r.choose(1)
	check_eq(GameState.coins, 2, "pagou 5")
	check(GameState.get_flag(&"carregador", false), "escrito como carregador")
	r.choose(3)
	r.start(DialogueLibrary.get_dialogue("gamell"))
	check_eq(r.node.id, "carregador", "o sargento descobre")
	r.choose(1)
	check_eq(GameState.merit, -3, "mentir para o sargento custa caro")
	check_eq(r.node.id, "ordens", "e segue para as ordens")


func test_lessons_report_and_promotion() -> void:
	GameState.set_flag(&"alistado")
	GameState.finish_quest("alistamento")
	var r: DialogueRunner = DialogueRunner.new()
	r.start(DialogueLibrary.get_dialogue("gamell"))
	r.choose(0)
	r.start(DialogueLibrary.get_dialogue("gamell"))
	check_eq(r.node.id, "hub", "missão ativa: conversa do dia a dia")
	r.choose(0)
	check_eq(r.node.id, "falta", "sem as três tarefas")
	for f: StringName in [&"kit_levas", &"duelo_aguentou", &"briga_aguentou", &"dagan_duelos"]:
		GameState.set_flag(f, true)
	GameState.add_merit(4)
	r.start(DialogueLibrary.get_dialogue("gamell"))
	r.choose(0)
	check_eq(r.node.id, "relatorio", "três tarefas feitas")
	r.choose(3)
	check_eq(GameState.quest_state("primeiras_licoes"), "feita", "lições feitas")
	check_eq(r.node.id, "promocao", "mérito bastou (%d)" % GameState.merit)
	check_eq(r.speaker(), "Sir Edric Vane", "quem promove é Sir Edric")
	r.choose(3)
	check_eq(GameState.rank, 1, "Soldado de Linha")
	check(r.notices[r.notices.size() - 1].contains("Soldado de Linha"), "aviso de promoção")
	check_eq(Ranks.soldo(GameState.rank), 3, "soldo de soldado")
	# Não passa de Soldado de Linha nesta versão (escolha 4A).
	check(not GameState.promote(), "não sobe mais agora")
	r.start(DialogueLibrary.get_dialogue("gamell"))
	check_eq(r.node.id, "soldado", "o sargento trata como soldado")
	check(r.text().contains("Corvaz"), "pelo sobrenome")


func test_not_enough_merit_waits() -> void:
	GameState.finish_quest("alistamento")
	GameState.start_quest("primeiras_licoes")
	for f: StringName in [&"kit_levas", &"duelo_aguentou", &"briga_aguentou"]:
		GameState.set_flag(f, true)
	var r: DialogueRunner = DialogueRunner.new()
	r.start(DialogueLibrary.get_dialogue("gamell"))
	r.choose(0)
	r.choose(0)
	check_eq(r.node.id, "ainda_nao", "mérito baixo: ainda não")
	check_eq(GameState.rank, 0, "continua recruta")
	check(Ranks.opinion(GameState.merit, 0).contains("batata"), "o diário diz o que o sargento acha")


func test_skill_check_can_fail_and_trains_speech() -> void:
	GameState.finish_quest("alistamento")
	var r: DialogueRunner = DialogueRunner.new()
	r.rng.seed = 3
	GameState.skills[&"fala"] = 0
	r.start(DialogueLibrary.get_dialogue("tibald"))
	check_eq(r.node.id, "cobranca", "o cabo cobra")
	# Fala 0 contra dificuldade 15: 12,5% de chance. Força a falha.
	var tries: int = 0
	while tries < 30:
		r.start(DialogueLibrary.get_dialogue("tibald"))
		r.choose(2)
		if r.last_check == false:
			break
		GameState.reset()
		GameState.start_new_game(CharacterOptions.murilo())
		GameState.finish_quest("alistamento")
		tries += 1
	check(r.last_check == false, "o blefe falhou")
	check_eq(r.node.id, "blefe_falhou", "vai para o nó da falha")
	check(GameState.skill_xp.get(&"fala", 0.0) > 0.0, "Fala treinou")
	r.choose(1)
	check_eq(r.fight, "pell", "encarar os Pell pede a briga")
	check(GameState.remembers(&"tibald", "recusou"), "o cabo lembra")
	check(DialogueRunner.check_chance(30, 30) == 0.5, "50% quando iguala")


func test_journal_quests_and_memories_survive_save() -> void:
	GameState.finish_quest("alistamento")
	GameState.start_quest("taxa_de_cama")
	GameState.set_quest_stage("taxa_de_cama", "wim")
	GameState.remember(&"wim", "prometeu")
	GameState.change_relation(&"wim", 3)
	GameState.add_merit(4)
	GameState.promote()
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var sheet: CharacterSheet = GameState.sheet
	GameState.reset()
	GameState.from_dict(data, sheet)
	check_eq(GameState.quest_state("alistamento"), "feita", "missão feita")
	var q: Dictionary = GameState.find_quest("taxa_de_cama")
	check_eq(q["stage"], "wim", "etapa")
	check((q["log"] as Array).size() >= 2, "diário da missão")
	check(GameState.remembers(&"wim", "prometeu"), "memória do Wim")
	check_eq(GameState.relation(&"wim"), 3, "relação")
	check_eq(GameState.merit, 4, "mérito")
	check_eq(GameState.rank, 1, "patente")
	check(GameState.quests.any(func(x: Dictionary) -> bool: return x["kind"] == "pessoal"), "missão pessoal da ficha")


func test_old_save_gets_enlistment_quest() -> void:
	var old: Dictionary = {"coins": 7, "quests": [{"id": "pessoal_mentira", "title": "Mandar 2 pratas", "desc": "x", "done": false}]}
	GameState.reset()
	GameState.from_dict(old, CharacterOptions.murilo())
	check_eq(GameState.quest_state("pessoal_mentira"), "ativa", "missão antiga vira ativa")
	check_eq(GameState.find_quest("pessoal_mentira")["kind"], "pessoal", "tipo pessoal")
	check_eq(GameState.quest_state("alistamento"), "ativa", "ganha o alistamento")
	check_eq(GameState.rank, 0, "recruta")


func test_review_fixes_no_repeat_rewards() -> void:
	# Wim continua se apresentando depois que a taxa começou por outro caminho.
	GameState.finish_quest("alistamento")
	GameState.set_quest_stage("taxa_de_cama", "pensar")
	var r: DialogueRunner = DialogueRunner.new()
	r.start(DialogueLibrary.get_dialogue("wim"))
	check_eq(r.node.id, "chorando", "primeira conversa com o Wim")
	r.choose(0)
	check(GameState.remembers(&"wim", "prometeu"), "promessa registrada")
	r.start(DialogueLibrary.get_dialogue("wim"))
	check_eq(r.node.id, "conversa", "depois, conversa normal")
	# Contar das listas ao Sir Edric só rende mérito uma vez.
	GameState.set_flag(&"viu_lista", true)
	r.start(DialogueLibrary.get_dialogue("edric"))
	r.choose(1)
	var merit: int = GameState.merit
	r.start(DialogueLibrary.get_dialogue("edric"))
	check(r.options()[1]["locked"], "não dá para contar de novo")
	check(not r.choose(1), "nem escolher")
	check_eq(GameState.merit, merit, "mérito não repete")
	# Missão já encerrada não gera aviso falso.
	GameState.finish_quest("taxa_de_cama", true)
	check_eq(DialogueEffects.apply({"tipo": "missao", "alvo": "taxa_de_cama", "valor": "falhou"}), "", "sem aviso")
	check_eq(GameState.quest_state("taxa_de_cama"), "feita", "continua feita")
