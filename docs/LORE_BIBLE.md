# Bíblia Oficial de Lore, Histórias e Sistemas Narrativos — PROJETO HOLLOWAY

> **Finalidade deste documento:** Documento de referência canônica (sem prompts de execução) reunindo **todo o universo narrativo, enredos, história alternativa, eventos, diplomacia, autonomia das nações e finais** do **PROJETO HOLLOWAY** — cobrindo tanto o **Modo História (1938–2035+)** quanto o **Modo Livre (Globo Contemporâneo)**. Pode ser salvo diretamente em `docs/LORE_BIBLE.md` no repositório para consulta permanente da IA e da equipe.

---

## 1. Essência e Identidade do Universo

Em **Projeto Holloway**, o jogador **não controla um único governante mortal**, mas o **Estado-Maior / Alto Comando institucional de uma Nação**. Governos mudam em eleições, ministros entram e saem, tecnologias envelhecem — mas o destino da nação atravessa décadas inteiras.

- **Tema central:** A logística, a engenharia militar, a diplomacia nos bastidores e o custo humano por trás do poder geopolítico — tudo aquilo que jogos rasos de mapa escondem.
- **Princípio de narrativa:** O jogo usa **narrativa combinatória orientada a estado** (*Storylets*, *Tags de Memória Intergeracionais* e *Utility AI*), garantindo que cada campanha produza uma história própria sem roteiro fixo.
- **Dois modos complementares:**
  1. **Modo História (1938–2035+):** Arco épico em **6 Fases + Endgame Infinito**, atravessando Segunda Guerra Mundial, Paz e Reconstrução, Guerra Fria, Grande Paz Tecnológica, Terceira Guerra Mundial e Nova Ordem Global.
  2. **Modo Livre (Mundo Contemporâneo em Paz):** Sandbox global com **36 nações autônomas**, iniciando em paz equilibrada onde você e as IAs criam ou apagam guerras locais, assinam tratados vinculantes, disputam territórios e enfrentam ascensão e queda imperial.

---

## 2. MODO HISTÓRIA — Arco das 6 Fases e Endgame Infinito (1938 – 2035+)

| Fase | Período | Duração | Fantasia Dominante & Foco Estratégico |
| :--- | :--- | :--- | :--- |
| **1. Era I — Aço & Pólvora** | 1938 – 1945 | 32 turnos | Pré-guerra, rearmamento, formação de blocos e Segunda Guerra Mundial. |
| **2. Interlúdio I — Paz & Reconstrução** | 1945 – 1952 | 28 turnos | Desmobilização, eleições periódicas, Megaprojetos civis e gestação orgânica dos dois polos vencedores. |
| **3. Era II — Cortina & Átomo** | 1952 – 1989 | 48 turnos | Guerra Fria: dissuasão nuclear (guerra direta rara), espionagem, corrida armamentista e corrida espacial. |
| **4. Interlúdio II — Grande Paz & Era Digital** | 1990 – 2024 | 44 turnos | Globalização, comércio, corrida por semicondutores, IA, ciberdefesa e realinhamento de blocos. |
| **5. Era III — Malha & Órbita** | 2025 – 2035 | 40 turnos | Terceira Guerra Mundial tecnológica: drones autônomos, radar furtivo AESA, mísseis hipersônicos e ciberguerra. |
| **6. Endgame Infinito — Nova Ordem Global** | 2035+ | Infinito | Continuidade pós-epílogo com crises energéticas, rebeliões imperiais, sucessão de blocos e tecnologias experimentais. |

### Transições Orgânicas e Depreciação Tecnológica
- **Era I → Paz I → Era II:** O bloco vencedor da Segunda Guerra não permanece unido — suas **duas maiores superpotências racham ideologicamente**, fundando o **Polo Alfa** e o **Polo Beta** da Guerra Fria. Projetos desenhados na Era I passam a operar a **`78%`** de eficiência na Era II.
- **Era II → Paz II → Era III:** O investimento científico da Guerra Fria (`TechLeap`) define quantos módulos de vanguarda da Era III (drones, AESA, hipersônicos, ciberdefesa) você já traz desbloqueados em 2025. Projetos da Era I caem para **`55%`** e da Era II para **`78%`**.
- **Megaprojetos de Paz (Efeito Zeigarnik):** Obras de 8 a 14 turnos nos períodos de paz (*Plano de Reconstrução Industrial*, *Programa Espacial*, *Rede de Semicondutores*, *Escudo Antimísseis*, *Usinas Limpas*) mantêm sempre objetivos de curto, médio e longo prazo desalinhados para evitar qualquer turno vazio.

