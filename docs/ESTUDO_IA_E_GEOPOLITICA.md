# Estudo Técnico Aprofundado — Inteligência Artificial, Geopolítica e Tomada de Decisão dos Países no PROJETO HOLLOWAY

**Versão analisada:** `v1.1.1`  
**Arquitetura:** Simulação 100% determinística e desacoplada da interface (`core/` e `core/free_mode/`), alimentada por catálogos JSON offline (`data/`)  
**Escopo:** Explicação completa e fiel ao código-fonte de como os outros países (IA) tomam decisões, formam alianças, declaram guerras, invadem e conquistam territórios, reagem a traições/intrigas, administram ocupações e lidam com passagem/autorizações territoriais — cobrindo tanto o **Modo História (`1938–2040+`)** quanto o **Modo Livre (`2026+` · 40 Nações)**.

---

## 1. Visão Comparativa: Modo História vs. Modo Livre

O **PROJETO HOLLOWAY** possui **dois motores geopolíticos distintos**, cada um projetado para o ritmo e o propósito do seu modo:

| Dimensão | Modo História (`1938–2040+` · 9 Nações) | Modo Livre (`2026+` · 40 Nações) |
| :--- | :--- | :--- |
| **Motor de IA** | **IA Orientada a Blocos e Tensão** (`core/bloc_ai.gd` + `weekly_clock_system.gd`) | **Utility AI Autônoma por País** (`core/free_mode/free_mode_ai_brain.gd`) |
| **Personalidade dos Países** | Governada por **Bloco Geopolítico**, **Relação (`-100..+100`)**, **Poder Militar/Tech** e **Fase Histórica** (`archetype` é descritivo). | Governada por **4 Arquétipos Reais** que alteram pesos matemáticos: `peacemaker`, `regional_protector`, `pragmatist` e `opportunist`. |
| **Alianças e Tratados** | Blocos formais (`Aliados`, `Eixo`, `Comintern`, `Polo Alfa/Beta`), Apoio Logístico (Nv 1→2), Acordos Secretos e Missões Diplomáticas. | **3 Tratados Vinculantes com Trava de Guerra** (`Não-Agressão`, `Comércio`, `Aliança de Proteção`) + **Favorabilidade (`0–100%`)** + penalidade severa de **Traição**. |
| **Posse Territorial** | Territórios anexados via lista `conquered_tributes` com escolha de **Doutrina de Ocupação** (`Cooperativa 30%` vs. `Extrativa 70%`). | **Posse Dinâmica de 40 Territórios** (`owner_id` vs. `original_owner_id`), guarnições locais, reconquista de capital, rebeliões em dominó e eliminação de países. |
| **Autorização / Passagem Territorial** | **Narrativa (eventos/flashpoints)** — sem tabela sistêmica de direito de passagem militar. | **Sem trava de adjacência ou direito de passagem** — bloqueio operacional é feito pelos Tratados Vinculantes (`can_invade`), enquanto a IA prioriza vizinhos e províncias ocupadas. |

---

## 2. Modo História (`1938–2040+` · 6 Fases)

### 2.1. Países, Blocos e Relações Iniciais
O catálogo `data/countries.json` define **9 potências assimétricas** (`bra`, `deu`, `ussr`, `usa`, `gbr`, `che`, `bol`, `irn`, `jpn`). Em `core/game_state.gd`:

- **Poder Inicial da IA:** `military_power = divisions * 16 + int(industry * 0.45)`, `tech_power = research`, `weapon_tier = 1`.
- **Blocos:**
  - **Era I:** `allies`, `axis`, `comintern`, `non_aligned` (mais `sovereign_league` e `pacific_empire` na linha temporal **Divergente** de `alternate_history_director.gd`).
  - **Eras II e III:** reorganização bipolar dinâmica em `pole_alpha`, `pole_beta` e `non_aligned` com base no bloco vencedor da Era I (`era_transition_system.gd`).
