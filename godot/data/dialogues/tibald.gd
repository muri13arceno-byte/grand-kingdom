extends RefCounted
## Cabo Tibald, "o Rato": covarde com os fortes, cruel com os fracos. Cobra
## "taxa de cama" no barracão com os irmãos Pell atrás dele.

const DATA: Dictionary = {
	"id": "tibald", "npc": "tibald", "speaker": "Cabo Tibald",
	"entries": [
		{"if": ["quest:alistamento=ativa"], "node": "sem_nome"},
		{"if": ["flag:tibald_punido"], "node": "punido"},
		{"if": ["quest:taxa_de_cama=feita"], "node": "resolvido"},
		{"if": ["quest:taxa_de_cama=falhou"], "node": "resolvido"},
		{"node": "cobranca"},
	],
	"memories": {
		"pagou": "Lembra que você pagou sem reclamar. Vai cobrar de novo.",
		"recusou": "Lembra que você recusou a taxa na frente dos Pell.",
		"ameacou": "Lembra que você jogou o nome do sargento na cara dele.",
		"dedurou": "Sabe que você contou ao sargento. Não esquece.",
		"sabe_da_lista": "Desconfia que você sabe das listas do frei.",
		"bateu_nos_pell": "Viu você derrubar os irmãos Pell.",
		"apanhou": "Lembra de você na lama, e ri.",
	},
	"nodes": {
		"sem_nome": {
			"text": "Hehe. Nem no livro está e já quer cama? Vai ver o frei, carne nova. Depois a gente conversa sobre a taxa.",
			"choices": [
				{"text": "\"Que taxa?\"", "reply": "Hehe. Depois, depois. Primeiro o livro."},
				{"text": "\"Não converso com rato.\"", "effects": [["rel", "tibald", -1]], "reply": "Rato vive mais que gato, sabia?"},
				{"text": "\"Tá bom.\""},
				{"text": "Ir embora."},
			],
		},
		"cobranca": {
			"text": "Ora, carne nova. Cama no barracão custa dois cobres por semana. Taxa de cama. Quem não paga dorme na lama, com os porcos. Ou nem acorda, hehe. Hob, Dick, digam oi.",
			"alt": {"nobre": "Sangue bom dormindo com a gentalha? Pra você a cama sai por três... não, dois. Dois cobres por semana, senhorzinho. Taxa de cama."},
			"choices": [
				{"text": "Pagar os dois cobres.", "requires": ["coins>=2"],
					"effects": [["moedas", "", -2], ["missao", "taxa_de_cama", "falhou"], ["mem", "tibald", "pagou"], ["flag", "taxa_dia", "hoje"], ["rel", "tibald", 1], ["depois", "tibald_cobra_mais", 0]],
					"reply": "Viu? Fácil. Semana que vem, de novo. Hehe."},
				{"text": "\"Não pago taxa nenhuma.\"",
					"alt": {"esquentado": "\"Vem buscar, rato.\"", "calmo": "\"Não existe taxa de cama. Não vou pagar.\""},
					"effects": [["missao", "taxa_de_cama", "comeca"], ["mem", "tibald", "recusou"], ["rel", "tibald", -2], ["briga", "pell", 0]],
					"reply": "Hehe. Hob, Dick: ensinem a carne nova a dormir."},
				{"text": "\"O Sargento Gamell sabe dessa taxa?\"",
					"check": {"skill": "fala", "dc": 15, "fail": "blefe_falhou"},
					"effects": [["missao", "taxa_de_cama", "etapa:ameacou"], ["mem", "tibald", "ameacou"], ["rel", "tibald", -2], ["depois", "vinganca_tibald", 0]],
					"reply": "...Hehe. Brincadeira, carne nova. Brincadeira. Dorme onde quiser. Por enquanto."},
				{"text": "\"Vou pensar.\"", "effects": [["missao", "taxa_de_cama", "etapa:pensar"]],
					"reply": "Pensa rápido. A lama é fria à noite."},
			],
		},
		"blefe_falhou": {
			"text": "O sargento? Hehe. O sargento tem trezentos de vocês e uma garrafa. Quem você acha que ele escuta, carne nova? Hob. Dick.",
			"choices": [
				{"text": "Pagar logo os dois cobres.", "requires": ["coins>=2"],
					"effects": [["moedas", "", -2], ["missao", "taxa_de_cama", "falhou"], ["mem", "tibald", "pagou"], ["flag", "taxa_dia", "hoje"], ["depois", "tibald_cobra_mais", 0]],
					"reply": "Hehe. Pagou com medo. O melhor jeito."},
				{"text": "Encarar os dois Pell.", "effects": [["mem", "tibald", "recusou"], ["rel", "tibald", -2], ["briga", "pell", 0]],
					"reply": "Hehe. Quebra só um pouquinho, Hob."},
				{"text": "\"Tá. Eu vou pensar.\"", "effects": [["missao", "taxa_de_cama", "etapa:pensar"]],
					"reply": "Pensa. Pensa bastante."},
				{"text": "Ir embora, rápido."},
			],
		},
		"reembolso_falhou": {
			"text": "Devolver? Hehe. O que entra na bolsa do Tibald não sai, carne nova. Pergunta pro rio.",
			"choices": [
				{"text": "\"Isso não acabou, rato.\"", "effects": [["rel", "tibald", -1]], "reply": "Nada acaba. Hehe. Tudo só espera."},
				{"text": "Dar dois cobres seus ao Wim no lugar.", "requires": ["coins>=2"],
					"effects": [["moedas", "", -2], ["flag", "wim_reembolsado", true], ["rel", "wim", 2], ["mem", "wim", "ajudou"]],
					"reply": "Hehe. Pagando a dívida dos outros. Coração mole morre cedo."},
				{"text": "\"Tá. Esquece.\"", "reply": "Já esqueci. Hehe."},
				{"text": "Ir embora."},
			],
		},
		"punido": {
			"text": "...Você. O sargento me fez dormir no chiqueiro três noites. Por causa de uma cama. Hehe. Eu tenho memória boa, carne nova. Memória muito boa.",
			"choices": [
				{"text": "\"Ótimo. Lembra disso da próxima vez.\"", "effects": [["rel", "tibald", -1]], "reply": "Ah, eu vou lembrar. Pode deixar."},
				{"text": "\"Não foi pessoal, cabo.\"", "reply": "É sempre pessoal. Hehe."},
				{"text": "\"Quanto o frei te cobra pelas listas, Tibald?\"", "requires": ["flag:viu_lista"], "why": "Você não sabe de lista nenhuma",
					"effects": [["mem", "tibald", "sabe_da_lista"], ["rel", "tibald", -3], ["depois", "tibald_sabe", 0], ["marca", "inimigo_tibald", 0]],
					"reply": "...Cuidado com a língua. No rio cabe mais um. Já coube outro."},
				{"text": "Ir embora sem dar as costas."},
			],
		},
		"resolvido": {
			"text": "Hehe. Que foi? Já falamos o que tinha pra falar.",
			"choices": [
				{"text": "\"Devolve os cobres do Wim.\"", "requires": ["mem:wim:prometeu", "!flag:wim_reembolsado"], "why": "Nada a cobrar dele",
					"check": {"skill": "fala", "dc": 30, "fail": "reembolso_falhou"},
					"effects": [["flag", "wim_reembolsado", true], ["rel", "wim", 3], ["mem", "wim", "devolveu"], ["rel", "tibald", -2], ["merito", "", 1]],
					"reply": "...Toma. Toma, e some. Dois cobres. Hehe. Caro, isso aí. Pra você."},
				{"text": "\"Nada, cabo.\"", "reply": "Hehe. Nada, nada."},
				{"text": "\"Teus capangas tão bem?\"", "requires": ["mem:tibald:bateu_nos_pell"], "why": "Você nunca brigou com os Pell",
					"effects": [["rel", "tibald", -1]], "reply": "Tão ótimos. Esperando você no escuro, hehe."},
				{"text": "Ir embora."},
			],
		},
	},
}