---

## 3. Motor de História Alternativa (6 Cenários de Virada Mundial em 1938)

Ao iniciar uma Nova Carreira no Modo História, o jogador escolhe entre **Linha Histórica (1938 Clássico)** ou **Linha Divergente**, onde 1 ou 2 grandes viradas políticas reorganizam o mapa logo no início, sempre justificadas por um **Boletim de Imprensa / Telegrama**:

| ID | Cenário | História Explicativa (Manchete de 1938) | Mudança nos Blocos & Consequência |
| :--- | :--- | :--- | :--- |
| `alt_washington_hardline` | **Washington Linha-Dura** | Eleição turbulenta nos EUA elege um presidente autoritário e revisionista que rompe com Londres e firma pacto industrial com Berlim. | EUA migram para o Eixo (`deu + usa`); Reino Unido e URSS se aproximam. O Atlântico vira zona de pressão dupla sobre o Brasil. |
| `alt_berlin_moscow_pact` | **Pacto Berlim–Moscou Permanente** | Alemanha e União Soviética convertem o pacto de não-agressão em aliança militar euroasiática contra as potências marítimas. | `deu` e `ussr` lutam no mesmo bloco; EUA, Reino Unido e Japão reagem. Exige superioridade naval/aérea para conter o colosso terrestre. |
| `alt_berlin_democratic_coup` | **Golpe Democrático em Berlim** | Oficiais moderados derrubam a cúpula radical alemã; Berlim se aproxima de Londres enquanto Moscou e Tóquio escalam o conflito. | `deu` migra para os Aliados; `ussr` e `jpn` assumem liderança revisionista. Inverte toda a Europa e a Guerra Fria futura. |
| `alt_sovereign_south` | **Liga Soberana do Sul** | Cúpula no Rio de Janeiro une Brasil, Irã e Suíça em um 4º bloco econômico-militar contra a pressão das superpotências. | Cria o bloco `sovereign_league` com comércio preferencial de minério, petróleo e capital, permitindo liderar um polo próprio. |
| `alt_pacific_isolation` | **Império do Pacífico Isolado** | Tóquio rompe com o Eixo europeu para buscar hegemonia asiática independente, disputando petróleo com EUA e URSS ao mesmo tempo. | `jpn` age como potência hostil autônoma no Pacífico, gerando guerras triangulares IA × IA e isolando Berlim. |
| `alt_atlantic_fracture` | **Fratura Atlântica** | Crise financeira em Londres força o Reino Unido a buscar tratados bilaterais com neutros, enfraquecendo a aliança anglo-americana. | Relação `gbr ↔ usa` cai drasticamente; Londres oferece patentes e ouro em disputa direta pelo apoio de Brasil, Suíça e Bolívia. |

---

## 4. As 9 Potências do Modo História & Prólogo Eleitoral (30 Debates)

### Arco Narrativo das 9 Nações em 1938
1. **Brasil (`bra`):** Gigante atlântico em industrialização disputado pelos grandes blocos; dilema entre siderurgia/saneamento e rearme, sob risco de navios mercantes torpedeados se neutro.
2. **Alemanha (`deu`):** Parque industrial e blindado de ponta correndo contra escassez severa de petróleo (`+3/T`).
3. **União Soviética (`ussr`):** Colosso continental de vastos recursos e exército enorme, mas saneamento frágil e risco de guerra em duas frentes.
4. **Estados Unidos (`usa`):** Arsenal industrial entre dois oceanos (2 frotas costeiras), com eleitorado exigente quanto a gastos de guerra.
5. **Reino Unido (`gbr`):** Império marítimo de alta ciência dependente de rotas oceânicas de petróleo e alimentos.
6. **Suíça (`che`):** Fortaleza alpina sem mar, líder em finanças, saúde e P&D, dependente de diplomacia cirúrgica e acordos secretos.
7. **Bolívia (`bol`):** Altiplano rico em minérios estratégicos sem saída para o mar (desafio extremo contra atraso sanitário/industrial e cobiça externa).
8. **Irã (`irn`):** Encruzilhada petrolífera (`+22/T`) cobiçada por todas as superpotências.
9. **Japão (`jpn`):** Potência naval e aérea no Pacífico com gargalo dramático de petróleo (`+2/T`) e minério (`+6/T`).