- **Matriz de Relações Iniciais (`-100..+100`):** mesmo bloco formal `+45`; `sovereign_league ↔ non_aligned` `+15`; qualquer lado `non_aligned` `+5`; `allies ↔ comintern` `−10`; `axis ↔ comintern` `−35`; `pacific_empire` `−35`; `allies ↔ axis` `−42`.
- **Escala de Postura (`relation_to_stance`):**
  - `≥ +40`: **Aliado** (`allied`) · `≥ +15`: **Amigável** (`friendly`) · `> −20`: **Neutro** (`neutral`) · `> −45`: **Tenso** (`tense`) · `≤ −45`: **Hostil** (`hostile`).

### 2.2. Como a IA Decide a Cada Trimestre e a Cada Semana
O comportamento dos outros países roda em duas cadências complementares:

#### A) Ciclo Trimestral (`BlocAI.process_turn`, Estágio 4 de `TurnEngine`)
1. **Crescimento Militar e Científico:** escalado por dificuldade (`Fácil 0.80×`, `Médio 1.00×`, `Difícil 1.25×`, `+0.08` em Maestria ≥ 2) e sincronizado à Era (`weapon_tier = max(weapon_tier, era)`). Em fases de guerra, o crescimento militar acelera proporcionalmente à Tensão Global (`1.5 + global_tension / 55.0 + rand(0..1.2)`).
2. **Deterioração Automática de Relações (fora de Fases de Paz):**
   - Blocos rivais com `global_tension ≥ 58`: caem `−2.5/T` (Era II) ou `−4.5/T` (Eras I/III).
   - Jogador `non_aligned` diante de blocos formais com `global_tension ≥ 68`: cai `−3.5/T` se apoiar outro bloco, ou `−1.5/T` se mantiver neutralidade pura.
3. **Abertura de Guerra / Frente contra o Jogador (`active_fronts < 2`):**
   - A IA seleciona o país com menor relação (blocos formais ou neutros com `rel ≤ −55`).
   - Limiares de Tensão: Paz `93` (forçada `97`), Era I `68` (`80`), Era II `86` (`94`), Era III `70` (`82`).
   - **Contra-Ataque Oportunista (`unguarded_border_opportunity`):** no Médio/Difícil, se o jogador já tem 1 frente ativa, deixou `0` divisões livres na reserva, `tension ≥ 64` e existe rival com `rel ≤ −58`, a IA aproveita a fronteira desguarnecida e abre uma segunda frente!
4. **Guerras Autônomas IA × IA (`process_ai_wars_step`):**
   - Até `3` conflitos simultâneos entre blocos rivais quando `tension ≥ 41` (Era I), `58` (Era II) ou `46` (Era III), com resolução baseada em `military_power + tech_power * 0.35`. O vencedor ganha `+14` poder militar e o perdedor perde `−12` (piso `45`).

#### B) Ciclo Semanal ao Vivo (`WeeklyClockSystem`, 12 semanas/trimestre)
- **Semanas 3 e 11 — Voos Diplomáticos da IA até o Jogador:** cooldown de 14 semanas; um país em paz (`rel > −75`) envia um avião até sua capital com um dilema diplomático (`random_events.json`). Aceitar inclina favor (`+12` com o remetente, `+4` bloco dele, `−5` blocos rivais); recusar gera `−4`.
- **Semanas 4 e 8:** escaramuças IA × IA (`step_scale = 0.30`).
- **Semanas Pares (2, 4, 6, 8, 10, 12):** avanço contínuo das frentes ativas (`step_scale = 0.20`).
- **Semanas 6 e 10 — Ataque Surpresa Hostil:** se `active_fronts < 2`, `tension ≥ 58/78/62` (Eras I/II/III) e houver rival com `rel ≤ −35`, chance `clamp(0.18 + (tension - 50) * 0.008, 0.14, 0.55)` de ataque direto — acionando ajuda defensiva aliada automática (`+6 PET`, `+6 ALI` se você tiver aliados).
- **Semana 7 — Flashpoints de Neutralidade (`neutrality_flashpoints.gd`):** se `non_aligned` e `tension ≥ 44` (`32%` de chance, cooldown 5T), dispara incidentes animados (comboio torpedeado, violação aérea, bloqueio portuário, ultimato de trânsito de tropas, rede de espionagem ou ultimato de embargo).
- **Fogo Amigo (`Clarification Dispatches`):** em guerras alinhadas (`tension ≥ 52`, `24%`, cooldown 6T), incidentes acidentais que podem escalar para **embargo bilateral imediato** se a relação cair para `≤ −80`.

