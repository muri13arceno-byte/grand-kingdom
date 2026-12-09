extends RefCounted
## Guarda Orrin, 44 anos, da guarda de Aldermarch. Barba grisalha cheia, elmo
## amassado, lanterna no cinto. Vigia o acampamento contra ladrões e desertores.
## Cansado, justo do jeito dele: aplica a lei sem gosto e sem pena.

const DATA: Dictionary = {
	"id": "orrin", "npc": "orrin", "speaker": "Guarda Orrin",
	"entries": [
		{"if": ["mem:orrin:crime"], "node": "conhece"},
		{"if": ["noite"], "node": "noite"},
		{"node": "posto"},
	],
	"memories": {
		"lei": "Te explicou o que acontece com ladrão no acampamento.",
		"desertor": "Te contou do último desertor que pegou.",
		"educado": "Acha que você é dos que não dão trabalho.",
		"provocou": "Lembra que você riu da cara dele.",
	},
	"nodes": {
		"posto": {
			"text": "Circulando, recruta. A Gunilde já reclamou duas vezes de rato nos caixotes. Eu não gosto de reclamação.",
			"alt": {"graumark": "Sotaque do leste. Circulando, e devagar, onde eu possa ver."},
			"choices": [
				{"text": "\"E o que acontece com ladrão aqui?\"", "effects": [["mem", "orrin", "lei"]],
					"reply": "Paga a multa ali mesmo: dez cobres mais o dobro do que pegou. Não tem? Chibata, no pátio, na frente de todo mundo. E todo mundo lembra."},
				{"text": "\"Já pegou desertor?\"", "effects": [["mem", "orrin", "desertor"]],
					"reply": "Semana passada. Um menino de Morvo. Tá ali na forca, os corvos já acharam."},
				{"text": "\"Bom serviço, guarda.\"", "effects": [["rel", "orrin", 1], ["mem", "orrin", "educado"], ["rep", "valdoria", 1]],
					"reply": "Hm. Vai, vai."},
				{"text": "\"De noite você enxerga alguma coisa, velho?\"",
					"effects": [["rel", "orrin", -2], ["mem", "orrin", "provocou"]],
					"reply": "Enxergo o bastante pra lembrar da tua cara."},
			],
		},
		"noite": {
			"text": "(Levanta a lanterna) Quem é? ...Ah. Recruta. Noite é hora de dormir, não de andar perto da carroça da viúva.",
			"choices": [
				{"text": "\"Não consigo dormir.\"", "effects": [["rel", "orrin", 1]],
					"reply": "Ninguém consegue, antes da primeira marcha. Senta na fogueira. Ajuda."},
				{"text": "\"E o que acontece com ladrão aqui?\"", "effects": [["mem", "orrin", "lei"]],
					"reply": "Multa ou chibata. E de noite eu enxergo pouco, mas escuto bem."},
				{"text": "\"Estou de vigia também.\"", "requires": ["rank>=1"], "why": "Só soldados de linha",
					"effects": [["rep", "valdoria", 1], ["rel", "orrin", 1]],
					"reply": "Soldado, é? Então vigia o lado de lá, que eu vigio este."},
				{"text": "Ir embora."},
			],
		},
		"conhece": {
			"text": "Você de novo. As costas já sararam? Vou estar olhando.",
			"choices": [
				{"text": "\"Paguei o que devia.\"", "effects": [["rel", "orrin", 1]],
					"reply": "Pagou. Por isso ainda tá aqui e não na forca."},
				{"text": "\"Não vai se repetir, guarda.\"", "effects": [["rep", "valdoria", 1]],
					"reply": "Todo ladrão diz isso. Uns poucos cumprem."},
				{"text": "Olhar feio e não dizer nada.", "effects": [["rel", "orrin", -1]],
					"reply": "Isso. Olha. Eu também olho."},
				{"text": "Ir embora."},
			],
		},
	},
}
