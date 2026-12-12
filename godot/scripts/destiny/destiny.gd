class_name Destiny
extends RefCounted
## Destinos (M10): como a história do protagonista termina. Junta o que o jogo
## já guarda (fama, honra, riqueza, patente e se sobreviveu) e escolhe um fim,
## de "camponês a lorde" a "mártir em batalha". O texto usa o nome, a patente,
## as cicatrizes e a guerra de quem jogou.
##
## A história acaba de três jeitos:
##  - morte na batalha (ao cair, às vezes não se levanta mais: death_chance);
##  - fim da guerra (Rocabrava retomada: o Marechal dispensa a tropa);
##  - pendurar a espada (na mesa do Marechal, quando quiser).
## As medidas são palavras na tela, como o mérito (nunca número).

## Ordem de escolha: o primeiro que encaixa é o fim.
const ENDINGS: Dictionary[StringName, Dictionary] = {
	&"martir": {"title": "Mártir de Valdória", "scene": &"tumulo",
		"tag": "Caiu de pé, e o reino lembra."},
	&"vala": {"title": "Uma vala sem nome", "scene": &"vala",
		"tag": "Caiu na lama, e a lama não lembra de ninguém."},
	&"fora_da_lei": {"title": "Fora da lei", "scene": &"mata",
		"tag": "A estrada virou casa, e a forca espera."},
	&"lorde": {"title": "Senhor de terras", "scene": &"castelo",
		"tag": "De camponês a lorde."},
	&"cavaleiro": {"title": "Cavaleiro da Coroa", "scene": &"cavaleiro",
		"tag": "Esporas de ouro e um juramento."},
	&"mercenario": {"title": "Mercenário lendário", "scene": &"mercenario",
		"tag": "A espada mais cara das três fronteiras."},
	&"mercador": {"title": "Mercador de Aldermarch", "scene": &"banca",
		"tag": "Trocou a espada pela balança."},
	&"heroi_povo": {"title": "Herói do povo", "scene": &"aldeia",
		"tag": "Voltou para casa, e a casa não esqueceu."},
	&"veterano": {"title": "De volta ao arado", "scene": &"arado",
		"tag": "Cicatrizes, histórias e um campo para arar."},
}

## Limites das medidas.
const FAME_MAX: int = 100
const HONOR_MIN: int = -100
const HONOR_MAX: int = 100
## Riqueza (em cobres) para contar como rico.
const RICH: int = 300
const WELL_OFF: int = 150

## Morte ao cair na batalha: base + por ferida grave aberta (até o máximo).
const DEATH_BASE: float = 0.08
const DEATH_PER_GRAVE: float = 0.22
const DEATH_MAX: float = 0.85
## Quem já caiu nesta guerra tem menos sorte da próxima.
const DEATH_PER_FALL: float = 0.05


## Tudo o que decide o fim, tirado do GameState agora.
static func measures() -> Dictionary:
	return {
		"fame": GameState.fame, "honor": GameState.honor, "wealth": wealth(),
		"rank": GameState.rank, "alive": not GameState.has_flag(&"morreu"),
		"war_won": bool(GameState.war.get("rocabrava", false)),
		"povo": Factions.get_rep(&"povo"),
		"battles": GameState.battles.size(),
	}


## Riqueza: moedas mais o cavalo próprio (pelo que vale).
static func wealth() -> int:
	var total: int = GameState.coins
	if not GameState.own_horse.is_empty():
		total += int(GameState.own_horse.get("base", 0))
	return total


## O fim que as medidas dão (puro: os testes passam o dicionário).
static func pick(m: Dictionary) -> StringName:
	var fame: int = int(m.get("fame", 0))
	var honor: int = int(m.get("honor", 0))
	var wealth_now: int = int(m.get("wealth", 0))
	var rank: int = int(m.get("rank", 0))
	if not bool(m.get("alive", true)):
		return &"martir" if honor >= 0 else &"vala"
	if honor <= -30:
		return &"fora_da_lei"
	if rank >= 4 and fame >= 55 and honor >= 20 and bool(m.get("war_won", false)):
		return &"lorde"
	if rank >= 3 and fame >= 35 and honor >= 10:
		return &"cavaleiro"
	if fame >= 40 and wealth_now >= WELL_OFF and honor < 20:
		return &"mercenario"
	if wealth_now >= RICH:
		return &"mercador"
	if int(m.get("povo", 0)) >= 25 and honor >= 15:
		return &"heroi_povo"
	return &"veterano"


static func current() -> StringName:
	return pick(measures())


static func title(id: StringName) -> String:
	return String(ENDINGS.get(id, ENDINGS[&"veterano"])["title"])


static func scene_of(id: StringName) -> StringName:
	return StringName(ENDINGS.get(id, ENDINGS[&"veterano"])["scene"])