### 2.3. Alianças, Apoio de Aliados, Embargos e Espionagem (Modo História)
- **Missões Diplomáticas de Ida e Volta (`$ 12M`, 2–4 rodadas):** cada encontro soma `+2.5` relação; ao concluir, pode gerar **Tratado Assinado** (`+14` rel, `+$ 10M`, `−2.5` tensão, `+2.0` resfriamento), **Contraproposta** (`+8` rel, `+6` recurso) ou **Recusa de Aliança Aberta** (neutros cautelosos abrem canal de Acordo Secreto).
- **Apoio de Bloco (Nv 1) e Alinhamento Formal (Nv 2):** para países `non_aligned`: Nv 1 libera ajuda trimestral do bloco (`+18` bloco / `−12` rivais); Nv 2 integra o jogador ao bloco (`+25` / `−25`, `+15 P&D`, `+10 PET`, `+10 MIN`).
- **Acordos Secretos (com neutros, `rel > −35`):** `$ 14M` iniciais + `$ 4M/T` rendem `+8` do recurso primário/turno, mas correm risco trimestral de exposição (`clamp(0.18 + tension/420 - espionagem*0.0012, 0.05, 0.45)`), gerando escândalo (`−6%` aprovação, `+5` tensão, `−18` com blocos rivais).
- **Reforços Aliados e Defesa Mútua (`diplomacy_system.gd`):**
  - *Passivo:* cada aliado (`rel ≥ 40` ou mesmo bloco com `rel ≥ 15`) soma **`+12` de poder defensivo** (teto `+36`) nas suas frentes defensivas.
  - *Ativo (`request_allied_defense_aid`):* custa `−4` relação com o aliado em troca de `+10%` progresso na frente, `−12` força inimiga, `+6 PET` e `+6 ALI`.
  - *Envio de Divisões (`send_allied_reinforcements`):* envia 1 divisão a um aliado (`+22` poder militar para ele, `+18%` na guerra dele, `+14` rel) recebendo *Lend-Lease* reverso (`+$ 15M`, `+8 P&D` e recursos).
- **4 Tipos de Embargo no Mercado Global (`market_system.gd`):** bloqueio por guerra ativa, hostilidade (`rel ≤ −45`), membro da Coalizão Anti-Hegemônica ou embargo bilateral por incidente (`embargoed_by_countries`).

### 2.4. Invasão, Intervenção de Terceiros, Combate e Ocupação (Modo História)
- **Declaração de Guerra (`declare_war_on_country`):**
  - **Contra membro de bloco formal:** `+14` tensão e `−40` relação com **todos os outros membros do mesmo bloco**.
  - **Contra país neutro (`non_aligned`):** `−6%` aprovação, `+10` tensão, reações ideológicas (`axis/pacific_empire +14`, `allies/pole_alpha −22`, `sovereign_league −18`, outros neutros `−15`) e **teste de Intervenção de Potência Garante**:
    ```text
    strategic_val     = (minerio + petroleo * 1.45 + alimentos * 0.55) / 45.0
    intervention_prob = clamp(0.22 + strategic_val * 0.34 + tension / 175.0, 0.08, 0.92)
    ```
    Se disparar, a potência rival mais forte reforça a frente invadida (`+32` força inimiga), cai para `−85` de relação e pode abrir uma 2ª frente contra você!
- **Resolução de Combate (`combat_resolver.gd`):**
  - **Poder do Jogador:** `(divisoes * 14 + arsenal_por_frente + defesa_aliada) * mult_ofensiva * mult_defesa_gabinete * fator_suprimento * fator_ciber`.
  - **Arsenal:** cada projeto soma `unidades * (combat_score / 3.2) * doutrina * confiabilidade * obsolescencia` (`1.0` Era atual, `0.78` 1 Era atrás, `0.55` 2+ Eras atrás; falha mecânica reduz eficiência para `0.60`).
  - **Penalidades:** sem combustível/alimentos (`PET < 2` ou `ALI < 4`) → **`−35%` de força** (`0.65×`); Era III com `ciber < 40` → `−10%`.
  - **Contra-ataque inimigo:** `×1.22` se você deixar `0` divisões na frente; `×1.25` se o inimigo integrar a **Coalizão Anti-Hegemônica**.
  - **Avanço (`-100..+100`):** `delta = clamp(((jogador - inimigo) / max(15, jogador + inimigo)) * 46.0 * step_scale, -24, +24)`.