### Estrutura do Prólogo Eleitoral (14 Dias · 5 Debates · Repercussão `1.5×`)
- **Sorteio de 5 debates dentre 30** (dias 1, 4, 7, 10 e 14), combinando:
  - **15 Debates Base dos 5 Pilares:** Saúde & Saneamento (`deb_health_1..3`), Indústria & Economia (`deb_industry_1..3`), Defesa & Mobilização (`deb_defense_1..3`), Ciência & Oficina (`deb_science_1..3`) e Política Externa (`deb_diplomacy_1..3`).
  - **5 Debates de História Alternativa:** *Eixo Washington–Berlim*, *Colosso Euroasiático*, *Nova República Alemã*, *Cúpula do Sul* e *Tempestade no Pacífico* (disparados quando a virada correspondente está ativa em 1938).
  - **5 Debates de Identidade Nacional:** *Aço e Amazônia* (`bra`), *Sede de Petróleo* (`jpn`), *Cofre dos Alpes* (`che`), *Estanho do Altiplano* (`bol`) e *Ouro Negro do Golfo* (`irn`).
  - **5 Debates Universais de Estado:** *Imprensa em Pré-Guerra*, *Jornada nas Fábricas*, *Cientistas Exilados*, *Portos e Marinha Mercante* e *Lei de Recrutamento*.
- **Dinâmica de Repercussão:** Escolher *Promessa* ou *Austeridade* multiplica o peso eleitoral do debate seguinte por `1.5×` e puxa automaticamente o tema que cobra coerência. Promessas vinculantes vencem até o Turno 4 (cumprir dá `+8%` Aprovação e `+$ 20M`; quebrar aplica `-10%` Aprovação).

---

## 5. Storylets, 30 Eventos Aleatórios Orgânicos & Cicatrizes Intergeracionais

### As 10 Cicatrizes Intergeracionais (`memory_tags`)
Decisões marcantes na Era I gravam tags permanentes no save que **ecoam na Guerra Fria (Era II) e na 3ª Guerra (Era III)**:
1. `secret_pact_ww2` → Chantagem diplomática ou vazamento de arquivo na Guerra Fria.
2. `hired_rogue_scientists` → Salto em propulsão/radar na Era II, mas escândalo ético internacional.
3. `crushed_workers_strike` → Organização sindical clandestina cobrando direitos nas eleições da Paz I.
4. `betrayed_ally_ww2` → Desconfiança histórica permanente em cúpulas da Era II e Era III.
5. `neutral_profiteer` → Acúmulo de ouro/reservas na Era I desperta pressão de embargos na Era II.
6. `forced_extraction_colony` → Movimentos separatistas financiados por rivais na Guerra Fria.
7. `nuclear_arms_pioneer` → Corrida armamentista acelerada e crise de mísseis exclusiva na Era II.
8. `peace_mediator_legacy` → Convites para sediar conferências globais de paz na Paz II e Era III.
9. `faustian_bailout_debt` → Credores internacionais cobram concessões estratégicas décadas depois.
10. `autonomous_weapons_first` → Dilema ético global e ciberguerra intensificada na Era III.

