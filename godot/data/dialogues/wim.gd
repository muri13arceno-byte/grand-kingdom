extends RefCounted
## Wim, 15 anos (diz ter 16), filho de pescador do rio Alder. Fala sem parar
## quando tem medo, ri nervoso, conta histórias de peixe. Quer mandar o soldo
## para a mãe viúva. O Cabo Tibald já tomou os cobres dele.

const DATA: Dictionary = {
	"id": "wim", "npc": "wim", "speaker": "Wim",
	"entries": [
		{"if": ["!flag:wim_conheceu", "!quest:taxa_de_cama=feita", "!quest:taxa_de_cama=falhou"], "node": "chorando"},
		{"if": ["flag:wim_reembolsado"], "node": "grato"},
		{"if": ["flag:tibald_punido"], "node": "grato"},
		{"node": "conversa"},
	],
	"memories": {
		"prometeu": "Lembra que você prometeu pegar os cobres dele de volta.",
		"ajudou": "Lembra que você deu cobres seus a ele.",
		"desprezou": "Lembra que você disse que era problema dele.",
		"devolveu": "Lembra que você arrancou os cobres dele do Tibald.",
		"peixe": "Contou a você a história do lúcio gigante.",
		"idade": "Te contou que tem quinze anos. Confia em você.",
	},
	"nodes": {
		"chorando": {
			"text": "Não tô chorando. É o vento. É que... o cabo pegou meus dois cobres. Taxa de cama, ele disse. Eram pra minha mãe. Ela costura rede pros outros, sabe, e a mão dela já não fecha direito, e...",
			"choices": [
				{"text": "\"Eu pego de volta.\"",
					"alt": {"esquentado": "\"Aquele rato. Eu arranco os cobres da garganta dele.\"", "calmo": "\"Calma. A gente dá um jeito de pegar de volta.\""},
					"effects": [["flag", "wim_conheceu", true], ["missao", "taxa_de_cama", "etapa:wim"], ["rel", "wim", 2], ["mem", "wim", "prometeu"]],
					"reply": "Sério? Ninguém... ninguém nunca... Cuidado com os Pell. O Hob bate com o porrete de lado."},
				{"text": "Dar dois cobres seus a ele.", "requires": ["coins>=2"],
					"effects": [["flag", "wim_conheceu", true], ["flag", "wim_reembolsado", true], ["moedas", "", -2], ["rel", "wim", 3], ["mem", "wim", "ajudou"], ["missao", "taxa_de_cama", "comeca"]],
					"reply": "Eu... eu devolvo. Quando pagarem. Juro pela rede do meu pai."},
				{"text": "\"Todo mundo paga. Aprende.\"", "effects": [["flag", "wim_conheceu", true], ["rel", "wim", -2], ["mem", "wim", "desprezou"], ["missao", "taxa_de_cama", "comeca"]],
					"reply": "...É. Acho que sim."},
				{"text": "\"Quantos anos você tem, Wim?\"", "check": {"skill": "fala", "dc": 10, "fail": "idade_falhou"},
					"effects": [["flag", "wim_conheceu", true], ["mem", "wim", "idade"], ["rel", "wim", 1], ["missao", "taxa_de_cama", "comeca"]],
					"reply": "...Quinze. Não conta pro sargento. Por favor. Se ele souber, me manda de volta, e lá não tem nada."},
			],
		},
		"idade_falhou": {
			"text": "Dezesseis! Dezesseis, já disse pro frei. Dezesseis e meio, quase. Por que todo mundo pergunta isso?",
			"choices": [
				{"text": "\"Tá bom, dezesseis.\"", "effects": [["rel", "wim", 1]], "reply": "Dezesseis. Isso."},
				{"text": "\"O Tibald pegou teus cobres. Eu pego de volta.\"",
					"effects": [["missao", "taxa_de_cama", "etapa:wim"], ["rel", "wim", 2], ["mem", "wim", "prometeu"]],
					"reply": "Você faria isso? Cuidado com os Pell."},
				{"text": "\"Você mente mal, peixinho.\"", "effects": [["rel", "wim", -1]], "reply": "...Não mente você também, então."},
				{"text": "Deixar ele em paz."},
			],
		},
		"conversa": {
			"text": "Sabia que no Alder tem um lúcio do tamanho de um homem? Meu pai viu. Duas vezes. A segunda foi o dia que ele não voltou do rio. ...Desculpa. Eu falo demais quando tô com medo.",
			"choices": [
				{"text": "\"Fala. Eu escuto.\"", "effects": [["rel", "wim", 1], ["mem", "wim", "peixe"]],
					"reply": "...Obrigado. Você é o primeiro que não manda eu calar a boca."},
				{"text": "\"Ainda vou pegar teus cobres, Wim.\"", "requires": ["mem:wim:prometeu"], "why": "Você não prometeu nada",
					"effects": [["rel", "wim", 1]], "reply": "Eu sei. Eu confio. ...Acho."},
				{"text": "\"Cala a boca, Wim.\"", "effects": [["rel", "wim", -1]], "reply": "...Tá."},
				{"text": "Ir embora."},
			],
		},
		"grato": {
			"text": "Ei! Ei, {nome}! Eu ia te procurar. O Tibald nem olha mais pra mim. Quando pagarem, a primeira coisa que eu compro é uma cerveja pra você. A segunda é pra minha mãe. Não, a primeira é pra minha mãe.",
			"choices": [
				{"text": "\"Guarda pra tua mãe, Wim.\"", "effects": [["rel", "wim", 1]], "reply": "Você é estranh{o|a}. Gosto disso."},
				{"text": "\"Na marcha, fica perto de mim.\"", "effects": [["rel", "wim", 1], ["depois", "wim_perto", 0]],
					"reply": "Fico! Eu sei dar nó, sei nadar, sei... sei ficar perto. Fico."},
				{"text": "\"Não foi nada.\"", "reply": "Foi sim."},
				{"text": "Sorrir e seguir."},
			],
		},
	},
}