- **Conquista e Doutrinas de Ocupação:**
  - Ao chegar em `+100%`, você recebe saque imediato (`+80%` da produção do alvo) e escolhe entre **Ocupação Cooperativa** (`30%` dos recursos + `$ 5M/T`, menor desgaste) ou **Ocupação Extrativa** (`70%` dos recursos + `$ 12M/T`, exige `1` divisão livre de guarnição permanente e eleva tensão `+3.0`).
- **Freios Anti-Snowball (História):** Custo quadrático de império (`6*N + 2.5*(N-1)²`), Fadiga de Guerra após 8 turnos contínuos, **Coalizão Anti-Hegemônica** (ao anexar `≥ 3` países ou liderar com `+38%` sobre o 2º colocado, recrutando rivais `rel < 25` com `−18` rel, embargo e `+25%` força) e **Sabotagem da IA** no Difícil/Maestria ≥ 9 (com aviso prévio de 1 turno, neutralizável com `Ciber ≥ 65`).

---

## 3. Modo Livre (`2026+` Sandbox · 40 Nações)

No Modo Livre, **todos os 39 países controlados pela IA** rodam a cada trimestre uma **Utility AI completa** (`core/free_mode/free_mode_ai_brain.gd`), com memória de legitimidade, medo, quebras de pacto e posse territorial dinâmica.

### 3.1. Os 4 Arquétipos (Personalidades Reais da IA)
Em `data/free_mode_nations.json`, as 40 nações distribuídas em 5 regiões recebem uma das 4 personalidades abaixo — que alteram diretamente tanto **o que a IA escolhe fazer** quanto **como ela responde às suas propostas**:

| Arquétipo | Países (Total) | Perfil Estratégico na Utility AI |
| :--- | :---: | :--- |
| **`peacemaker`** *(Pacificador)* | **8** (`bra`, `can`, `bol`, `che`, `sen`, `kaz`, `jpn`, `idn`) | Alta prioridade para propor tratados (`+18`), mediar paz em guerras de terceiros (`+22`) e liderar coalizões contra hegemônicos (`+10`). Penalidade de `−22` para tomar territórios livres e `+14%` de aceitação em propostas diplomáticas/paz. |
| **`regional_protector`** *(Protetor Regional)* | **13** (`usa`, `col`, `fra`, `gbr`, `pol`, `ukr`, `egy`, `eth`, `isr`, `ind`, `kor`, `vnm`, `pse`) | Foco em alianças de defesa (`+10%` aceitação), proteção de vizinhos/reconquistas (`+18`), contenção de hegemônicos (`+10`) e prontidão bélica (`+10`) quando a tensão sobe. |
| **`pragmatist`** *(Pragmático)* | **11** (`mex`, `arg`, `esp`, `deu`, `ita`, `zaf`, `ago`, `sau`, `chn`, `aus`, `irq`) | Prioriza crescimento econômico/P&D (`+8`) e tratados comerciais (`+14` utilidade, `+16%` aceitação em Comércio); entra em guerra apenas por cálculo claro de vantagem ou contenção. |
| **`opportunist`** *(Oportunista)* | **8** (`mar`, `nga`, `rus`, `tur`, `irn`, `pak`, `prk`, `ven`) | Maior propensão a instigar atrito (`+24`), declarar guerra (`+16`) e explorar fronteiras sem guarnição ou províncias ocupadas (`+18`); mais desconfiado em tratados (`−6%`). |

### 3.2. Como Cada País da IA Toma Decisões (Utility AI · 7 Ações)
A cada turno (`FreeModeTurnEngine`, Estágio 3), toda nação viva da IA executa:

