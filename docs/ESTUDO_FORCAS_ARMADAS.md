# Estudo das forças armadas

Soldados, divisões, esquadrões, forças especiais e inteligência.

**Situação em 29/12/2026.** Já está no jogo:

- os quatro defeitos corrigidos;
- o poder de fogo do seu país e dos outros;
- a inteligência com nível, pessoal e investimento, nos dois modos;
- a tropa dos outros países mostrada como faixa.

Ainda é só proposta: soldados com número real, a tela "Forças", esquadrões e flotilhas na tela, forças especiais e a divisão da inteligência em três áreas.

## Resumo

1. O Gemini fez uma parte. O jogo já calcula soldados e quatro forças (infantaria, blindados, aviação e marinha), mas isso está escondido no fim de um painel.
2. Forças especiais não existem. Inteligência é só um número de 0 a 100 no modo História, sem pessoal.
3. Havia quatro defeitos no que já existia. Eles foram corrigidos.
4. A proposta é uma tela única, "Forças", com o total de soldados em destaque e cinco linhas: Exército, Marinha, Força Aérea, Forças especiais e Inteligência.

## O que já existe

| Item | Existe? | Onde está |
|---|---|---|
| Total de soldados | Sim, escondido | Painel de forças, aba Tropas |
| Reserva, feridos e baixas | Sim, mas feridos e baixas ficam sempre em zero | Mesmo painel |
| Infantaria, blindados, aviação e marinha | Sim, escondido | Mesmo painel, rolando para baixo |
| Esquadrões | Quase: a ala aérea já pede 3 lotes de 24 aeronaves | Só no cálculo (`core/military_oob_system.gd`) |
| Forças especiais | Não | |
| Inteligência | Só um nível de 0 a 100, no modo História | `core/game_state.gd` |
| Pessoal de inteligência | Não | |

O painel mostra 620 dos 1.678 pontos de altura do conteúdo. As quatro forças começam quase no fim da parte visível, e a tela não avisa que há mais abaixo.

![Painel atual, já rolado](imagens/forcas_painel_atual.png)

## Defeitos encontrados (já corrigidos)

Os três primeiros foram confirmados rodando o jogo em uma cópia de teste ou contando as chamadas no código. As provas abaixo são de antes da correção.

| Defeito | Prova | Onde |
|---|---|---|
| **História: a divisão recrutada some na virada do turno.** O dinheiro é gasto e não volta. | Brasil com 5 divisões recrutou 3 por $ 60M e foi a 8. No turno seguinte voltou a 5. | `core/bloc_ai.gd:185` soma no total, mas não cria a formação. O recrutamento automático usa a mesma função. |
| **Livre: aviões, helicópteros e navios não ajudam nas guerras.** | Mesma guerra, poder na frente: 50,2 sem nada, 50,2 com 72 unidades de avião, 50,2 com 24 de navio e 98,0 com 300 de tanque. | Nenhum trecho do código envia alas e esquadras para uma frente. |
| **Ninguém morre nem se fere em guerra**, nos dois modos. | A função de baixas existe, mas só um teste a chama. | `core/military_oob_system.gd:592` |
| **História: o combate ignora as quatro forças.** Conta divisões × 14 mais o arsenal. | Leitura do código. | `core/combat_resolver.gd`, função `resolve_fronts` |

O primeiro também atingia os eventos e o legado que dão ou tiram divisões. Todos usam agora a mesma função, e partidas salvas recuperam as divisões pagas que ainda constavam no total.

## Os números de hoje não parecem reais

Cada divisão tem tamanho fixo (12 mil de infantaria, 14 mil blindada), então país pequeno fica grande demais e potência fica pequena demais.

| País no modo Livre | No jogo hoje | Real (IISS) |
|---|--:|--:|
| China | 178.100 | 2.035.000 |
| Estados Unidos | 178.100 | 1.315.600 |
| Brasil | 106.300 | 374.500 |
| Bolívia | 63.500 | 34.100 |
| Suíça | 77.500 | 21.300 |

## Proposta

### Soldados

