# AGENTS.md — Regras Permanentes do Projeto

## Identidade do Produto
- Gênero: Estratégia geopolítica, econômica e de P&D militar. O jogador conduz o desenrolar de uma NAÇÃO ao longo das décadas (não um único personagem/presidente).
- Plataforma: Aplicativo mobile instalável, orientação estritamente VERTICAL (retrato 9:16), 100% OFFLINE.
- Visual: 2.5D — mapa-múndi com câmera inclinada e relevo leve combinado com interface 2D nativa de alta legibilidade para uso confortável com uma mão.
- Progressão em 3 Eras conectadas no mesmo save: Era 1 (Segunda Guerra Mundial) → Era 2 (Guerra Fria focada em corrida armamentista e P&D) → Era 3 (Guerra Tecnológica Futura).

## Princípios Obrigatórios de Arquitetura
- Separação estrita entre Simulação e Interface: toda a lógica de jogo (economia, turnos, gabinete, diretor de crises, oficina de armamentos, IA de blocos e persistência) deve viver em módulos puros/desacoplados (`core/`), sem depender de componentes visuais ou da câmera 2.5D.
- Persistência 100% local e offline:
  - Catálogo estático somente leitura (países, recursos, ministros, componentes de armas e eventos) embutido no app (SQLite local ou JSON).
  - Estado vivo do save gravado localmente ao fim de cada turno com versionamento de schema (`schema_version`).
  - Proibido criar dependência de servidor remoto, login obrigatório ou API na nuvem.
- Todo código crítico de simulação deve possuir testes automatizados locais executáveis via CLI.

## Regras de Gameplay e Balanceamento
- Ritmo: Turnos trimestrais determinísticos na ordem fixa:
  1. Coleta de recursos e manutenção (saúde, saneamento, indústria, forças armadas).
  2. Aplicação dos multiplicadores do Gabinete (4 pastas: Defesa, Economia, Saúde, Ciência).
  3. Ações do jogador (orçamento, pesquisas, oficina de armas, resposta a 1–2 crises).
  4. Reação da IA de países/blocos e atualização da Tensão Global (0–100).
  5. Resolução de frentes ativas, checagem de transição de era e autosave.
- Oficina Modular de Armamentos: validação puramente matemática (sem simulação física 3D pesada). O parecer dos engenheiros deve sempre explicar o gargalo exato (peso vs. motor, recuo vs. chassi, custo vs. indústria, complexidade vs. pesquisa) e sugerir uma alternativa concreta.
- Dificuldade difícil, porém justa e recompensadora: toda crise severa (epidemia, greve, queda de lealdade, colapso de suprimentos) deve emitir alerta com 2 turnos de antecedência antes da punição.
- Idioma: Toda a interface, eventos e pareceres dos engenheiros em Português do Brasil (pt-BR); código, identificadores e arquitetura em inglês limpo.

## Proibições de Escopo
- Não cadastrar 195 países manualmente com conteúdo fixo; usar arquitetura orientada a dados + arquétipos.
- Não usar simulação física 3D pesada para veículos ou aerodinâmica.
- Não deixar lógica crítica vazia ou simulada com stubs sem aviso; tudo o que for entregue na fase atual precisa rodar e passar nos testes.
