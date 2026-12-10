extends RefCounted
## Mestre Yesun, 50 anos, mercador de cavalos das estepes de Sarkhan, com curral
## a oeste do Pátio das Levas. Gordo, barba rala, gorro de pele, fala sem
## parar e ri das próprias piadas. Vende bem, e escuta melhor ainda.

const DATA: Dictionary = {
	"id": "yesun", "npc": "yesun", "speaker": "Mestre Yesun",
	"entries": [
		{"if": ["!flag:yesun_conheceu"], "node": "primeira"},
		{"node": "curral"},
	],
	"memories": {
		"cliente": "Te vendeu um cavalo e acha que fez bom negócio.",
		"estepes": "Te contou das estepes e do Céu Azul.",
		"pechincha": "Riu da sua pechincha. Gostou da coragem.",
	},
	"nodes": {
		"primeira": {
			"text": "Ah! Um soldado que olha para cavalo e não para cerveja. Bom sinal. Eu sou Yesun. Venho das estepes, onde o menino monta antes de andar. Cavalo bom, preço honesto. Quase honesto.",
			"alt": {"graumark": "Sotaque de Graumark num pátio de Valdória. Engraçado. O cavalo não pergunta de onde é quem monta. Eu também não, se pagar."},
			"choices": [
				{"text": "\"Quero ver os cavalos.\"", "effects": [["flag", "yesun_conheceu", true], ["abrir", "cavalos", 0]]},
				{"text": "\"Das estepes? Longe de casa.\"", "effects": [["flag", "yesun_conheceu", true], ["mem", "yesun", "estepes"], ["rel", "yesun", 1]],
					"reply": "Casa é onde o cavalo come. Aqui o capim é gordo e a guerra paga bem. O Céu Azul vê tudo de qualquer lugar."},
				{"text": "\"Quanto custa o mais barato?\"", "effects": [["flag", "yesun_conheceu", true]],
					"reply": "Um pangaré velho, umas cem moedas de cobre. Anda. Às vezes. Um rocim de verdade, duas pratas. Junta o soldo e volta."},
				{"text": "Ir embora.", "effects": [["flag", "yesun_conheceu", true]], "reply": "Volta! Cavalo não espera, mas eu espero."},
			],
		},
		"curral": {
			"text": "Soldado! Veio ver os meus filhos de quatro patas? Esta semana tenho coisa boa.",
			"choices": [
				{"text": "\"Mostra o curral.\"", "effects": [["abrir", "cavalos", 0]]},
				{"text": "\"Que notícias corre entre os mercadores?\"",
					"reply": "Batedores de preto e amarelo andam longe das linhas, perto do Marco Velho. E os bandidos da mata gostam de recruta sozinho. Cavalo rápido resolve as duas coisas."},
				{"text": "\"Faz um preço melhor pra mim?\"", "requires": ["!mem:yesun:pechincha"], "why": "Ele já riu dessa",
					"effects": [["mem", "yesun", "pechincha"], ["rel", "yesun", 1]],
					"reply": "(Ri alto) Melhor? Já está melhor! Quem pechincha bem é quem sabe negociar. Estuda Comércio e volta."},
				{"text": "Ir embora.", "reply": "Que o Céu Azul te leve e te traga."},
			],
		},
	},
}