- Cada país começa com o efetivo real da época: 1938 na História, dados mais recentes no Livre.
- Um terço do efetivo está nas formações que lutam. O resto é apoio, treino e logística. A proporção vem da "fatia de divisão" americana de 1977: 16 mil na divisão para 48 mil no total.
- O número de divisões **não muda**. O que muda é quantos soldados cada uma representa: cerca de 12.800 nos Estados Unidos e 2.000 na Bolívia.
- O combate usa a porcentagem de tropa completa, não o número absoluto. Por isso a troca não mexe no equilíbrio das guerras.
- O limite de tropas em paz é de 1% da população. Quatro países já começariam acima dele: Coreia do Norte (4,8%), Ucrânia (2,0%), Israel (1,3%) e Alemanha de 1938 (1,1%). Para eles, o limite inicial deve ser o próprio efetivo mais 10%, senão tomariam multa sem ter feito nada.

### Terra, mar e ar

| Força | Unidade na tela | Composição |
|---|---|---|
| Exército | Divisão | De infantaria ou blindada (180 tanques) |
| Força Aérea | Esquadrão | 24 aeronaves; 3 esquadrões formam 1 ala |
| Marinha | Flotilha | 3 navios; 2 flotilhas formam 1 esquadra |

Esses tamanhos são os que o cálculo do jogo já usa. Falta mostrá-los. Vinte e quatro aeronaves por esquadrão e três esquadrões por ala também estão dentro do que se usa na vida real.

A divisão dos soldados entre as forças usa cinco perfis, em vez de ficha manual para cada país:

| Perfil | Terra | Mar | Ar |
|---|--:|--:|--:|
| Sem marinha | 88% | 0% | 12% |
| Continental | 72% | 10% | 18% |
| Equilibrado | 62% | 18% | 20% |
| Marítimo | 45% | 30% | 25% |
| Superpotência naval | 38% | 38% | 24% |

Os perfis são **escolha de projeto**. Só achei a divisão real por força dos Estados Unidos, e ela serviu de referência para o último perfil.

### Forças especiais

- Cada país tem um grupo com nome próprio. No Brasil, por exemplo, Grupo Onça-Pintada.
- Os nomes são inventados. Unidades reais podem ter nome protegido e trazem conflitos reais para dentro do jogo, o que o guia das lojas evita.
- Tamanho inicial: 1% do efetivo, ou 2% nos países com 12 divisões ou mais. Referências reais: 0,7% no Brasil (2.645 pessoas) e cerca de 5% nos Estados Unidos (70 mil).
- Três missões: **reconhecer** (mostra a tropa inimiga), **sabotar uma base** (fica 1 turno sem uso) e **abrir caminho** (ajuda a próxima ofensiva).
- Só uma missão por turno. Se falhar, o grupo perde gente e fica 2 turnos parado.

### Inteligência

- Cada país tem um serviço com nome próprio e um número de pessoas. Começa em 0,3% do efetivo em 1938 e 0,6% hoje. É escolha de projeto, sem fonte.
- O jogador divide o pessoal em três áreas:
  - **Análise**: deixa mais certos os números que você vê dos outros países.
  - **Campo**: melhora a chance das operações e das missões especiais.
  - **Proteção**: dificulta a sabotagem e a espionagem contra você.
- No modo História, aproveita o nível de 0 a 100 que já existe. No Livre, liga com os Bastidores, que já têm risco de ser descoberto mas nenhum serviço por trás.
- Tropa inimiga passa a aparecer como faixa ("70 a 75 mil") ou "sem dado", conforme a qualidade da análise.

### A tela

Desenho no estilo novo da Era 3, com valores de exemplo nas missões.

![Tela proposta](imagens/forcas_proposta.png)

## Ordem sugerida

1. **Corrigir os quatro defeitos** (feito). Em 6 partidas de 32 turnos do Livre, os territórios tomados foram de 1 a 5 antes e de 3 a 6 depois, sem país dominante.
2. **Soldados reais e a tela Forças**, com divisões, esquadrões e flotilhas.
3. **Inteligência**: pessoal, três áreas e faixas de estimativa.
4. **Forças especiais**: missões, porque dependem da inteligência.