### Banco de 30 Eventos Orgânicos (Disparam Mesmo Quando o País Vai Bem)
- **Oportunidades (8):** *Descoberta de Jazida Profunda*, *Poço Petrolífero Inédito*, *Cientista Refugiado com Patente*, *Safra Agrícola Recorde*, *Boom de Exportações Industriais*, *Inovação Acidental na Oficina*, *Voluntariado Patriótico*, *Veio de Terras Raras (Era III)*.
- **Imprevistos (8):** *Tempestade Atlântica/Pacífica*, *Greve Relâmpago nas Docas*, *Incêndio em Siderúrgica*, *Vazamento de Protótipo na Oficina*, *Falha em Teste de Motor*, *Surto Sazonal em Quartéis*, *Sabotagem Ferroviária*, *Apagão Cibernético Regional (Era III)*.
- **Lore & Política Interna (8):** *Escândalo na Imprensa*, *Marcha Pacifista nas Universidades*, *Rivalidade entre Generais*, *Exposição Industrial Nacional*, *Comissão Parlamentar sobre a Guerra*, *Doação de Empresários Patriotas*, *Telegrama Criptografado Interceptado*, *Mutirão Comunitário de Saúde*.
- **Marcos Históricos de Era (6):** *Corrida Espacial: Primeiro Satélite (Era II)*, *Crise no Canal Estratégico (Era II)*, *Tratado de Não-Proliferação (Era II)*, *Revolução de IA Militar (Era III)*, *Constelação Orbital Comercial (Era III)*, *Cúpula Energética Global (Era III)*.

### Diretor de Ritmo Dramático & Neutralidade Pressionada
- **Diretor Dramático:** Monitora o calor da partida — se o jogador está vencendo fácil por vários turnos, injeta crises ou reviravoltas; se está à beira do colapso, oferece **Pactos Faustianos** (salvam o país agora gravando uma cicatriz futura).
- **Neutralidade Pressionada (*Flashpoints* Animados):** Ficar neutro nunca é "modo invisível". O mapa anima incidentes reais (ex.: *navio mercante brasileiro levando minério para a Suíça torpedeado por submarino alemão*, *violação de espaço aéreo*, *bloqueio portuário*), pausando o relógio e pressionando o jogador a escolher um lado ou pagar preço alto para manter a neutralidade.
- **Missões Diplomáticas *Inbound* & Esclarecimentos:** Outras nações despacham seus próprios aviões diplomáticos até a sua capital trazendo ofertas que inclinam seu favorecimento para o bloco delas; e incidentes acidentais de patrulha geram pedidos formais de esclarecimento/indenização.

---

## 6. Dificuldade Anti-Snowball & Os 9 Finais do Modo História

### 5 Freios Matemáticos contra "Fácil Demais"
1. **Reequilíbrio de Receita Inicial:** elimina superávit gratuito exagerado no Turno 1.
2. **Custo de Império (*Overextension*):** territórios ocupados cobram administração e guarnição (Doutrina Cooperativa vs. Extração Militar Forçada com risco de rebelião).
3. **Fadiga de Guerra Progressiva:** guerras longas derrubam a aprovação popular, exigindo armistícios ou gestão interna.
4. **Coalizão Anti-Hegemônica da IA:** potências rivais aplicam embargo coordenado e aliança defensiva se o jogador disparar na liderança.
5. **IA com Evolução Bélica Equivalente:** atualiza tiers de armamento por era e contra-ataca fronteiras desguarnecidas.

### 3 Modos de Dificuldade Globais
- **Fácil (Recruta · 40–60h jornada):** Receita `1.05×`, IA `0.80×`, aviso de crise `3T`, sem derrota abrupta.
- **Médio (Estrategista · 60–90h jornada):** Receita calibrada `0.82×`, IA `1.00×` com coalizões, aviso `2T`, derrota após 3 turnos em colapso.
- **Difícil (Alto Comando · 120–150h jornada):** Receita rígida `0.70×`, IA `1.25×` agressiva, aviso `1T`, derrota rigorosa (2 turnos em colapso ou 2 frentes perdidas).

