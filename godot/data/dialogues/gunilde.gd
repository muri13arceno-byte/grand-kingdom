extends RefCounted
## Gunilde, 47 anos, vivandeira. Viúva de um besteiro que morreu em Rocabrava;
## segue a Companhia do Vau com uma carroça coberta e vende pão, cerveja, carne
## seca, ataduras e capas. Ruiva, sardenta, braço grosso. Prática, desconfiada,
## não vende fiado ("soldado morre devendo"), mas sabe todas as notícias da estrada.

const DATA: Dictionary = {
	"id": "gunilde", "npc": "gunilde", "speaker": "Gunilde",
	"entries": [
		{"if": ["!aberto:gunilde"], "node": "fechado"},
		{"if": ["mem:gunilde:ladrao"], "node": "ladrao"},
		{"if": ["!flag:gunilde_conheceu"], "node": "primeira"},
		{"if": ["flag:furtou_gunilde", "!mem:gunilde:deu_falta"], "node": "deu_falta"},
		{"node": "banca"},
	],
	"memories": {
		"educado": "Sabe seu nome e acha que você tem modos.",
		"fiado": "Lembra que você pediu fiado no primeiro dia.",
		"pechinchou": "Fez preço de amigo para você. Uma vez.",
		"pechincha_falhou": "Riu da sua pechincha.",
		"tornemor": "Te contou dos preços em Tornemor cercada.",
		"ladrao": "Sabe que você roubou dos caixotes dela.",
		"deu_falta": "Deu falta de coisa nos caixotes e está de olho em todo mundo.",
		"acordou": "Você bateu na carroça dela no meio da noite.",
		"desculpou": "Ouviu você prometer que não rouba mais.",
	},
	"nodes": {
		"primeira": {
			"text": "Pão, cerveja, carne seca, atadura. Capa de lã também, que aqui o outono vira inverno sem avisar. Paga em cobre. Não aceito promessa de soldado: soldado morre devendo.",
			"choices": [
				{"text": "\"Mostra o que tem.\"", "effects": [["flag", "gunilde_conheceu", true], ["abrir", "loja:gunilde", 0]]},
				{"text": "\"Meu nome é {nome}. Vou ser freguês.\"",
					"effects": [["flag", "gunilde_conheceu", true], ["rel", "gunilde", 1], ["rep", "povo", 2], ["mem", "gunilde", "educado"]],
					"reply": "Freguês que paga é o único tipo de que eu gosto, {nome}. Volta quando tiver cobre."},
				{"text": "\"Sou da Companhia. Me vende fiado até o soldo.\"",
					"alt": {"esquentado": "\"Eu vou morrer pelo teu rei, mulher. O mínimo é um pão fiado.\""},
					"effects": [["flag", "gunilde_conheceu", true], ["rel", "gunilde", -1], ["mem", "gunilde", "fiado"]],
					"reply": "O rei é seu, não meu. E o pão é meu. Cobre."},
				{"text": "Ir embora.", "effects": [["flag", "gunilde_conheceu", true]]},
			],
		},
		"banca": {
			"text": "De volta, {nome}? O que vai ser?",
			"alt": {"nobre": "Mãos finas para quem dorme na lama. O que vai ser, senhor{|a}?"},
			"choices": [
				{"text": "\"Ver as mercadorias.\"", "effects": [["abrir", "loja:gunilde", 0]]},
				{"text": "\"Que notícias tem da estrada?\"", "next": "noticias"},
				{"text": "\"Pra quem é da Companhia, faz um preço melhor?\"",
					"requires": ["!mem:gunilde:pechinchou", "!mem:gunilde:pechincha_falhou"], "why": "Ela já ouviu essa",
					"check": {"skill": "comercio", "dc": 20, "fail": "pechincha_falhou"},
					"effects": [["rep", "povo", 4], ["rel", "gunilde", 1], ["mem", "gunilde", "pechinchou"]],
					"reply": "Hm. Você sabe falar. Pra você, um pouco menos. Não espalha."},
				{"text": "Ir embora.", "reply": "Passa bem."},
			],
		},
		"pechincha_falhou": {
			"text": "Hah! Preço melhor? Graumark tomou Rocabrava, a estrada do leste está fechada e você quer preço melhor. O preço é esse. Ou a lama é de graça.",
			"choices": [
				{"text": "\"Tá bom. Me mostra o que tem.\"", "effects": [["mem", "gunilde", "pechincha_falhou"], ["abrir", "loja:gunilde", 0]]},
				{"text": "\"Ladra.\"", "effects": [["mem", "gunilde", "pechincha_falhou"], ["rel", "gunilde", -2], ["rep", "povo", -2]],
					"reply": "Ladra é quem pede desconto e reza pra não pagar."},
				{"text": "Rir junto.", "effects": [["mem", "gunilde", "pechincha_falhou"], ["rel", "gunilde", 1]],
					"reply": "Pelo menos ri. Os outros choram."},
				{"text": "Ir embora.", "effects": [["mem", "gunilde", "pechincha_falhou"]]},
			],
		},
		"noticias": {
			"text": "Em Tornemor, cercada, um pão vale três cobres, quando acham. Os mercadores de Miranza estão subindo a estrada com sal e pano barato. E dizem que Graumark enforca quem leva comida para os cercados. Aqui, quando a neve chegar, o pão sobe. Sempre sobe.",
			"choices": [
				{"text": "\"E uma espada, quanto vale lá?\"", "effects": [["mem", "gunilde", "tornemor"]],
					"reply": "Lá? Quase o dobro. Mas tem que chegar vivo, e com a espada."},
				{"text": "\"Graumark que venha. A gente segura.\"",
					"alt": {"graumark": "\"Graumark não enforca à toa. ...Nem sempre.\""},
					"effects": [["mem", "gunilde", "tornemor"]],
					"reply": "Meu marido disse isso em Rocabrava. Leva uma capa, pelo menos."},
				{"text": "\"Obrigad{o|a}, Gunilde.\"", "effects": [["rel", "gunilde", 1], ["mem", "gunilde", "tornemor"]],
					"reply": "Notícia é de graça. O pão não."},
				{"text": "Ir embora."},
			],
		},
		"deu_falta": {
			"text": "Sumiu coisa dos meus caixotes ontem. Pão, carne. Rato de duas pernas. Se eu pego, quem resolve é o Orrin, e o Orrin gosta da chibata.",
			"choices": [
				{"text": "\"Que azar. Vou ficar de olho.\"", "effects": [["mem", "gunilde", "deu_falta"]],
					"reply": "Fica. E fica longe dos meus caixotes também."},
				{"text": "\"Fui eu. Toma, pago o que peguei.\"", "requires": ["coins>=4"],
					"effects": [["mem", "gunilde", "deu_falta"], ["moedas", "", -4], ["rel", "gunilde", 1], ["rep", "povo", 1], ["flag", "furtou_gunilde", false]],
					"reply": "...Ninguém nunca voltou pra pagar. Hm. Não faz de novo."},
				{"text": "\"Deve ter sido o Tibald.\"", "effects": [["mem", "gunilde", "deu_falta"], ["rel", "tibald", -1], ["depois", "boato_tibald", 0]],
					"reply": "O cabo? ...Pode ser. Vou perguntar por aí."},
				{"text": "\"Ver as mercadorias.\"", "effects": [["mem", "gunilde", "deu_falta"], ["abrir", "loja:gunilde", 0]]},
			],
		},
		"ladrao": {
			"text": "Você. Te vi apanhar do Orrin. Paga antes de pegar, e com a mão onde eu possa ver.",
			"choices": [
				{"text": "\"Ver as mercadorias.\"", "effects": [["abrir", "loja:gunilde", 0]]},
				{"text": "\"Eu tinha fome, Gunilde.\"", "effects": [["rel", "gunilde", 1]],
					"reply": "Todo mundo tem. Nem todo mundo rouba viúva."},
				{"text": "\"Não vai acontecer de novo.\"", "requires": ["!mem:gunilde:desculpou"], "why": "Você já prometeu",
					"effects": [["rep", "povo", 1], ["mem", "gunilde", "desculpou"]],
					"reply": "Vamos ver."},
				{"text": "Ir embora."},
			],
		},
		"fechado": {
			"text": "(De dentro da carroça) Fechado! Volta quando o sol nascer. Quem bate na carroça de uma viúva no escuro quer apanhar.",
			"choices": [
				{"text": "\"Um pão, Gunilde. Pago o dobro.\"", "requires": ["coins>=2", "cabe:pao", "estoque:gunilde:pao"],
					"effects": [["moedas", "", -2], ["item", "pao@gunilde", 1], ["rel", "gunilde", -1], ["mem", "gunilde", "acordou"]],
					"reply": "...Pega. E some."},
				{"text": "\"Tô com fome, Gunilde. Só um pão.\"", "requires": ["rep:povo>=10", "!flag:pao_fiado", "cabe:pao", "estoque:gunilde:pao"],
					"effects": [["item", "pao@gunilde", 1], ["flag", "pao_fiado", true], ["mem", "gunilde", "acordou"]],
					"reply": "Só porque falam bem de você. Amanhã você paga."},
				{"text": "Bater de novo.", "effects": [["rel", "gunilde", -1], ["mem", "gunilde", "acordou"]],
					"reply": "ORRIN!"},
				{"text": "Deixar ela dormir."},
			],
		},
	},
}
