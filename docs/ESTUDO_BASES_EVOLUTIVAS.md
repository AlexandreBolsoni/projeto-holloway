# Estudo: construir e evoluir bases

Estado: **proposta, nada disto está no jogo ainda.** Os custos são ponto de partida para balancear, não valores testados.

## O que já existe

- Cada país tem terrenos candidatos já conferidos contra a fronteira, no arquivo `assets/map/topology_cache_512.json`: até 7 em países minúsculos, 12 nos pequenos, 16 nos médios e 24 nos grandes.
- Há 10 tipos de instalação modelados: posto avançado, pista curta, posto naval, heliporto, radar, quartel, base aérea, estaleiro, base de mísseis e comando aéreo.
- Hoje quantas aparecem é uma conta automática (`core/strategic_route_planner.gd`): o menor valor entre terreno disponível, necessidade militar e capacidade da indústria. O jogador não decide nada e as bases são só visuais.
- Só os países do jogo têm bases no mapa: 40 no Modo Livre e 9 na história. Os demais não têm nenhuma, para não poluir o visual.

## A ideia em uma frase

O mapa mostra os terrenos livres do seu país. Você toca em um, escolhe o que construir e, depois, toca na base para melhorar.

## Escolher o lugar

Usar os terrenos já conferidos, e não posição livre com o dedo. Motivos: nunca sai da fronteira, funciona em tela pequena, e a IA usa a mesma lista. Cada terreno aceita só o que cabe nele: litoral recebe instalação naval, terreno pequeno não recebe comando aéreo.

Território conquistado traz os terrenos dele. É o que dá sentido estratégico a tomar uma ilha ou um litoral.

## Níveis

Três níveis por base. Subir de nível muda o **modelo**, não só o tamanho:

| Linha | Nível 1 | Nível 2 | Nível 3 | O que melhora |
| :--- | :--- | :--- | :--- | :--- |
| Terrestre | Posto avançado | Quartel | Quartel fortificado* | Defesa do território e recrutamento |
| Aérea | Pista curta | Base aérea | Comando aéreo | Ataque aéreo e alcance |
| Naval | Posto naval | Estaleiro | Arsenal naval* | Produção de navios e invasão por mar |
| Helicópteros | Heliporto | Heliporto coberto* | Brigada aeromóvel* | Reforço rápido da frente |
| Vigilância | Radar | Radar de longo alcance* | Base de mísseis | Aviso de ataque e dissuasão |

\* Modelo novo a criar no Blender (5). Os outros 10 já existem.

Nível 3 exige país médio ou grande. Em país pequeno, a vantagem vem de ter mais postos espalhados.

## Custos sugeridos

| Ação | Caixa | Minério | Petróleo | Prazo |
| :--- | ---: | ---: | ---: | ---: |
| Construir nível 1 | $ 25M | 8 | 0 | 1 turno |
| Subir para nível 2 | $ 60M | 18 | 6 | 2 turnos |
| Subir para nível 3 | $ 140M | 40 | 15 | 4 turnos |
| Manutenção por turno | $ 1M / 3M / 7M | 0 | 0 / 1 / 2 | contínua |

- Uma obra por vez; duas com indústria acima de 70.
- Sem dinheiro para manter, a base perde efeito aos poucos, com aviso 2 turnos antes, como manda a regra de crises do projeto.
- Base em território perdido passa para o conquistador um nível abaixo.

## Limite para não virar rotina

O teto de bases continua vindo do tamanho do país e da indústria. Assim cada escolha pesa: mais um posto na fronteira ou melhorar a base aérea. Sem teto, a resposta certa seria sempre construir tudo.

## Tela, sem poluir

- Terrenos livres aparecem só depois de tocar em **Construir**, como pontos discretos.
- Tocar em uma base abre uma folha com nome, nível, efeito e **um** botão: melhorar.
- Obra em andamento é um anel de progresso em volta da base, sem painel extra.

## IA e save

- A IA decide uma vez por turno: em guerra, base perto da frente; em paz, sobe de nível a mais antiga.
- O save passa a guardar, por país, a lista de terreno, tipo, nível e obra. Saves antigos recebem as bases que o cálculo atual já mostra, todas no nível equivalente.

## Ordem de trabalho

1. Regras em `core/facility_program.gd`, com save, migração e testes, sem tela.
2. Toque no mapa, folha da base e obra em andamento.
3. Efeitos no combate e na produção, depois a IA.
4. Os 5 modelos novos.

O passo 1 pode ser testado sozinho. O passo 3 é o de maior risco, porque mexe no equilíbrio das guerras.

## Decisões que são suas

1. **Bases dão bônus ou são só visuais?** Recomendo bônus pequenos (até +15% no total). Só visual não justifica gastar.
2. **Vale para o modo história também?** Recomendo começar pelo Modo Livre, que já tem posse de território por país.