### Os 9 Finais do Modo História (1938 – 2035)
1. **Hegemonia Global Absoluta (Vitória Suprema):** 1º no Índice de Superpotência na Era III + ≥ 2 conquistas ou liderança absoluta do bloco.
2. **Arquiteto da Nova Ordem (Vitória Diplomática):** Bloco vence Era I e Era III + ≥ 3 aliados formais + Aprovação ≥ 68%.
3. **Vanguarda Tecnológica (Vitória Científica):** Pesquisa ≥ 88 + Ciberdefesa ≥ 80 + ≥ 3 projetos de Era III em serviço.
4. **Potência da Paz Armada (Vitória Soberana):** Concluir a campanha com neutralidade ou zero guerras ofensivas + Saúde ≥ 75 + Aprovação ≥ 75%.
5. **Império de Ferro (Vitória Autoritária):** ≥ 3 conquistas militares + Tensão ≥ 75 ou Aprovação < 50%.
6. **Sobrevivente da História (Vitória Padrão):** Resistir até o fim da 3ª Guerra sem cair.
7. **Capitulação Territorial (Derrota Militar):** Perder 2 frentes defensivas na mesma era (após alerta).
8. **Golpe de Estado (Derrota Política):** Aprovação < 15% persistente ou lealdade do Gabinete < 20%.
9. **Falência Soberana (Derrota Fiscal):** Caixa abaixo de `-$ 150M` persistente sem recuperação.

---

## 7. MODO LIVRE — O Globo Contemporâneo em Paz, Intriga e Dominação

### Premissa e 36 Nações Ativas
Acessado pelo botão **MODO LIVRE** na Tela Inicial (com save próprio `free_mode_autosave.json`), o Modo Livre começa em **paz global contemporânea** (tensões bilaterais equilibradas entre `5` e `25`), mantendo **Eleições**, **Formação de Gabinete** e **Oficina Modular**, mas abrindo o globo inteiro com **36 nações estratégicas**:
- **Américas (7):** Brasil, EUA, Canadá, México, Argentina, Colômbia, Bolívia.
- **Europa (8):** Espanha, França, Alemanha, Reino Unido, Itália, Polônia, Suíça, Ucrânia.
- **África (7):** Senegal, Marrocos, Egito, Nigéria, África do Sul, Etiópia, Angola.
- **Oriente Médio & Eurásia (6):** Rússia, Turquia, Irã, Arábia Saudita, Israel, Cazaquistão.
- **Ásia & Oceania (8):** China, Índia, Japão, Coreia do Sul, Indonésia, Vietnã, Paquistão, Austrália.

### Cérebro Autônomo das 35 Nações (`Utility AI`)
Cada país não controlado pelo jogador analisa seus próprios recursos, ameaças, poder relativo e personalidade para escolher autonomamente entre **7 decisões**:
1. **Desenvolver Economia / P&D / Arsenal**;
2. **Propor Tratados Vinculantes** (ao jogador ou a outras IAs);
3. **Mediar Paz (`A ↔ B`)** para proteger rotas comerciais;
4. **Instigar Atrito (`A ↔ B`)** para lucrar ou enfraquecer rivais;
5. **Declarar Guerra & Conquistar Território**;
6. **Reconquistar / Tomar Território Ocupado** (inclusive atacar territórios que o jogador já conquistou ou invadir o território natal do jogador se desguarnecido);
7. **Formar Coalizão Anti-Hegemônica** contra qualquer potência que ameaçar dominar o globo.

- **4 Personalidades Diplomáticas (Julgamento de "Certo vs. Errado"):** *Pacificador/Mediador*, *Oportunista/Instigador*, *Protetor Regional* e *Pragmático/Comerciante*, reagindo aos dois eixos do jogador: **Legitimidade (`0–100`)** e **Temor (`0–100`)**.

### Posse Dinâmica de Territórios, Tratados Vinculantes e "Mexer os Pauzinhos"
- **Posse Real (`owner_id`):** Conquistar um país torna o território fisicamente seu no mapa; você precisa alocar **guarnições** para proteger tanto sua capital quanto suas conquistas contra contra-invasões de outras potências. IAs também conquistam territórios entre si.
- **Tratados Vinculantes (Trava de Invasão):**
  - *Pacto de Não-Agressão (12T)*, *Tratado Comercial & Recursos (16T)* e *Aliança / Proteção Formal (20T)* **bloqueiam/proíbem invadir o parceiro** enquanto ativos, entregando recursos com desconto e defesa mútua.
  - Invadir antes do prazo exige **Romper Tratado (Traição)** — derrubando `-30` Legitimidade, dando `1T` de aviso ao alvo e aplicando a marca **"Quebrador de Pactos"** (`-40%` aceitação global de futuros tratados).