static func tagline(id: StringName) -> String:
	return String(ENDINGS.get(id, ENDINGS[&"veterano"])["tag"])


# ---------------------------------------------------------------- morte

## Chance de não se levantar ao cair na batalha.
static func death_chance(w: Wounds, falls_before: int, keepsake: StringName = &"") -> float:
	var grave: int = 0
	if w != null:
		for wd: Dictionary in w.list:
			if wd.get("grave", false) and not wd.get("treated", false):
				grave += 1
	var c: float = DEATH_BASE + DEATH_PER_GRAVE * grave + DEATH_PER_FALL * falls_before
	if keepsake == &"dente_lobo":
		c -= 0.05  # "amuleto contra a morte, dizem"
	return clampf(c, 0.02, DEATH_MAX)


## Caiu na batalha: sorteia se morreu. Retorna true se morreu (e marca no estado).
static func roll_death(w: Wounds, battle_id: String, rng: RandomNumberGenerator) -> bool:
	var falls: int = int(GameState.get_flag(&"quedas_guerra", 0))
	var keep: StringName = GameState.sheet.keepsake if GameState.sheet != null else &""
	var dead: bool = rng.randf() < death_chance(w, falls, keep)
	GameState.set_flag(&"quedas_guerra", falls + 1)
	if dead:
		GameState.set_flag(&"morreu", true)
		GameState.set_flag(&"morreu_em", battle_id)
	return dead


# ---------------------------------------------------------------- palavras

static func fame_words(v: int) -> String:
	if v >= 70:
		return "Cantam seu nome nas tavernas de três reinos."
	if v >= 40:
		return "Na Marca do Leste, todo soldado sabe quem você é."
	if v >= 15:
		return "A Companhia conhece seu nome. O resto, não."
	return "Ninguém sabe seu nome fora do barracão."


static func honor_words(v: int) -> String:
	if v >= 40:
		return "Palavra de ouro: até os inimigos confiam."
	if v >= 15:
		return "Gente direita, dizem os que lutaram ao seu lado."
	if v > -15:
		return "Nem santo nem ladrão."
	if v > -30:
		return "Dizem que sua palavra vale pouco."
	return "Ladrão, desertor ou pior. As mães escondem os filhos."


static func wealth_words(v: int) -> String:
	if v >= RICH:
		return "Bolsa pesada: %s." % CharacterOptions.money_text(v)
	if v >= WELL_OFF:
		return "Tem do que viver por um tempo (%s)." % CharacterOptions.money_text(v)
	if v >= 30:
		return "Uns trocados na bolsa (%s)." % CharacterOptions.money_text(v)
	return "Bolsa vazia, como no primeiro dia."


static func rank_words(rank: int) -> String:
	return "%s da Companhia do Vau." % Ranks.label(rank)


static func life_words(alive: bool, scars: int) -> String:
	if not alive:
		return "Não voltou da batalha."
	if scars >= 3:
		return "Vivo, com %d cicatrizes para contar." % scars
	if scars > 0:
		return "Vivo, com %d cicatriz%s." % [scars, "" if scars == 1 else "es"]
	return "Vivo e inteiro. Poucos podem dizer isso."


## As cinco linhas do livro do destino: [rótulo, texto].
static func ledger() -> Array[Array]:
	var m: Dictionary = measures()
	return [
		["Fama", fame_words(int(m["fame"]))],
		["Honra", honor_words(int(m["honor"]))],
		["Riqueza", wealth_words(int(m["wealth"]))],
		["Patente", rank_words(int(m["rank"]))],
		["Sobrevivência", life_words(bool(m["alive"]), GameState.scars.size())],
	]


# ---------------------------------------------------------------- a crônica

static func _g(male: String, female: String) -> String:
	return female if GameState.sheet != null and GameState.sheet.is_female() else male


static func _name() -> String:
	return GameState.sheet.full_name() if GameState.sheet != null else "Murilo"


static func _first() -> String:
	if GameState.sheet != null and not GameState.sheet.first_name.is_empty():
		return GameState.sheet.first_name
	return _name()


static func _home() -> String:
	if GameState.sheet == null:
		return "sua aldeia"
	var k: Dictionary = CharacterOptions.find(&"kingdom", GameState.sheet.kingdom)
	return "as terras de %s" % String(k.get("place", "Valdória"))


static func _origin_phrase() -> String:
	if GameState.sheet == null:
		return "filho de camponeses"
	var c: Dictionary = CharacterOptions.find(&"social_class", GameState.sheet.social_class)
	if c.is_empty():
		return _g("filho do povo", "filha do povo")
	return String(c.get("people_f" if GameState.sheet.is_female() else "people", "gente simples"))


