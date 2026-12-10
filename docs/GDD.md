# GRAND KINGDOM — Documento de Design (1 página)

**Gênero:** RPG de ação medieval em terceira pessoa, 3D, com sandbox de guerra entre reinos.
**Motor:** Godot 4.7.2, GDScript tipado. **Plataforma:** PC (teclado+mouse e controle). **Multijogador:** nunca.
**Universo:** Crônicas de Aço (`docs/lore/enciclopedia.md`), Ano 1187 da Chama, começo do Outono. Sem nada sobrenatural.

## Fantasia central
Você chega ao **Pátio das Levas, em Aldermarch (Valdória)**, como ninguém. Com espada, cavalo e decisões, sobe de recruta a senhor de terras, numa guerra contra Graumark que não espera por você.

## Tom
**Sério, estilo seinen.** Brutalidade física e psicológica, trauma, livre-arbítrio contra destino, ambição, dor e resiliência. Cenas gráficas explícitas, sem censura, e conflitos sem solução simples. Desmembramento fica fora por enquanto (pode voltar depois). A arte é toon colorida; o contraste entre cor viva e violência crua é intencional.

## Pilares
1. **Seu personagem é seu:** criação completa com história (as perguntas da ficha); a origem muda como o mundo te trata.
2. **Escolhas pesam:** reputação por facção, memória dos NPCs, finais diferentes.
3. **Combate com peso:** corpo a corpo direcional em 4 direções; ferimentos deixam marcas permanentes.
4. **Mundo vivo:** reinos fazem guerra, paz e traições sozinhos.

## Decisões das 20 perguntas
| # | Tema | Escolha |
|---|------|---------|
| 1 | Escopo 1ª versão | Vertical slice pequeno |
| 2 | Início | Valdória, Pátio das Levas |
| 3 | Tom | Sério, seinen, brutal e sem censura (desmembramento adiado) |
| 4 | Câmera | Alternável: ombro e distante |
| 5 | Corpo a corpo | Direcional, 4 direções |
| 6 | Cavalo | Depois, num marco próprio |
| 7 | Batalhas | Conforme a cena: lutas pequenas até ~20; guerras com 100+ e comando de tropas |
| 8 | Mapa | Os dois: regiões exploráveis + mapa de viagem |
| 9 | Progressão | Habilidades sobem pelo uso |
| 10 | Patentes | Recruta → Senhor, por mérito |
| 11 | Criação | Completa com história |
| 12 | Missões | Principal + secundárias + geradas |
| 13 | Consequências | Reputação + memória dos NPCs + finais diferentes |
| 14 | Diálogos | Escritos, com variações por temperamento, fé e origem; sempre 4 falas para escolher, com ícones de impacto |
| 15 | Economia | Escassa e realista, comércio entre cidades |
| 16 | Morte | Perde equipamento/dinheiro, acorda ferido ou preso |
| 17 | Tempo | Dia/noite, estações e clima |
| 18 | Plataforma | PC |
| 19 | Arte 3D | Só assets livres CC0 (registro em `docs/LICENCAS.md`) |
| 20 | Multijogador | Nunca |