Partidas salvas antigas precisam continuar abrindo em todas as etapas: a conversão entra junto com a etapa 2.

## Decisões em aberto

- Os nomes das forças especiais e dos serviços agradam? A lista completa está abaixo.

## Números por país

As contas foram conferidas nos 49 inícios de partida. Terra, mar e ar somam o total; forças especiais e inteligência já estão dentro dele. Divisões, esquadrões e flotilhas são os que o jogo já dá no início.

### Modo História, 1938

| País | Soldados | Terra | Mar | Ar | Divisões | Esquadrões | Flotilhas | Forças especiais | Inteligência |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Brasil | 97.000 | 60.000 | 17.500 | 19.500 | 5 | 3 | 2 | 1.000 | 300 |
| Alemanha | 782.000 | 563.000 | 78.000 | 141.000 | 9 | 6 | 2 | 7.800 | 2.300 |
| União Soviética | 1.566.000 | 1.127.500 | 156.500 | 282.000 | 11 | 3 | 2 | 15.500 | 4.700 |
| Estados Unidos | 323.000 | 122.500 | 122.500 | 77.500 | 5 | 6 | 4 | 3.200 | 1.000 |
| Reino Unido | 376.000 | 169.000 | 113.000 | 94.000 | 6 | 6 | 4 | 3.800 | 1.100 |
| Suíça | 20.000* | 17.500 | não tem | 2.400 | 4 | 3 | 0 | 200 | 200 |
| Bolívia | 10.000 | 8.800 | não tem | 1.200 | 3 | 3 | 0 | 200 | 200 |
| Irã | 90.000 | 65.000 | 9.000 | 16.000 | 4 | 3 | 2 | 900 | 300 |
| Japão | 370.000 | 166.500 | 111.000 | 92.500 | 8 | 6 | 4 | 3.700 | 1.100 |

\* A série histórica marca zero para a Suíça de 1938, que tinha exército de milícia. Os 20 mil são uma escolha para o jogo.

### Modo Livre