1. **Manutenção de Guarnições:** aloca divisões livres até `3` na capital e `2` em províncias conquistadas; recruta `+1` divisão (`$ 20M + 5 MIN`) se `treasury ≥ 95` e `divisions < 7 + territorios * 2`.
2. **Avaliação dos 7 Candidatos de Ação** (varrendo seus vizinhos + o jogador, somando jitter determinístico `0..14` e escolhendo a **maior pontuação**):

```mermaid
flowchart TD
    AI["Nação IA (39 países por turno)"] --> GAR["1. Reabastecer Guarnições<br/>e Recrutar se Caixa ≥ $95M"]
    GAR --> EVAL["2. Calcular Utilidade das 7 Ações<br/>(Pesos do Arquétipo + Estado do Mundo + Jitter 0..14)"]
    EVAL --> A1["econ_rd (44 + bônus)<br/>+1.1 Ind, +1.0 Pesq, +6 P&D"]
    EVAL --> A2["propose_treaty (36+)<br/>Propõe ao jogador ou assina com IA"]
    EVAL --> A3["mediate_peace (26+)<br/>Esfria tensões em guerras ativas (-10)"]
    EVAL --> A4["instigate_friction (22+)<br/>Sobe tensão (+8..15); ≥82 inicia guerra!"]
    EVAL --> A5["declare_war (14+)<br/>Se tensão ≥58, ≥5 div e sem tratado"]
    EVAL --> A6["reclaim_or_seize (16+)<br/>Explora guarnição=0 (score 64+) ou ocupados"]
    EVAL --> A7["anti_hegemony_coalition (54+)<br/>Se algum país tem ≥3 territ., Medo≥58 ou Leg≤36"]
```

- **Detalhe importante sobre tratados pela IA:** no `FreeModeAIBrain`, a IA **nunca rompe voluntariamente** um tratado válido por capricho — tratados só são encerrados por vencimento, quebra feita pelo jogador, retaliação após intriga exposta (`false_flag` / espionagem descoberta) ou formação de **Coalizão Global de Contenção**.

### 3.3. Tratados Vinculantes, Favorabilidade (`0–100%`) e Traição (`treaty_system.gd`)
| Tratado | Duração | Resfriamento/T | Tensão Máx. | Benefícios Bilaterais por Turno | Trava de Guerra |
| :--- | :---: | :---: | :---: | :--- | :---: |
| **Não-Agressão (`non_aggression`)** | `12 T` | `−2.0` | `55` (+12) | Segurança mútua de fronteiras | **Bloqueia invasão** |
| **Comércio (`trade_resources`)** | `16 T` | `−1.5` | `48` (+12) | `+$ 6M` + `+5` do recurso primário + rotas mercantes 3D | **Bloqueia invasão** |
| **Aliança de Proteção (`alliance_protection`)** | `20 T` | `−3.0` | `36` (+12) | `+4 P&D/T` + **Defesa Mútua (`+22%` por aliado, teto `+45%`)** | **Bloqueia invasão** |

- **Chance de Aceitação (`compute_acceptance_chance`, sucesso se `≥ 0.42`):**
  ```text
  chance = base(0.72 NAP | 0.62 Comércio | 0.48 Aliança)
         - (tensao / 100) * 0.45
         + bonus_arquetipo_alvo (+0.14 peacemaker, +0.16 pragmatist comércio, +0.10 regional aliança, -0.06 opportunist)
         + ((legitimidade_proponente - 50) / 100) * 0.30
         - (medo_proponente / 100) * 0.25   [se alvo for peacemaker ou regional_protector]
         - 0.40 * quebras_de_pacto_proponente
  ```
- **Fórmula Exata da Favorabilidade Diplomática (`0–100%`, exibida no Mapa e Bastidores):**
  - Em guerra: `0%` (*Em Guerra*).
  - Em paz:
    ```text
    favorabilidade = clamp(
        88.0 - tensao * 0.85
        + tratados_ativos (+26 Aliança, +16 Comércio, +12 Não-Agressão)
        + (legitimidade_A - 55.0) * 0.25
        - medo_A * 0.18
        - quebras_de_pacto_A * 14.0
        + (4.0 se mesma região),
        0.0, 100.0
    )
    ```
    Faixas: `≥ 80` **Aliado Fiel** · `≥ 62` **Amigável** · `≥ 42` **Pragmático** · `≥ 24` **Desconfiado** · `< 24` **Hostil**.
