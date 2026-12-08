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
| 14 | Diálogos | Escritos, com variações por temperamento, fé e origem |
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
| Criação de personagem | 11 etapas, prévia 3D, ficha em pergaminho → `CharacterSheet.tres` | M2 |
| Save/Load | slots, autosave, versão com migração | M2 |
| Combate a pé | 4 direções, bloqueio, aparar, chute, stamina, dano por tipo (corte/perfuração/impacto) | M3 |
| Ferimentos | sangramento, ossos, infecção, cicatrizes permanentes, curandeiros | M4 |
| Habilidades por uso | Esgrima, Montaria, Arco, Liderança, Fala, Comércio, Medicina, Furtividade | M3 |
| Inventário e equipamento | peso, durabilidade, conserto | M4 |
| Diálogos e escolhas | árvores escritas com variações; memória dos NPCs | M5 |
| Missões e diário | principal, pessoais, facção, geradas | M5 |
| Patentes | promoção por mérito vista por superiores | M5 |
| Facções e reputação | −100 a +100; crimes com testemunhas | M6 |
| Economia | cobre/prata/ouro, preços por região, oferta e procura | M6 |
| Tempo e clima | dia/noite, estações, chuva, neblina, neve | M6 |
| Combate a cavalo | inércia, golpe com velocidade, carga com lança | M7 |
| Mapa de viagem | exércitos marchando, regiões exploráveis | M8 |
| Guerra e tropas | 100+ unidades, formações, cercos, saque; recrutar, soldo, moral | M9 |
| Finais | resultados da guerra e das escolhas pessoais | M10 |
| HUD e acessibilidade | vida, stamina, bússola, prompts; remapear teclas, texto, legendas | contínuo |

## Riscos conhecidos
- **100+ unidades em 3D:** exige LOD, animação simplificada e IA barata. Testar desempenho antes de fechar o M9.
- **Arte só CC0:** cada pacote baixado precisa do seu "sim" (nome, fonte, tamanho) e de registro de licença.
