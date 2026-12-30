# PROJETO HOLLOWAY — Plano Consolidado de IA, Geopolítica, Corredores Militares e Fronteiras Dinâmicas (v1.4)

**Data de consolidação:** 2026-12-27  
**Base técnica:** Auditoria `GEO-0` no código real (`v1.3`) + `ESTUDO_TECNICO_IA_GEOPOLITICA_HOLLOWAY_ANALISE_E_PROPOSTA_v1.2.md` + referência visual de fronteiras dinâmicas (avanço/recuo territorial animado Brasil × país vizinho).  
**Status:** Memória consolidada e pronta para execução na próxima sessão (nenhum código de `core/` alterado ainda).

---

## 1. Auditoria `GEO-0` Confirmada no Código Real

1. **Determinismo e RNG já blindados:**
   - Há **0 chamadas** a `rand()`, `randf()`, `randi()`, `randomize()` ou `RandomNumberGenerator` em todo o diretório `core/`.
   - A simulação já utiliza PRNG próprio e versionável em `core/seeded_rng.gd` (Park-Miller LCG: `state = (state * 16807) % 2147483647`), com `rng_state` (Modo Livre) e `diplomacy_rng_state` (Modo História) persistidos nos saves.
2. **As 7 ações reais da Utility AI (`core/free_mode/free_mode_ai_brain.gd`):**
   - `econ_rd`, `propose_treaty`, `mediate_peace`, `instigate_friction`, `declare_war`, `reclaim_or_seize`, `anti_hegemony_coalition`.
   - Confirmado: o processamento atual é **sequencial** (`nation_ids.sort()`) e soma jitter `0..14` na seleção final (linha 258).
3. **Lacuna geográfica confirmada:**
   - `TreatySystem.can_invade()` (`core/free_mode/treaty_system.gd:70`) e `TerritoryControlSystem.declare_territorial_war()` (`core/free_mode/territory_control_system.gd:279`) validam apenas tratados, sem exigir fronteira terrestre, corredor autorizado ou rota marítima real.
   - `neighbors` em `data/free_mode_nations.json` mistura fronteira terrestre e proximidade marítima (ex.: `bra` contém `sen`, `ago` e `usa`).
4. **Fórmulas de guerra e paz auditadas (`core/free_mode/territory_control_system.gd`):**
   - **Defesa (`off_att_mult` vs `off_def_mult`):** já está correta (linhas 406–411 separam ofensiva do atacante e contra-ofensiva do defensor).
   - **Ofensiva (`launch_war_offensive`):** já tem trava de 1 ação/turno por frente (linha 166).
   - **Guarnição da IA:** já tem reposição automática em `_maintain_ai_garrisons()`.
   - **Paz (`propose_peace_or_ceasefire`, linhas 229–235):** inicia em `48.0` contra limiar `45.0` (aceita cessar-fogo imediato no turno 0 em empate) — precisa de calibração.

---

## 2. As 7 Decisões de Design Fechadas (Seção 15)

| # | Decisão | Regra Definida (Recomendada) |
| :-: | :--- | :--- |
| 1 | **Passagem ofensiva** | **Autorização operacional por alvo/guerra** (anfitrião avalia cada operação, com escopo `transit` ou `offensive_staging`, prazo em turnos, limite de divisões e compensação opcional). |
| 2 | **Participação do aliado** | **Separada:** liberar corredor NÃO coloca automaticamente o anfitrião como beligerante na guerra, mas aumenta a tensão entre o país-alvo e o anfitrião (`+16` tensão, risco de embargo/retaliação). |
| 3 | **Acesso marítimo** | **Malha oceânica conectada + capacidade naval mínima:** exige zonas marítimas conectadas (`sea_zones`) + projeção naval (jogador: `arsenal["ship"] >= 1`; IA: `is_coastal` + força naval/divisões suficientes). |
| 4 | **Revogação durante guerra** | **Opção B — Revogação com aviso de 1 turno:** no turno do aviso, rota fica `contested` (`-12%` suprimento); após 1 turno, rota fica `blocked` (`-28%` penalidade de ataque) até nova rota ou paz. |
| 5 | **Fronteira dinâmica gradual** | **Nível 1 Avançado em Shader (v1.4):** fronteira luminosa bidirecional avança/recua visualmente sobre o mapa conforme `progress` (`-100..+100`), enquanto `owner_id` transfere oficialmente em `+100` (sem quebrar saves nem mapas Color-ID lossless). |
| 6 | **Modo História IA × IA** | Serviço geográfico compartilhado (`core/`) aplicado em **100% do Modo Livre** e nas invasões/frentes do jogador no Modo História; guerras IA × IA do Modo História preservam o modelo agregado por blocos. |
| 7 | **Turno da IA (`FreeModeAIBrain`)** | **`turn_snapshot` imutável** no início do turno (todas as 39 IAs avaliam sobre o mesmo estado, removendo viés de ordem alfabética) + **jitter calibrado `0..4.5`** via sub-seed por país + desempate estável por `country_id`. |

---

## 3. Arquitetura dos Novos Módulos (`GEO-1` a `GEO-4`)