- **Quebra de Tratado (Traição — `break_treaty`):**
  - Quebrador sofre **`−30` Legitimidade**, **`+18` Medo**, `pact_breaker_count += 1` (`−40%` na aceitação de todos os tratados futuros!), **`+45` tensão** com a vítima e **`+8` tensão com TODOS os outros 38 países do planeta**.
  - A vítima recebe alerta imediato e move `+1` divisão livre para defender sua capital no mesmo instante.

### 3.4. Bastidores / Intriga (`A ↔ B`, `intrigue_system.gd`)
Permite manipular a relação entre **dois terceiros países** (`A` e `B`):
- **Operações Pacíficas (0% exposição):** *Aproximação* (`$ 10M`, `−10` tensão, `+4` leg) e *Mediação de Paz* (`$ 16M`, `−18` tensão, `+8` leg, encerra guerra ativa entre `A` e `B`).
- **Operações Encobertas (com risco de exposição):** *Sussurro Diplomático* (`$ 12M`, `+16` tensão, `16%` risco), *Venda Encoberta de Armas* (`$ 18M` com retorno de `+$ 28M` = `+$ 10M` lucro, `+1` div para `A`, `+14` tensão, `24%` risco) e *Falsa Bandeira (`false_flag`)* (`$ 22M`, `+28` tensão, `34%` risco).
- **Ignição de Guerra:** se qualquer operação encoberta elevar `tensao(A, B) ≥ 78` (sem tratado travando), **`A` declara guerra a `B` automaticamente**.
- **Consequência de Exposição:** `A` e `B` **fazem as pazes imediatamente** (`tensao ≤ 18`), rompem tratados com o sabotador, elevam tensão contra ele (`+38` ou `≥ 90` em `false_flag`) e, no caso de **`false_flag` exposta, ambos declaram guerra conjunta contra o autor**!

### 3.5. Invasão, Combate, Conquista, Paz, Sobrecarga Imperial e Coalizão (Modo Livre)
- **Declaração e Trava (`territory_control_system.gd`):**
  - Exige `TreatySystem.can_invade(atacante, defensor) == true` (nenhum tratado ativo entre ambos).
  - Impacto moral depende do motivo: **Intervenção Estabilizadora (`0.50×`)**, **Reconquista de território ocupado (`0.55×`)** ou **Invasão direta (`1.00×` → `−10` Leg, `+12` Medo, tensão `≥ 88`)**.
- **Fórmula de Combate por Turno (`resolve_all_wars_turn`):**
  ```text
  tech       = 0.85 + research * 0.005
  bonus_ali  = min(0.45, aliancas_defensor * 0.22)
  arsenal    = clamp(soma(unidades * max(30, combat_score) * 0.055), 0, 120)
  forca_att  = (att_divs * 16 + att_arsenal) * att_tech * mult_ofensiva(1.18) * rand(0.94..1.06)
  forca_def  = (8 se gar==0 senao gar * 18 + def_arsenal) * def_tech * mult_ofensiva * (1 + bonus_ali) * rand(0.94..1.06)
  delta_prog = clamp(((forca_att - forca_def) / max(18, forca_att + forca_def)) * 68.0, -42, +56)
  ```
  - **Regra de Colapso sem Guarnição:** se `garrison_divisions == 0`, `delta_prog ≥ +46.0` por turno (território indefeso cai em 2–3 turnos).
  - **Controles Táticos do Jogador:** `−1 DIV`, `+1 DIV`, `MÁX` e **`OFENSIVA`** (`$ 12M + 5 PET`, avanço imediato `±14%` + multiplicador `1.18×`).
  - **Linha Visual no Mapa 3D:** `front_ratio = clamp((progress + 100) / 200, 0.15, 0.85)` e tendência `▲ AVANÇANDO` / `▼ RECUANDO` baseada em `last_delta`.