static func _war_phrase() -> String:
	if bool(GameState.war.get("rocabrava", false)):
		return "Rocabrava voltou a Valdória"
	if GameState.battles.get("campo_sorvale", "") == "venceu":
		return "Graumark foi empurrado de volta para o outro lado do rio"
	if GameState.battles.is_empty():
		return "a guerra seguiu sem ninguém saber se ela acabaria"
	return "a guerra seguiu, e Graumark ainda rondava a fronteira"


## O texto do fim, com o nome e a história de quem jogou.
static func chronicle(id: StringName) -> String:
	var n: String = _name()
	var f: String = _first()
	var o: String = _origin_phrase()
	var r: String = Ranks.label(GameState.rank)
	var scars: int = GameState.scars.size()
	var war: String = _war_phrase()
	var where: String = "Rocabrava" if String(GameState.get_flag(&"morreu_em", "")) == "cerco_rocabrava" else "Sorvale"
	match id:
		&"martir":
			return ("%s, %s, caiu em %s com a arma na mão. Os companheiros trouxeram o corpo nos escudos, " +
				"e o Marechal Strand mandou gravar o nome na pedra da capela do acampamento. " +
				"Nas noites de fogueira, os recrutas novos ainda perguntam quem foi %s. Os velhos contam.") % [n, o, where, f]
		&"vala":
			return ("%s caiu em %s e ninguém voltou para buscar. Quem tinha contas a acertar com %s não chorou; " +
				"quem não tinha, esqueceu antes do inverno. A lama de %s guarda muita gente assim.") % [n, where,
				_g("ele", "ela"), where]
		&"fora_da_lei":
			return ("A fama de %s correu antes %s: furtos, faltas, palavra quebrada. A Companhia riscou o nome do livro " +
				"e a Coroa pôs preço na cabeça. %s sumiu na mata do Marco Velho. Dizem que hoje cobra pedágio na estrada " +
				"romana, e que a forca de Aldermarch ainda tem uma corda %s.") % [n, _g("dele", "dela"), f,
				_g("com o nome dele", "com o nome dela")]
		&"lorde":
			return ("%s chegou ao Pátio das Levas como %s, sem nada. Saiu da guerra como %s, com o nome gritado por mil homens " +
				"depois que %s. O Rei Ottmar mandou buscar %s em Aldermarch: ajoelhou como %s e levantou como %s, " +
				"com terras, um castelo pequeno de pedra cinzenta e gente para proteger. De camponês a lorde, como nas canções.") % [
				n, o, r, war, f, _g("soldado", "soldada"), _g("Senhor", "Senhora")]
		&"cavaleiro":
			return ("Depois que %s, o Marechal Strand chamou %s na frente da tropa. Sir Aldric Vane prendeu as esporas, " +
				"e a espada tocou os dois ombros. %s, %s, jurou servir à Coroa de Valdória. " +
				"Ganhou um cavalo de guerra, um escudo com as próprias armas e um lugar à mesa dos nobres, que ainda olham torto.") % [
				war, f, n, o]
		&"mercenario":
			return ("%s aprendeu cedo que a guerra paga melhor que o arado. Com a fama de %s e a bolsa cheia, juntou uma companhia " +
				"própria e vendeu a espada a quem pagasse mais: Valdória num verão, os príncipes do sul no outro. " +
				"Nas tavernas dizem que %s nunca perdeu uma batalha... e nunca lutou de graça.") % [n, r, f]
		&"mercador":
			return ("A guerra encheu a bolsa de %s mais do que o peito de medalhas. Com %s, %s comprou uma banca " +
				"ao lado da Gunilde em Aldermarch, depois uma carroça, depois duas. Hoje vende sal, ferro e cerveja " +
				"para os recrutas novos, e cobra o dobro de quem chega com cara de herói.") % [n,
				CharacterOptions.money_text(wealth()), f]
		&"heroi_povo":
			return ("%s voltou para %s quando %s. No caminho, cada vila tinha uma história: o pão dividido com desertores, " +
				"a briga comprada pelos fracos, a palavra cumprida. Fizeram %s %s da aldeia. " +
				"As crianças brincam de ser %s com espadas de pau.") % [n, _home(), war, f,
				_g("guardião", "guardiã"), f]
	var marks: String = ("com %d cicatrizes" % scars) if scars > 1 else ("com uma cicatriz" if scars == 1 else "sem um arranhão")
	return ("A guerra acabou para %s %s. %s voltou para %s %s, como %s, e com histórias que ninguém acredita. " +
		"Num campo pequeno, entre um sulco e outro, às vezes para e olha para o leste.") % [
		n, "do jeito que acaba para quase todo mundo" if GameState.battles.is_empty() else "depois que " + war,
		f, _home(), marks, r]
