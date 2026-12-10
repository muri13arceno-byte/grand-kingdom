extends RefCounted
## Intendente Haskel, 51 anos, cuida dos suprimentos do Acampamento de Sorvale.
## Magro, olhos estreitos, conta tudo duas vezes. Paga caro por comida porque
## a comida não chega; vende caro tudo o que sobra. Não confia em ninguém que
## sorri.

const DATA: Dictionary = {
	"id": "haskel", "npc": "haskel", "speaker": "Intendente Haskel",
	"entries": [
		{"if": ["!aberto:haskel"], "node": "fechado"},
		{"node": "carroca"},
	],
	"memories": {
		"tornemor": "Te contou como está Tornemor.",
	},
	"nodes": {
		"carroca": {
			"text": "Da Companhia do Vau? Então trouxe o quê? Aqui comida vale mais que espada, e espada sobra: os donos morreram.",
			"choices": [
				{"text": "\"Ver o que tem e o que compra.\"", "effects": [["abrir", "loja:haskel", 0]]},
				{"text": "\"Como está Tornemor?\"", "effects": [["mem", "haskel", "tornemor"]],
					"reply": "Cercada e com fome. Mandamos carroças à noite pelo vale. Uma em três chega. As outras alimentam o Esfolador."},
				{"text": "\"Por que tudo aqui custa o dobro?\"",
					"reply": "Porque o dobro é o que custa trazer. E porque eu posso. Leve isso para o seu sargento, se quiser."},
				{"text": "Ir embora.", "reply": "Volte com sacos cheios."},
			],
		},
		"fechado": {
			"text": "As carroças estão fechadas até de manhã. Ordem do marechal. Ninguém mexe em comida no escuro.",
			"choices": [
				{"text": "\"Volto de manhã.\""},
				{"text": "\"Uma ração, intendente. Estou com fome.\"", "reply": "Todo mundo está. De manhã."},
				{"text": "\"Quem rouba de noite?\"", "reply": "Os nossos. Sempre os nossos."},
				{"text": "Ir embora."},
			],
		},
	},
}