### `GEO-1` — Grafo Geográfico Real (Terrestre vs. Marítimo)
- **Dados (`data/free_mode_nations.json` + metadados em `data/countries.json`):**
  - Separar explicitamente `land_neighbors` (fronteiras terrestres reais, simétricas e validadas manualmente — ex.: `bra -> ["arg", "bol", "col", "ven"]`) de `sea_zones` (zonas oceânicas reais: `atlantic_south`, `atlantic_north`, `caribbean`, `pacific_east`, `pacific_west`, `mediterranean`, `black_sea`, `red_sea`, `persian_gulf`, `indian_ocean`, `south_china_sea`, `north_sea_baltic`).
  - Manter `neighbors` legado apenas como lista de relevância diplomática para retrocompatibilidade de testes/eventos.
- **Serviço puro (`core/territorial_access_system.gd`):**
  - Grafo de conectividade de `sea_zones` (ex.: `atlantic_south <-> atlantic_north <-> caribbean`, `mediterranean <-> red_sea` via Suez, etc.).
  - Busca de rota (BFS/Dijkstra determinístico):
    1. **Fronteira direta:** atacante controla território com `target_tid` em `land_neighbors`.
    2. **Corredor terrestre autorizado:** cadeia de territórios intermediários cujos controladores atuais concederam `offensive_staging` (no último elo adjacente ao alvo) e `transit` (nos elos anteriores) válidos para o `target_id`.
    3. **Rota marítima operacional:** território costeiro controlado pelo atacante + território costeiro do alvo conectados na malha de `sea_zones` + capacidade naval mínima.
  - Retorna objeto estruturado `{reachable, route_type, path, required_grantors, missing_grantors, reason}`.

### `GEO-2` — Autorizações de Passagem Militar (`core/military_access_system.gd`)
- Estrutura persistida em `state.military_access_authorizations` (salva no JSON do save):
  - `id`, `grantor_id`, `beneficiary_id`, `target_country_id`, `scope` (`"transit"` | `"offensive_staging"`), `status` (`"active"` | `"revocation_pending"` | `"revoked"` | `"expired"`), `start_turn`, `expiry_turn`, `max_divisions`, `compensation_paid`, `supply_allowed`, `revocation_grace_turns`.
- Serviço único de elegibilidade (`core/war_eligibility_service.gd`):
  - `can_start_war(state, attacker_id, target_territory_id, context)`: valida existência, vida, guerra duplicada, bloqueio de tratado (`TreatySystem.can_invade`), rota válida (`TerritorialAccessSystem`), escopo `offensive_staging` quando via corredor, vigência e limite de divisões.
  - Chamado **igualmente pelo jogador e por todas as IAs** (bloqueio idêntico).

### `GEO-3` — Utility AI de Corredores + Snapshot + Calibração de Paz
- **Decisão autônoma do anfitrião (`MilitaryAccessSystem.evaluate_access_request`):**
  - Fatores normalizados `0..100`: `strategic_gain`, `alliance_value`, `target_threat`, `compensation`, `archetype_fit` menos `retaliation_risk`, `escalation_risk`, `domestic_cost`, `requester_hegemony`.
  - Pesos distintos para os 4 arquétipos (`peacemaker`, `regional_protector`, `pragmatist`, `opportunist`) no Modo Livre; critérios de bloco/relação/tensão no Modo História.
  - **4 respostas possíveis:** `accept`, `accept_with_conditions` (exige compensação financeira/limite de divisões), `counteroffer`, `refuse` — sempre com justificativa legível em pt-BR para a UI.
- **Turn Snapshot + Jitter calibrado em `FreeModeAIBrain`:**
  - Capturar snapshot imutável de territórios, divisões, tensões e ameaças antes de pontuar as 39 nações IA.
  - Reduzir jitter de `0..14` para `0..4.5` com sub-seed por país (`rng_state ^ hash(cid)`), mantendo ordem estável de resolução.
  - Filtrar candidatos de guerra usando `WarEligibilityService.can_start_war()`.
- **Calibração da Oferta de Paz (`TerritoryControlSystem.propose_peace_or_ceasefire`):**
  - Ajustar base de `48.0` para `36.0` (limiar `45.0`), adicionando exaustão real do receptor (`turns_open`, desvantagem militar do receptor, múltiplas frentes ativas no receptor e arquétipo) — impedindo cessar-fogo grátis em empate no turno 0 sem concessão (`$ 25M`).

### `GEO-4` — Logística de Corredor e Consequências
- Cada guerra ativa registra `route_type` (`"direct_land"`, `"corridor"`, `"naval"`), `corridor_grantors` e `supply_state` (`"open"`, `"contested"`, `"blocked"`).
- Ao revogar passagem durante guerra ativa: muda para `revocation_pending` (`1` turno de aviso, `contested = -12%` poder de ataque); após 1 turno, `revoked` (`blocked = -28%` poder de ataque).
- Se um território intermediário do corredor mudar de dono (`owner_id`), o corredor é recalculado imediatamente no turno.
- Alvo piora relação/tensão com o anfitrião que autorizou staging ofensivo (`+16` tensão).

---