- **Anexação e Eliminação (`progress ≥ +100`):** o território troca `owner_id` dinamicamente no shader do mapa (`unrest = 28` se conquista estrangeira, `0` se reconquista da pátria). Se o antigo dono ficar com `0` territórios, é marcado como `is_eliminated = true`.
- **Cessar-Fogo e Paz Negociada (`propose_peace_or_ceasefire`):**
  ```text
  peace_score = 48.0 + vantagem_proponente * 0.45 + turnos_abertos * 6.5
              + (legitimidade - 55) * 0.25 + (32 se oferecer $25M) + (14 se oponente peacemaker)
  ```
  Aceita se `peace_score ≥ 45.0`: encerra a guerra, reduz tensão para `≤ 38` e sela uma **trégua vinculante de 6 turnos** (`non_aggression`).
- **Sobrecarga Imperial, Rebeliões em Dominó e Coalizão Global (`imperial_overstretch_system.gd`):**
  - Índice `overstretch_index = clamp((occ*7.5 + occ²*1.15) * (1 + fator_baixa_leg*0.95) + occ_sem_guarnicao*9.0, 0, 100)`.
  - Dreno fiscal a partir de `35` e perda de aprovação a partir de `55`.
  - **Rebeliões em Dominó (`overstretch ≥ 55`):** emite **alerta prévio rigoroso de 2 turnos**; depois disso, províncias com guarnição `≤ 1` sobem `+24` agitação/turno e, ao atingir `≥ 85`, declaram independência (revivendo o país original e espalhando `+16` de agitação às demais ocupações).
  - **Coalizão Global de Contenção:** armada quando `(occ ≥ 5 e leg < 55)` ou `(fatia ≥ 30% e medo ≥ 55)` ou `(false_flags_expostas ≥ 3 e occ ≥ 1)` ou `(fatia ≥ 50%)`. Emite **alerta prévio de 2 turnos**, recruta as **4 potências mais fortes**, cancela tratados com o jogador, eleva tensão para `92` e lança guerras coordenadas até que a ameaça seja desfeita e `overstretch < 30`.

### 3.6. As 10 Grandes Reviravoltas e os 8 Finais do Modo Livre
- **10 Reviravoltas (`free_mode_twists.json`):** cada uma dispara no máximo 1 vez (ex.: *Dossiê Vazado*, *Os Rivais Fazem as Pazes Contra Você*, *Primavera das Províncias*, *Cúpula de Genebra*, *Guerra Comercial do Petróleo e Lítio*, *Traição do Aliado Mais Próximo*, *Crise Eleitoral no Apogeu*, *Chantagem do Mercador de Armas*, *Rebelião de Governador de Ocupação* e *O Último Bastião* — prioridade 100% ao atingir `≥ 85%` do globo).
- **8 Finais Ativos (`free_mode_endings.gd`):**
  - **4 Vitórias:** *Soberano Absoluto do Globo* (`≥ 90%` territórios + aliados), *O Mestre das Sombras* (`≥ 60%` + `≥ 5` guerras instigadas + `Leg ≥ 60`), *Federação Global Pacífica* (`≥ 80%` aliados + `Leg ≥ 80`) e *Arquitetos do Caos Lucrativo* (`Caixa ≥ $ 2.5B` + `≥ 6` guerras alimentadas por venda de armas).
  - **4 Derrotas:** *O Império que Caiu* (perder tudo após pico `≥ 45%`), *Desmascarado pelo Mundo* (`≥ 3` falsas bandeiras expostas + queda/colapso), *Fragmentação Interna* e *Colapso do Regime* (após 2 turnos críticos consecutivos com aviso prévio).

---

## 4. Nota Honesta sobre Autorizações de Território e Passagem Militar

Para clareza total de design e eventual expansão futura (`v1.2+`):

- **O que o jogo JÁ possui hoje:**
  - **Trava de Guerra por Tratado (Modo Livre):** nenhum país pode invadir outro com tratado ativo (`Não-Agressão`, `Comércio` ou `Aliança`) sem rompê-lo formalmente e sofrer a punição global de traição.
  - **Apoio Defensivo Aliado:** aliados formais reforçam automaticamente a força de defesa em ambos os modos (`+12` até `+36` no Modo História; `+22%` até `+45%` no Modo Livre).
  - **Eventos de Direito de Trânsito (Modo História):** existem dilemas e flashpoints específicos (`dilem_transit_rights`, `fp_troop_transit_ultimatum`) com consequências diplomáticas e bélicas reais.