- **Engenharia de Intriga (Ex.: Senegal ↔ Espanha):**
  - 6 operações sobre qualquer par `A ↔ B` ou nação: *Conversa de Aproximação*, *Mediação de Paz*, *Sussurro Diplomático (+16 tensão)*, *Operação de Bandeira Falsa (+28 tensão, risco de exposição)*, *Apoio Militar Encoberto* e *Intervenção "Estabilizadora"* (permite tomar país desgastado em guerra com metade da penalidade global).
  - Se você for **desmascarado** em uma bandeira falsa, os dois países podem **fazer paz imediata entre si e declarar guerra conjunta contra você**.

### 10 Grandes Reviravoltas do Modo Livre
1. *Dossiê Vazado na Imprensa Mundial* (agente capturado expondo sua intriga).
2. *Os Rivais Fazem as Pazes Contra Você* (cessar-fogo conjunto contra o manipulador).
3. *A Primavera das Províncias* (rebeliões coordenadas em 3 territórios ocupados).
4. *Cúpula da Paz em Genebra* (tentativa global de frear armas avançadas e tensões).
5. *Guerra Comercial do Petróleo / Lítio* (cartel triplicando preços no Mercado Global).
6. *Traição do Aliado Mais Próximo* (parceiro que você ajudou a crescer vira superpotência rival).
7. *Crise Eleitoral no Apogeu do Império* (oposição propõe desmontar a máquina bélica).
8. *Chantagem do Mercador de Armas* (ameaça de expor vendas para os dois lados de uma guerra).
9. *Rebelião de um Governador de Ocupação* (declaração de independência levando parte da guarnição).
10. *O Último Bastião* (aos 85% do mapa, as últimas nações livres lançam ofensiva final unificada).

### Os 8 Finais do Modo Livre
1. **Soberano Absoluto do Globo (Vitória de Dominação):** ≥ 90% do mapa sob seu controle/aliança.
2. **O Mestre das Sombras (Vitória de Intriga):** ≥ 60% do globo + ≥ 5 guerras instigadas + Legitimidade ≥ 60.
3. **Federação Global Pacífica (Vitória Diplomática):** ≥ 80% das nações em aliança/federação + Legitimidade ≥ 80.
4. **Arquitetos do Caos Lucrativo (Vitória Econômica):** `$ 2,5B+` em reservas vendendo armas para ≥ 6 guerras locais.
5. **O Império que Caiu (Queda Pós-Apogeu):** Chegar a ≥ 45% do globo e depois perder conquistas até capitular.
6. **Desmascarado pelo Mundo (Derrota Diplomática):** Exposto em ≥ 3 bandeiras falsas e derrotado pela Coalizão Global.
7. **Fragmentação Interna (Derrota Política):** Golpe ou queda de aprovação sob sobrecarga imperial.
8. **Colapso da Máquina de Guerra (Derrota Fiscal):** Falência soberana causada pelo custo de império.

---

## 8. Ecossistema de Retenção Offline (Zero Propagandas)

- **Recap "Anteriormente em...":** 3 frases telegráficas reais ao clicar em *Continuar Carreira*, eliminando perda de contexto após dias sem jogar.
- **Derrota Produtiva:** Toda derrota grava um registro histórico e desbloqueia dossiês/doutrinas permanentes em `user://profile_legacy.json`.
- **Sala de Legado & Árvore Contrafactual ("E se?"):** Exibe os **17 Finais totais** (9 do Modo História + 8 do Modo Livre) com silhuetas misteriosas dos bloqueados e o Museu de Veículos da Oficina.
- **Escada de Maestria Oculta (Níveis 1–10):** Revelada somente após a primeira vitória, empilhando modificadores de elite.
- **Desafio Semanal 100% Offline:** Usa a data local (`YYYY-WW`) como seed determinística para gerar cenários curtos de 15–20 min sem servidor — e prepara perfis exportáveis por seed para o futuro modo online.