| País | Soldados | Terra | Mar | Ar | Divisões | Esquadrões | Flotilhas | Forças especiais | Inteligência |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| China | 2.035.000 | 1.465.000 | 203.500 | 366.500 | 13 | 9 | 4 | 40.500 | 12.000 |
| Índia | 1.476.000 | 1.062.500 | 147.500 | 265.500 | 12 | 9 | 4 | 29.500 | 8.900 |
| Estados Unidos | 1.315.500 | 500.000 | 500.000 | 315.500 | 13 | 9 | 4 | 26.500 | 7.900 |
| Coreia do Norte | 1.280.000 | 921.500 | 128.000 | 230.500 | 10 | 3 | 2 | 13.000 | 7.700 |
| Rússia | 1.134.000 | 816.500 | 113.500 | 204.000 | 12 | 9 | 4 | 22.500 | 6.800 |
| Ucrânia | 730.000 | 525.500 | 73.000 | 131.500 | 8 | 3 | 2 | 7.300 | 4.400 |
| Paquistão | 660.000 | 475.000 | 66.000 | 119.000 | 9 | 3 | 2 | 6.600 | 4.000 |
| Irã | 610.000 | 439.000 | 61.000 | 110.000 | 9 | 3 | 2 | 6.100 | 3.700 |
| Etiópia | 503.000 | 442.500 | não tem | 60.500 | 7 | 3 | 0 | 5.000 | 3.000 |
| Coreia do Sul | 500.000 | 360.000 | 50.000 | 90.000 | 9 | 6 | 2 | 5.000 | 3.000 |
| Vietnã | 450.000 | 324.000 | 45.000 | 81.000 | 8 | 3 | 2 | 4.500 | 2.700 |
| Egito | 438.500 | 315.500 | 44.000 | 79.000 | 8 | 3 | 2 | 4.400 | 2.600 |
| Indonésia | 404.500 | 251.000 | 73.000 | 81.000 | 8 | 3 | 2 | 4.000 | 2.400 |
| Brasil | 374.500 | 232.000 | 67.500 | 75.000 | 8 | 3 | 2 | 3.700 | 2.200 |
| Turquia | 355.000 | 255.500 | 35.500 | 64.000 | 9 | 3 | 2 | 3.600 | 2.100 |
| México | 287.000 | 206.500 | 28.500 | 51.500 | 7 | 3 | 2 | 2.900 | 1.700 |
| Colômbia | 269.000 | 193.500 | 27.000 | 48.500 | 6 | 3 | 2 | 2.700 | 1.600 |
| Arábia Saudita | 257.000 | 185.000 | 25.500 | 46.500 | 7 | 3 | 2 | 2.600 | 1.500 |
| Japão | 247.000 | 111.000 | 74.000 | 62.000 | 8 | 6 | 2 | 2.500 | 1.500 |
| França | 202.000 | 125.000 | 36.500 | 40.500 | 9 | 6 | 2 | 2.000 | 1.200 |
| Marrocos | 196.000 | 141.000 | 19.500 | 35.000 | 6 | 3 | 2 | 2.000 | 1.200 |
| Iraque | 193.000 | 139.000 | 19.500 | 34.500 | 7 | 3 | 2 | 1.900 | 1.200 |
| Alemanha | 180.000 | 129.500 | 18.000 | 32.500 | 8 | 6 | 2 | 1.800 | 1.100 |
| Israel | 169.500 | 122.000 | 17.000 | 30.500 | 8 | 6 | 2 | 1.700 | 1.000 |
| Polônia | 164.000 | 118.000 | 16.500 | 29.500 | 8 | 3 | 2 | 1.600 | 1.000 |
| Itália | 162.000 | 100.500 | 29.000 | 32.500 | 7 | 3 | 2 | 1.600 | 1.000 |
| Nigéria | 143.000 | 103.000 | 14.500 | 25.500 | 7 | 3 | 2 | 1.400 | 900 |
| Reino Unido | 141.000 | 63.500 | 42.500 | 35.500 | 8 | 6 | 2 | 1.400 | 800 |
| Venezuela | 123.000 | 88.500 | 12.500 | 22.000 | 6 | 3 | 2 | 1.200 | 700 |
| Espanha | 122.000 | 76.000 | 22.000 | 24.500 | 7 | 3 | 2 | 1.200 | 700 |
| Angola | 107.000 | 77.000 | 10.500 | 19.500 | 6 | 3 | 2 | 1.100 | 600 |
| Argentina | 72.000 | 44.500 | 13.000 | 14.500 | 6 | 3 | 2 | 700 | 400 |
| África do Sul | 69.000 | 50.000 | 6.900 | 12.500 | 6 | 3 | 2 | 700 | 400 |
| Canadá | 62.500 | 38.500 | 11.000 | 12.500 | 6 | 3 | 2 | 600 | 400 |
| Austrália | 58.500 | 26.500 | 17.500 | 14.500 | 6 | 3 | 2 | 600 | 400 |
| Cazaquistão | 39.000 | 34.500 | não tem | 4.700 | 6 | 3 | 0 | 400 | 200 |
| Bolívia | 34.000 | 30.000 | não tem | 4.100 | 5 | 3 | 0 | 300 | 200 |
| Suíça | 21.500 | 18.500 | não tem | 2.600 | 6 | 3 | 0 | 200 | 200 |
| Palestina | 15.000* | 13.000 | não tem | 1.800 | 4 | 3 | 0 | 200 | 200 |
| Senegal | 13.500 | 9.800 | 1.400 | 2.400 | 5 | 3 | 0 | 200 | 200 |

\* Não há número para a Palestina na fonte. Os 15 mil são uma escolha para o jogo.

O Senegal tem litoral, mas o jogo hoje não lhe dá nenhuma esquadra, porque a indústria inicial é baixa. A coluna Mar mostra o que ele deveria ter.

## Nomes por país

Todos passaram pelos 66 filtros de conteúdo das lojas que o projeto já usa. **Não** foi feita pesquisa de marcas registradas.

