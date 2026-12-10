extends RefCounted
## Hanne, 38 anos, peixeira do Vau Cinzento. Mulher do barqueiro, que se
## afogou no último inverno. Loira, sardenta, braços de remo, voz de quem
## grita por cima do rio. Vende peixe seco a quem passa e sabe quem passou.

const DATA: Dictionary = {
	"id": "hanne", "npc": "hanne", "speaker": "Hanne",
	"entries": [
		{"if": ["!aberto:hanne"], "node": "fechado"},
		{"node": "banca"},
	],
	"memories": {
		"barqueiro": "Te contou do marido afogado.",
		"ajudou": "Você ajudou a puxar a rede.",
	},
	"nodes": {
		"banca": {
			"text": "Peixe seco do Vau! Aguenta a marcha inteira e não apodrece. Mais barato que aqui, só pescando você mesm{o|a}.",
			"alt": {"nobre": "Peixe seco, senhor{|a}. Não é carne de caça, mas enche igual.",
				"esquentado": "Vai comprar ou vai ficar olhando o peixe com essa cara?"},
			"choices": [
				{"text": "\"Ver as mercadorias.\"", "effects": [["abrir", "loja:hanne", 0]]},
				{"text": "\"Quem atravessou o vau hoje?\"",
					"reply": "Uma coluna de carroças do rei, indo para o leste. Dois desertores, voltando. E um frade que vendia perdão por dois cobres. Ninguém comprou."},
				{"text": "\"Cadê o barqueiro? A balsa está parada.\"", "requires": ["!mem:hanne:barqueiro"], "why": "Ela já contou",
					"effects": [["mem", "hanne", "barqueiro"], ["rel", "hanne", 1]],
					"reply": "No fundo do rio, desde o inverno. A balsa é minha agora. Quando a cheia baixa, todo mundo atravessa a pé pelo vau e ninguém paga nada."},
				{"text": "Ir embora.", "reply": "Volta com fome!"},
			],
		},
		"fechado": {
			"text": "(Fechando os cestos) Acabou por hoje. O peixe dorme, eu também.",
			"choices": [
				{"text": "\"Amanhã eu volto.\"", "reply": "Cedo. O melhor sai cedo."},
				{"text": "\"Precisa de ajuda com os cestos?\"", "requires": ["!mem:hanne:ajudou"], "why": "Você já ajudou",
					"effects": [["mem", "hanne", "ajudou"], ["rel", "hanne", 2], ["rep", "povo", 1]],
					"reply": "...Obrigada. Não é todo soldado que carrega cesto de peixeira."},
				{"text": "\"Onde dá para dormir aqui?\"", "reply": "No palheiro atrás da minha banca. Dois cobres e não reclama do cheiro."},
				{"text": "Ir embora."},
			],
		},
	},
}