- **O que NÃO existe como mecânica sistêmica hoje:**
  - Não existe um tratado separado de **"Acesso / Passagem Militar"** (`military_access`) nem bloqueio logístico exigindo autorização de um terceiro país intermediário para declarar guerra a nações sem fronteira terrestre direta.
- **Sugestão de Evolução Futura (`v1.2+`):** caso queira aprofundar a logística geopolítica no Modo Livre, o caminho mais limpo em `core/free_mode/` é adicionar um 4º tratado **`military_access`** em `treaty_system.gd` e exigir em `declare_territorial_war()` que o alvo seja **(a) vizinho direto**, **(b) alcançável por mar** (ambos costeiros), ou **(c) acessível via cadeia de vizinhos com `military_access` ou `alliance_protection` ativa**.


---

## 9. Arquitetura Implementada na Versão `v1.4` (`GEO-1` a `GEO-5`)

Todas as lacunas geográficas, logísticas, de simetria IA/Jogador e de visualização de fronteiras identificadas na auditoria foram implementadas em `core/` (100% desacoplado de UI) e validadas pela **Suíte 25** (`tests/test_geopolitics_and_frontlines_v14.gd`):

1. **`GEO-1` — Verdade Geográfica Compartilhada (`core/territorial_access_system.gd` + `data/free_mode_nations.json`):**
   - Todas as 40 nações do Modo Livre agora possuem `land_neighbors` (grafo terrestre 100% simétrico) e `sea_zones` (conectadas via `SEA_ZONE_GRAPH`).
   - Apenas 4 nações são oficialmente sem saída para o mar (`bol`, `che`, `eth`, `kaz`); projeção naval exige conectividade marítima + frota operacional (`arsenal["ship"] >= 1` para jogador; costeiro + divisões/capacidade naval para IA).
2. **`GEO-2` — Passagem Militar Operacional & Elegibilidade Única (`core/military_access_system.gd` + `core/war_eligibility_service.gd`):**
   - Autorizações por alvo (`military_access_authorizations`) com escopo explícito (`transit` vs. `offensive_staging`), prazo (`expiry_turn`), teto de divisões (`max_divisions`) e justificativa diplomática em `pt-BR`.
   - Conceder passagem **não** puxa o país anfitrião como beligerante, mas eleva a tensão entre alvo e anfitrião (`+16` para `offensive_staging`, `+6` para `transit`).
   - Revogação durante guerra ativa segue a **Opção B**: 1 turno de graça (`revocation_pending` → suprimento `contested` `-12%`), seguido de corte (`revoked` → `blocked` `-28%`).
   - `WarEligibilityService.can_start_war()` é a fonte única de verdade tanto para Jogador quanto para Utility AI, Coalizão de Contenção e Modo História.
3. **`GEO-3` & `GEO-4` — `turn_snapshot`, Determinismo, Invariância à Ordem e Calibração de Paz (`core/free_mode/free_mode_ai_brain.gd`, `territory_control_system.gd`):**
   - `FreeModeAIBrain.process_all_ai_turn()` captura um `turn_snapshot` imutável e usa sub-seed determinística por país (`MAX_DECISION_JITTER = 4.5`), garantindo 100% de invariância à ordem do loop e replay determinístico idêntico.
   - Calibração de cessar-fogo (`base 36.0` vs. limiar `45.0` + bônus de múltiplas frentes no receptor) impede cessar-fogo gratuito no turno 0 em empate contra rivais não-pacifistas.
4. **`GEO-5` — Fronteiras Dinâmicas Bidirecionais em Shader (`scenes/map/free_mode_cartographic.gdshader`, `map_cartographic.gdshader`, `free_mode_shell.gd`, `world_map_25d.gd`, `free_mode_living_map_3d.gd`):**
   - Pintura progressiva bidirecional sobre o relevo cartográfico usando envoltória exata de 8 vértices isotrópicos por país: `progress > 0` expande a fronteira e cor do atacante sobre o defensor; `progress < 0` projeta a fronteira do defensor sobre o território do atacante, sempre com costura luminosa animada e sem alterar `owner_id` antes de `+100%`.