| País | Força especial | Inteligência |
|---|---|---|
| África do Sul | Grupo Antílope | Casa do Cabo |
| Alemanha | Grupo Falcão da Floresta | Escritório Reno |
| Angola | Grupo Palanca Negra | Casa do Cuanza |
| Arábia Saudita | Grupo Falcão do Deserto | Casa das Dunas |
| Argentina | Grupo Puma Austral | Casa do Prata |
| Austrália | Grupo Dingo | Escritório Eucalipto |
| Bolívia | Grupo Puma do Altiplano | Casa do Illimani |
| Brasil | Grupo Onça-Pintada | Casa do Cruzeiro |
| Canadá | Grupo Lobo do Norte | Escritório Bordo |
| Cazaquistão | Grupo Águia da Estepe | Gabinete Estepe |
| China | Grupo Garça de Jade | Gabinete Lótus |
| Colômbia | Grupo Condor Negro | Casa da Esmeralda |
| Coreia do Norte | Grupo Cavalo Alado | Diretoria Paektu |
| Coreia do Sul | Grupo Tigre Branco | Escritório Han |
| Egito | Grupo Escaravelho | Casa do Nilo |
| Espanha | Grupo Lince | Casa da Meseta |
| Estados Unidos | Grupo Águia Cinzenta | Escritório Potomac |
| Etiópia | Grupo Leão das Terras Altas | Casa de Axum |
| França | Grupo Galo de Ferro | Gabinete Lutécia |
| Índia | Grupo Tigre de Bengala | Gabinete Lótus Azul |
| Indonésia | Grupo Dragão de Komodo | Casa do Arquipélago |
| Irã | Grupo Guepardo Persa | Gabinete Alborz |
| Iraque | Grupo Leão da Mesopotâmia | Gabinete Tigre |
| Israel | Grupo Íbex do Neguev | Gabinete Oliveira |
| Itália | Grupo Lobo Apenino | Gabinete Tibre |
| Japão | Grupo Garça Branca | Escritório Fuji |
| Marrocos | Grupo Falcão do Atlas | Casa do Atlas |
| México | Grupo Serpente de Jade | Casa do Agave |
| Nigéria | Grupo Leopardo do Delta | Casa do Níger |
| Palestina | Grupo Gazela | Casa da Oliveira |
| Paquistão | Grupo Leopardo-das-Neves | Gabinete Indo |
| Polônia | Grupo Bisão | Gabinete Vístula |
| Reino Unido | Grupo Leão da Névoa | Escritório Tâmisa |
| Rússia | Grupo Urso Branco | Diretoria Volga |
| Senegal | Grupo Leão do Sahel | Casa do Baobá |
| Suíça | Grupo Íbex Alpino | Gabinete São Gotardo |
| Turquia | Grupo Lobo da Anatólia | Gabinete Bósforo |
| Ucrânia | Grupo Cegonha de Aço | Gabinete Dniepre |
| União Soviética | Grupo Urso Branco | Diretoria Volga |
| Venezuela | Grupo Jaguar do Orinoco | Casa do Orinoco |
| Vietnã | Grupo Búfalo do Rio | Gabinete Bambu |

## Fontes

- Efetivos atuais: [lista de países por efetivo militar](https://en.wikipedia.org/wiki/List_of_countries_by_number_of_military_and_paramilitary_personnel), que cita o IISS, Military Balance 2024 e 2025. Não consultei o livro do IISS diretamente.
- Efetivos de 1938: [Our World in Data](https://ourworldindata.org/grapher/military-personnel), com dados do Correlates of War, versão 7.0.
- Forças dos Estados Unidos: [USAFacts](https://usafacts.org/articles/how-many-people-are-in-the-us-military-a-demographic-overview/).
- Esquadrões e alas: [Squadron](https://en.wikipedia.org/wiki/Squadron_(aviation)) e [Wing](https://en.wikipedia.org/wiki/Wing_(military_unit)).
- Proporção entre divisão e apoio: [Division slice](https://en.wikipedia.org/wiki/Division_slice).
- Forças especiais: [comando brasileiro](https://en.wikipedia.org/wiki/Special_Operations_Command_(Brazil)) (dado de 2020) e [comando americano](https://en.wikipedia.org/wiki/United_States_Special_Operations_Command).