## 4. `GEO-5` (Nível 1 Avançado) — Animação de Fronteiras Dinâmicas no Mapa

Inspirado diretamente na referência visual enviada (**Brasil × país vizinho**):

### Comportamento Visual Bidirecional
- **Quando o inimigo avança contra o jogador (`progress < 0`, de `0` até `-100`):**
  - A fronteira de combate **invade progressivamente o território do jogador (ex.: Brasil)** a partir da divisa com o inimigo.
  - A região atrás da linha de frente dentro do Brasil é repintada em tempo real com a cor do invasor + hachura tática sutil de ocupação.
- **Quando o jogador reage e assume a liderança (`progress > 0`, de `0` até `+100`):**
  - A linha de frente recua para fora do Brasil, cruza a fronteira original e **avança progressivamente por cima do território inimigo (ex.: Venezuela)**, pintando o terreno conquistado com a cor do Brasil.
- **Anexação final (`progress >= +100`):**
  - O `owner_id` muda oficialmente na simulação (`core/`) e todo o território passa a exibir a cor sólida do vencedor (mantendo coerência total entre visual e estado lógico).

### Implementação Técnica em GLES3 (Zero-Bloat)
- **Shaders (`scenes/map/free_mode_cartographic.gdshader` e `scenes/map/map_cartographic.gdshader`):**
  - Uniforms para até **8 guerras ativas simultâneas**:
    - `uniform vec4 active_war_anchors[8];` (`xy = anchor_atacante_uv`, `zw = anchor_defensor_uv`)
    - `uniform vec4 active_war_meta[8];` (`x = attacker_cid`, `y = defender_cid`, `z = progress_norm [-1..+1]`, `w = ativo`)
  - **Projeção orgânica da linha de frente (por pixel, sem texture fetch extra):**
    - Em pixels do território invadido (`progress > 0` → `cid == defender_cid`; `progress < 0` → `cid == attacker_cid`), projeta a coordenada `UV` ao longo do eixo entre o invasor e o defensor somando leve ondulação senoidal/ruído (linha orgânica de frente de batalha, nunca uma reta artificial).
    - Atrás da linha de frente: mistura da cor do país que está avançando (`78%`) + hachura diagonal tática animada sutil.
    - Sobre a linha de frente (`abs(dist_to_front) < 0.0045`): **borda luminosa pulsante** (núcleo branco-dourado/âmbar com halo vermelho/ciano pulsante sincronizado com `pulse_phase`).
- **Camada 3D de Rotas (`FreeModeLivingMap3D` / `UnitMiniatures3D`):**
  - Arcos tracejados táticos convergindo da base do atacante diretamente até o ponto atual da linha de frente animada (acompanhando o avanço/recuo conforme `progress`).
- **Invariantes preservadas:**
  - `world_id_map.png` e `free_mode_id_map.png` permanecem **100% lossless / 0 mipmaps** (hit-testing intacto).
  - Perfis `ultra_light`/`eco` mantêm 3 fetches exatos (podem exibir linha de frente simplificada sem ruído extra).

---

## 5. Interface (UI) e Matriz de Testes (`Suíte 25`)

- **UI no `FreeModeShell` (gaveta de território estrangeiro):**
  - Ao tocar em país sem fronteira direta: exibe o motivo claro ("Sem fronteira direta ou rota naval — requer corredor via [Aliado]") + botão **"SOLICITAR PASSAGEM MILITAR"** listando anfitrião(ões), custo/condições e justificativa da resposta da IA em pt-BR.
  - Em guerra ativa: indica estado da rota (`Rota Aberta`, `Corredor Contestado -12%`, `Suprimento Cortado -28%`).
- **Nova Suíte 25 (`tests/test_geopolitics_and_frontlines_v14.gd`):** cobrirá todos os **15 cenários obrigatórios da Seção 14**:
  1. Fronteira direta válida (ex.: `bra -> bol`, `bra -> ven`).
  2. Rota por aliado com `offensive_staging` aprovado.
  3. Recusa do aliado bloqueia invasão.
  4. Cadeia de dois anfitriões (`A -> C -> D -> B`) exige autorização de ambos.
  5. Revogação antes da guerra invalida rota.
  6. Autorização apenas `transit` (sem `offensive_staging`) bloqueia lançamento ofensivo.
  7. Tratado ativo com o alvo continua prevalecendo e bloqueando invasão.
  8. Dois países costeiros sem rota marítima ou sem capacidade naval são bloqueados.
  9. Conquista de território intermediário recalcula rota dinamicamente.
  10. Save/Load no meio de guerra com corredor restaura autorizações e RNG fielmente.
  11. Jogador e IA recebem exatamente o mesmo bloqueio de `WarEligibilityService`.
  12. Teste de replay determinístico: mesma seed + save + ordens = estado idêntico após N turnos.
  13. Avaliação via `turn_snapshot`: sem viés de ordem alfabética.
  14. Revogação durante guerra ativa aplica aviso de 1 turno (`contested` → `blocked`).
  15. Uniforms de fronteira dinâmica bidirecional (`progress > 0` avança no alvo; `progress < 0` avança no atacante) sem alterar `owner_id` antes de `+100`.