## Índice de sistemas
| Sistema | Resumo | Marco |
|---|---|---|
| Movimento e câmera | andar, correr, agachar, interagir; câmera alternável com colisão | M1 |
| Shader toon e cena de estilo | cel shading em degraus, névoa de distância | M1 |
| Criação de personagem | 11 etapas, prévia 3D, ficha em pergaminho → `CharacterSheet` | M2 |
| Save/Load | 3 slots + autosave em JSON, versão com migração | M2 |
| Combate a pé | 4 direções pelo mouse, bloqueio direcional, aparar, finta, chute, stamina, dano por tipo (corte/perfuração/impacto); duelo de treino com o Mestre Dagan | M3 ✓ |
| Ferimentos | sangramento, ossos, infecção, cicatrizes permanentes, curandeira do pátio | M4 ✓ |
| Habilidades por uso | Esgrima, Montaria, Arco, Liderança, Fala, Comércio, Medicina, Furtividade (Esgrima já sobe no M3) | M3 |
| Inventário e equipamento | peso, durabilidade, conserto, escudo; briga das levas 10 contra 10 | M4 ✓ |
| Diálogos e escolhas | árvores escritas com variações; sempre 4 falas com ícones de impacto; memória dos NPCs | M5 ✓ |
| Missões e diário | principal, pessoais, facção, geradas (M5: principal, secundária e pessoal; M8: ordens do quadro) | M5 ✓ M8 ✓ |
| Patentes | promoção por mérito vista por superiores (M5: até Soldado de Linha) | M5 ✓ |
| Facções e reputação | −100 a +100 (mostrado em palavras); crimes com testemunhas | M6 ✓ |
| Economia | cobre/prata/ouro, preços por região e estação, oferta e procura, soldo | M6 ✓ |
| Tempo e clima | dia/noite, estações, chuva, neblina, neve | M6 ✓ |
| Combate a cavalo | inércia, golpe com velocidade, carga com lança | M7 |
| Mapa de viagem | exércitos marchando, regiões exploráveis | M8 ✓ |
| Guerra e tropas | 100+ unidades, formações, cercos, saque; recrutar, soldo, moral | M9 |
| Finais | resultados da guerra e das escolhas pessoais | M10 |
| HUD e acessibilidade | vida, stamina, bússola, prompts; remapear teclas, texto, legendas | contínuo |

## Diálogo: 4 falas com ícones de impacto
Toda vez que o jogador fala, aparecem **exatamente 4 falas** para escolher. Nunca menos, nunca mais.

**Regras das 4 falas**
- As 4 falas são diferentes de verdade em tom e consequência (ex.: honesta, dura, esperta, calar/ir embora). Nada de 4 jeitos de dizer a mesma coisa.
- Calar, recusar ou ir embora conta como uma das 4 quando faz sentido na cena.
- Fala bloqueada por temperamento, fé, origem ou habilidade continua no lugar, apagada, com cadeado e o motivo (ex.: "Exige Fala 30", "Só devotos da Chama"). Assim o jogador vê o que outro personagem poderia dizer.
- O texto das falas muda conforme temperamento, fé e origem do personagem (decisão 14).

**Ícones de impacto** (ao lado de cada fala)
| Ícone | Mostra |
|---|---|
| Brasão da facção + seta ▲/▼ | reputação com aquela facção sobe ou desce |
| Olho | o NPC vai lembrar disso (memória do NPC) |
| Rosto ▲/▼ | relação pessoal com esse NPC |
| Espadas cruzadas | pode virar briga ou combate |
| Moeda ▲/▼ | ganha ou perde dinheiro |
| Pergaminho | começa, muda ou encerra uma missão |
| Chama | pesa na fé |
| Testemunha | é crime e alguém está vendo |
| Livro + nome da habilidade | usa uma habilidade (ex.: Fala, Comércio) e pode falhar |
| Ampulheta | consequência que só aparece mais tarde |
| Coroa quebrada | marca permanente que pesa nos finais |
| Divisa ▲/▼ | mérito aos olhos dos superiores (patente) |

- Os ícones mostram **o que** muda e **para que lado** (1 a 3 setas para o tamanho), sem número exato. O peso do seinen fica: você sabe que vai custar, não quanto.
- Passar o mouse ou o cursor do controle sobre o ícone mostra o texto (ex.: "Guarda de Aldermarch vai lembrar disso").
- Os ícones saem dos efeitos reais da fala nos dados, nunca escritos à mão, para nunca mentirem.
- Opção nas configurações para esconder os ícones (modo imersivo). Padrão: ligados.

**Controles:** teclas 1 a 4; no controle, os 4 botões de face ou as 4 direções, combinando com o combate em 4 direções.

**Técnico (M5):** cada fala é um Resource com lista de efeitos (`tipo`, `alvo`, `valor`). Um teste headless falha se algum ponto de escolha não tiver exatamente 4 falas.

## Riscos conhecidos
- **100+ unidades em 3D:** exige LOD, animação simplificada e IA barata. Testar desempenho antes de fechar o M9.
- **Arte só CC0:** cada pacote baixado precisa do seu "sim" (nome, fonte, tamanho) e de registro de licença.
