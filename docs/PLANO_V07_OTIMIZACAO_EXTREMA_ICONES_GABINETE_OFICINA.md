# Plano Mestre de Implementação v0.7 — PROJETO HOLLOWAY

> **Escopo:** Evolução profunda de **Performance Mobile Extrema (piso de 2 GB–4 GB de RAM)**, **Identidade Visual sem Emojis**, **Alinhamento de HUD**, **Consistência de Blocos**, **Formação Estratégica de Gabinete**, **Oficina Expandida por Era com Paginação**, **Automação Militar/Logística** e **Barra Lateral de Arsenal** — mantendo 100% de operação offline, arquitetura `core/` desacoplada da UI e testes headless automatizados em Godot 4.7.2 (`gl_compatibility`).

---

## 1. Estudo de Limite Mínimo de Hardware & Otimização Extrema (2 GB a 4 GB RAM)

### 1.1 Diagnóstico Real do Código Atual (Por que o aparelho de 4 GB travava)

A auditoria direta do projeto revelou **6 gargalos concretos** que explicam tanto a lentidão geral em aparelhos de 4 GB RAM quanto a travada longa logo após vencer a eleição:

| # | Gargalo Detectado no Projeto | Impacto Real em Celular 2–4 GB (Mali-G52 / Adreno 610) |
|---|---|---|
| 1 | **4 passes de framebuffer `1080×2400` por quadro:** `_subviewport` (Mapa 2D) → `_mini_subviewport` (3D `transparent_bg=true`, `UPDATE_ALWAYS`) → `BackBufferCopy` (`COPY_MODE_VIEWPORT` + `glGenerateMipmap`) → Viewport raiz + `grain_subtle.png` em tela cheia | Estoura a banda de memória de GPUs mobile *tile-based* (TBDR), derrubando FPS de 60 para 12–20 FPS mesmo com o jogo **pausado** |
| 2 | **`BackBufferCopy` + `hint_screen_texture` ativos até no modo `eco`:** `liquid_glass.gdshader` continuava forçando cópia completa do framebuffer e leitura de mipmaps em todo painel | Em TBDR (Mali/PowerVR/Adreno de entrada), cada `BackBufferCopy` força *tile-flush* para a RAM principal e relê 10 MB+ por quadro |
| 3 | **Ausência de detecção de RAM física e GPUs intermediárias de 4 GB:** `PerformanceManager` não consultava `OS.get_memory_info()["physical"]` e deixava chips como Adreno 618/619, Mali-G57/G68 e Helio G85/G99 caírem em `balanced` | Aparelhos de 4 GB rodavam blur 5-tap + 3D em escala `1.0×` + 4 passes full-res |
| 4 | **VRAM pesada de mapas + decodificação CPU no boot:** `world_base.png` (`4096×2048`), `world_borders.png` (`4096×2048`) e `world_id_map.png` (`2048×1024`, **`compress/mode=0` = 8 MB descomprimido**) + `131.072` chamadas a `get_pixel()` no startup + cópia 4K animada no `TitleScreen` | Pico de RAM/VRAM de ~95–120 MB apenas em mapas + ~400–600 ms de travada de CPU |
| 5 | **Música em `.wav` PCM descomprimido:** `era_1/2/3.wav` (689 KB × 3) + `ambient_theme.wav` (258 KB) | ~2,3 MB de áudio não comprimido na RAM e no APK |
| 6 | **Travada pesada pós-eleição (`enter_campaign`):** ao clicar em assumir o governo, executa de uma só vez no mesmo frame: `SaveManager.save_game()` (I/O + SHA-256), carga de música, `populate_countries()`, **duas chamadas seguidas** a `refresh_state()`, **duas chamadas** a `_layout_game_shell()` e **primeira compilação síncrona de todos os shaders GLES3 + upload das texturas 4K** quando `_game_shell.visible = true` | Congelamento visível de 2 a 5 segundos exatamente na transição eleição → governo |

### 1.2 Piso Mínimo de Hardware Alvo (Especificação de Engenharia)

| Faixa de Hardware | RAM Física | Orçamento Seguro do App | CPU Mínima | GPU Mínima | Meta de Fluidez |
|---|---|---|---|---|---|
| **Piso Absoluto (`ultra_light`)** | **2 GB RAM** (OS usa ~1,2–1,4 GB) | **≤ 160 MB RAM** (pico < 210 MB) | Quad-core Cortex-A53 1.4 GHz | Mali-G31 / Mali-T820 / PowerVR GE8320 / Adreno 505 | **30–60 FPS** estáveis, zero kill do Android LMK |
| **Entrada / Leve (`eco`)** | **3–4 GB RAM** | **≤ 230 MB RAM** | Octa-core entry (Helio G35/G85, Unisoc T606, SD 662/680) | Mali-G52 / Mali-G57 / Adreno 610–616 | **60 FPS lisos** sem aquecimento |
| **Intermediário (`balanced`)** | **6 GB RAM** | **≤ 320 MB RAM** | Snapdragon 7xx / Dimensity 7xx | Adreno 619–642 / Mali-G68 | **60 FPS** com Liquid Glass refrativo real |
| **Topo de Linha (`high` / `ultra`)** | **8 GB+ RAM** | **≤ 420 MB RAM** | Snapdragon 8xx / Dimensity 8xxx–9xxx | Adreno 7xx–8xx / Immortalis / Mali-G715+ | **60–120 FPS** com 9-tap + MSAA |

### 1.3 Arquitetura de Otimização Extrema (5 Camadas)

1. **Liquid Glass Analítico Zero-Copy para `ultra_light` e `eco` (Fim do custo de `BackBufferCopy` em ≤ 4 GB):**
   - Criar `scenes/ui/shaders/liquid_glass_lite.gdshader`: shader puramente analítico (zero `hint_screen_texture`, zero `BackBufferCopy`, zero `glGenerateMipmap`) com translucidez fumê calibrada, menisco ótico superior de 3 px, brilho especular líquido e gradiente de profundidade por Era.
   - Em `ultra_light` e `eco`, `_glass_backbuffer.enabled = false` (`COPY_MODE_DISABLED` / removido da cadeia de renderização) e o overlay fullscreen `grain_subtle.png` é desligado → **corta o custo de GPU da UI em ~80–90%** mantendo a mesma identidade visual elegante sem bordas rígidas.
   - Em `balanced`/`high`/`ultra`, o `BackBufferCopy` só fica ativo quando a aba ativa é `"map"` (quando uma aba opaca como País/Gabinete/Oficina cobre a tela, desativa automaticamente!).
2. **Renderização Sob Demanda dos `SubViewport` (Demand-Driven Frame Gating):**
   - Quando o relógio está **pausado**, sem gesto de arraste/zoom e sem avião diplomático ou frente ativa animando, `_subviewport` e `_mini_subviewport` entram automaticamente em `UPDATE_DISABLED` (após 1 frame de settle com `UPDATE_ONCE`), caindo o uso de GPU de ~90% para **< 5%** em repouso!
   - Em `ultra_light` e `eco`, aplicar `stretch_shrink = 2` no `_mini_subviewport` 3D (renderiza miniaturas em meia resolução `540×1200` → **-75% pixels 3D**) e limitar atualização das miniaturas animadas a 24–30 Hz em `ultra_light` (imperceptível em unidades lentas, enorme economia de GPU/bateria).
   - Ativar `OS.low_processor_usage_mode = true` em `ultra_light`/`eco` quando em menus estáticos ou jogo pausado.
3. **Corte Radical de VRAM & Boot Instantâneo (`< 1 ms`):**
   - Pré-assar `assets/map/world_hitgrid.bin` (`128 KB` brutos) via script de build (`tools/bake_id_map_edges.gd`) para que `WorldMap25D` leia direto com `FileAccess.get_file_as_bytes()` — eliminando 100% das `131.072` chamadas a `get_pixel()` e o pico de 8,4 MB de `Image` no startup!
   - Reduzir `world_id_map.png` de `2048×1024` para `1024×512` (`8 MB → 2 MB` de VRAM, **-75%**) preservando bordas nítidas via `world_borders.png`; limitar `world_base.png` / `world_borders.png` via `process/size_limit=2048` com ETC2/ASTC VRAM Compressed (`~64 MB → ~12 MB` VRAM!).
   - Converter `era_1.wav`, `era_2.wav`, `era_3.wav` e `ambient_theme.wav` para **OGG Vorbis** (streaming leve, **-85% RAM/APK**).
   - No `TitleScreen`, desligar `_process` quando invisível e não duplicar texturas pesadas desnecessariamente.
4. **Detecção Real de RAM + GPU + CPU em `PerformanceManager`:**
   - Ler `OS.get_memory_info()` (`physical` em MB) + `RenderingServer.get_video_adapter_name()` + `OS.get_processor_count()`:
     - `RAM ≤ 2.6 GB` → `ultra_light` automático;
     - `RAM ≤ 4.6 GB` ou GPU de entrada (Mali-G31/G51/G52/G57, Adreno 4xx/5xx/610/612/616/618, PowerVR) → `eco` automático;
     - Governador anti-travamento capaz de descer até `ultra_light` se o frame médio ultrapassar 22 ms por 2,5 s.
   - Exibir nas Configurações os dados reais detectados (`RAM`, `GPU`, `Perfil Ativo`) + novo botão de preset **Ultra-Leve (2 GB RAM)**.
5. **Fim Definitivo da Travada Pós-Eleição (`< 120 ms`):**
   - **Shader Warm-up silencioso no boot:** renderizar por 1 frame um micro-container 4×4 fora da tela com `map_cartographic.gdshader` e `liquid_glass*.gdshader` durante o `TitleScreen` para que o driver GLES3 compile os shaders antes do jogador sequer abrir a eleição.
   - **Remoção de trabalho duplicado:** eliminar a chamada redundante a `refresh_state()` e `_layout_game_shell()` dentro de `enter_campaign()`.
   - **Entrada em micro-estágios (`await get_tree().process_frame`):** enquanto o jogador escolhe seu Gabinete pós-eleição (ou durante uma transição rápida de 2–3 frames com barra de posse), carregar mapa → áudio → UI → autosave diferido em frames separados, zerando qualquer congelamento perceptível.

```mermaid
flowchart LR
    A["Fim da Eleição"] --> B["Formação do Gabinete\n(Mapa pré-aquece em 3 micro-frames)"]
    B --> C["Posse Confirmada\n(< 120 ms, sem travada)"]
    C --> D{"Perfil de Hardware\n(OS.get_memory_info + GPU)"}
    D -->|"≤ 2,5 GB"| E["Ultra-Leve\nZero-Copy Glass · 3D 0.5× · Idle 0 Hz"]
    D -->|"3–4 GB"| F["Econômico\nZero-Copy Glass · 3D 0.5× · 60 FPS"]
    D -->|"6 GB+"| G["Equilibrado / Alta / Ultra\nBackBufferCopy só no Mapa · Kawase 5/9-tap"]
```

---

## 2. Menu Inicial Limpo, Sofisticado e com Créditos Reais

- **Arquivo:** [title_screen.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/ui/title_screen.gd)
- **Remoções:** eliminar o rodapé técnico genérico (`"SIMULAÇÃO DETERMINÍSTICA · 100% OFFLINE · MOBILE VERTICAL"`) e qualquer texto redundante que não agregue ao clima do jogo.
- **Refino visual e informativo:**
  - Manter o emblema centralizado com halo suave, título **PROJETO HOLLOWAY**, linha temporal das 3 Eras e botões principais amplos com ícones vetoriais (sem `★` ou `▶` em texto cru).
  - Novo rodapé elegante e discreto exibindo informações autênticas de produção:
    - **Versão do aplicativo** (lida de `ProjectSettings` / constante central `APP_VERSION`, ex.: `v0.7.0`),
    - **Créditos do desenvolvedor:** `Desenvolvido por Alexandre Hackbardt Bolsoni` *(confirmar grafia exata antes de gravar)*.

---

## 3. Biblioteca de Ícones Vetoriais Coesa & Substituição Total dos 143 Emojis

A varredura automática identificou **143 ocorrências de emojis** distribuídas em **24 arquivos** (`map_tab.gd`, `main.gd`, `diplomacy_system.gd`, `ending_system.gd`, `weekly_clock_system.gd`, `candidacy_screen.gd`, `country_tab.gd`, `random_event_system.gd`, `settings_modal.gd`, `top_hud.gd`, etc.).

### Escolha da Biblioteca de Ícones
- **Recomendação: Phosphor Icons (Licença MIT · 100% Offline em SVG embutido)** — traço geométrico limpo em grade `24×24`, excelente legibilidade em telas mobile escuras e pesos nativos (*Regular / Bold / Duotone*) que combinam perfeitamente com o estilo Liquid Glass tático-geopolítico, complementada por 4 silhuetas militares vetoriais no mesmo peso de traço (`tank`, `aircraft`, `ship`, `infantry`).
- *(Alternativas igualmente MIT/ISC caso prefira: **Tabler Icons** ou **Lucide**).*

### Arquitetura da Migração Zero-Emoji
- Criar [icon_registry.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/theme/icon_registry.gd) centralizando ~55 ícones SVG monocromáticos brancos (`#FFFFFF`) em `assets/icons/` tingidos dinamicamente pela cor da Era ou semântica (`ok`, `warn`, `danger`, `accent`, `intel`):
  - **Recursos & Economia:** `treasury`, `ore`, `oil`, `food`, `science`, `refinery`, `market`, `chart_up`, `wallet`.
  - **Militar & Guerra:** `tank`, `aircraft`, `ship`, `infantry`, `crossed_swords`, `offensive`, `shield`, `radar`, `cyber`, `rocket`, `archive`, `sell_export`, `retire_scrap`, `auto_cycle`.
  - **Diplomacia & Estado:** `diplomacy_plane`, `handshake`, `secret_pact`, `spy`, `globe`, `flag_bloc`, `crown`, `gavel`, `scroll`, `alert_triangle`, `check_circle`, `close_x`, `megaphone`.
  - **Controles & UI:** `play`, `pause`, `fast_forward`, `settings`, `sound_on`, `sound_off`, `help`, `chevron_left`, `chevron_right`, `arrow_back`, `trophy`, `dove`, `satellite`, `star`.
- Criar helpers reutilizáveis (`IconRegistry.make_icon_row(icon_id, text, color, size)` e `IconRegistry.apply_button_icon(btn, icon_id, color, size)`) para que **nenhum botão, card, alerta, glossário, evento, diploma ou final exiba emoji Unicode** — inclusive com teste automatizado na Suíte 12 validando **0 emojis** em toda a camada `scenes/` e `core/`!

---

## 4. Realinhamento Cirúrgico do Cabeçalho (`TopHud`)

Com base na foto enviada (`TENSÃO`, `CAIXA`, `APROV.`, `ESTADO`), o problema ocorre em `_make_hud_segment()` de [top_hud.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/ui/top_hud.gd): o ícone ficava sozinho à esquerda com altura centrada no `HBox`, enquanto número e legenda ficavam empilhados à direita com alturas diferentes — gerando o desalinhamento visual entre ícone, número e texto.

### Novo Layout Alinhado dos 4 Segmentos
Cada segmento passa a ser um `VBoxContainer` (`SIZE_EXPAND_FILL`, `alignment = CENTER`, `separation = 2`):
- **Linha superior (Valor):** `Label` centralizado (`28 px` mono negrito) → `42`, `$ 120M`, `64%`, `OK`.
- **Linha inferior (Ícone + Rótulo na mesma linha central):** `HBoxContainer` centralizado (`alignment = CENTER`, `separation = 5`) contendo `[TextureRect 18×18 · SIZE_SHRINK_CENTER]` + `[Label 20–21 px · vertical_alignment = CENTER]` (`TENSÃO`, `CAIXA`, `APROV.`, `ESTADO`).
- **Resultado:** os 4 blocos ficam matematicamente alinhados tanto no eixo vertical (valor exatamente acima do par ícone+legenda) quanto no eixo horizontal (todos os ícones e legendas correndo na mesma linha de base exata), mantendo respiro visual limpo antes dos botões `[ ▶ ] [ 1x ]`.

---

## 5. Unificação de Cores das Alianças & Listagem de Países Membros

### Causas Encontradas na Auditoria
1. `map_cartographic.gdshader` misturava `accent_color` (amarelo/dourado) no **preenchimento** do país do jogador e do país selecionado, deixando o Brasil (neutro oliva) com aparência amarelada.
2. `BLOC_AXIS` (`#B54B3D`) e `BLOC_COMINTERN` (`#A33648`) eram quase o mesmo tom de vermelho, gerando confusão visual entre blocos distintos (e eventos/diplomacia não exibiam a composição real de cada lado).
3. Na seção "Diplomacia de Bloco" do `MapTab`, os botões mostravam apenas `"APOIAR ALIADOS"` sem listar quais países integravam aquele bloco.

### Correções Planejadas
- **Paleta inequívoca e unificada por bloco:**
  - **Aliados / Polo Alfa:** Azul Cobalto (`#3B82C4`)
  - **Eixo:** Terracota / Vermelho-Ferro (`#C84B31`)
  - **Bloco Oriental (Comintern) / Polo Beta:** Roxo-Carmesim (`#8E3B8E`) *(inconfundível com o Eixo!)*
  - **Liga Soberana do Sul:** Esmeralda (`#2BAE84`)
  - **Império do Pacífico:** Âmbar-Laranja (`#D9822B`)
  - **Não-Alinhados:** Ardósia-Oliva Neutra (`#5E736A`)
- **Shader fiel à cor do bloco:** em [map_cartographic.gdshader](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/map/map_cartographic.gdshader), **remover 100% do tint amarelo no interior do território** do jogador/selecionado — o interior SEMPRE exibe a cor pura do bloco (`country_colors[cid]`), reservando o destaque dourado exclusivamente para a **borda interna fina** (`is_inner_edge`) e para o ícone de insígnia do rótulo.
- **Coerência total de aliança (Jogador & IA):** criar `BlocAI.get_bloc_members(state, catalog, bloc_id)` como fonte única da verdade usada pelo mapa, diplomacia e UI; sempre que um país entra em uma aliança formal (inclusive em cenários divergentes ou transição de Era), todos os países daquele lado herdam exatamente o mesmo `bloc` e a mesma cor no mapa.
- **Lista de membros ao apoiar/escolher lado:** cada cartão de bloco em [map_tab.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/ui/map_tab.gd) exibirá a **faixa/ponto de cor do bloco + mini-bandeiras SVG + nomes de todos os países membros** (ex.: `ALIADOS · EUA, Reino Unido`), além de uma legenda rápida de blocos no mapa.

---

## 6. Formação Estratégica do Gabinete Pós-Eleição & Análise Geopolítica Contextual

### Novo Fluxo Pós-Eleição
`Prólogo Eleitoral (5 Debates)` → `Modal de Posse` → **Nova Tela: Formação do Gabinete de Estado (`scenes/ui/cabinet_formation_screen.gd`)** → `Mapa de Comando`

- Ao assumir o governo, **as 4 pastas (Defesa, Economia, Saúde e Ciência) começam abertas para escolha ativa do jogador** (1ª nomeação gratuita, sem custo de `$ 15M` nem penalidade de aprovação), com opção rápida de avançar pasta por pasta até confirmar o Gabinete completo.

### Dossiê Rico de Candidatos (`data/ministers.json` + `core/cabinet_system.gd`)
Cada pasta oferecerá **4 candidatos distintos** (com evolução geracional para Era I, II e III), enriquecidos com:
- **Formação acadêmica & trajetória (`education`):** ex.: *Escola Superior de Guerra · Engenharia Mecânica*, *Doutorado em Macroeconomia & Comércio Exterior*, *Medicina Tropical & Saneamento Urbano*, *Física Aplicada & Engenharia Aeronáutica*.
- **Atributos numéricos:** Competência, Lealdade, Engajamento Popular e Salário/turno.
- **Pontos Positivos (`pros`) e Pontos Negativos (`cons`):** benefícios objetivos e riscos/contrapartidas claros.
- **Motor de Análise do Âmbito Geral (`CabinetSystem.analyze_candidate_for_context(state, catalog, minister)`):**
  - Lê o cenário geopolítico vivo: **Tensão Global**, **pressão política / número de países hostis ou em guerra**, **equilíbrio do caixa**, **saúde/saneamento** e **nível científico da Era**.
  - Gera um veredito dinâmico com selo vetorial:
    - **RECOMENDADO AGORA** (encaixe ≥ 75%)
    - **EQUILIBRADO** (50–74%)
    - **ARRISCADO NESTE CENÁRIO** (< 50%)
  - Exibe uma **nota estratégica comparativa** explicando:
    1. *Por que este candidato ajuda (ou prejudica) no cenário político atual dos outros países*, e
    2. *Quando vale trocá-lo na aba Gabinete caso a conjuntura vire* (ex.: de paz industrial para guerra aberta, crise fiscal ou corrida tecnológica da Era II/III).
- A mesma análise contextual ficará permanentemente disponível na aba **Gabinete** ([cabinet_tab.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/ui/cabinet_tab.gd)) durante toda a campanha!

---

## 7. Oficina Expandida por Era, Paginação (4 em 4) & Aviso do Conselheiro

### Expansão Real de Peças por Era
Hoje o catálogo tem apenas 4 opções por slot no jogo inteiro. Vamos expandir os JSONs (`tank_parts.json`, `advanced_tank_parts.json`, `aircraft_parts.json`, `ship_parts.json`) mantendo 100% de compatibilidade com os IDs atuais e adicionando novas linhas progressivas:

| Veículo | Era I (1938 · Base) | Era II (1950 · Guerra Fria) | Era III (2025 · Guerra Tech) | Total por Slot |
|---|---|---|---|---|
| **Tanques** (Chassi, Motor, Blindagem, Armamento) | 4 peças/slot | +4 peças/slot (MBT, turbina, composta, canhão 105–120 mm) | +4 peças/slot (autônomo/furtivo, híbrido, reativa ativa, railgun/ATGM) | **12 opções/slot** (48 peças) |
| **Aviões** (Fuselagem, Propulsão, Aviônica, Armamento) | 4 peças/slot | +4 peças/slot (asa enflechada/delta, turbojato pós-combustão, radar Doppler, mísseis BVR) | +4 peças/slot (stealth 6ª gen/UCAV, vetorado, AESA+IA, hipersônico) | **12 opções/slot** (48 peças) |
| **Navios** (Casco, Propulsão, Blindagem, Bateria) | 4 peças/slot | +4 peças/slot (fragata/porta-aviões, reator nuclear, casco duplo, VLS/mísseis) | +4 peças/slot (stealth trimarã/sub-drone, eletromagnética, CIWS laser, enxame orbital) | **12 opções/slot** (48 peças) |
| **Total no Catálogo** | **48** | **+48 (96)** | **+48 (144)** | **144 componentes** |

- **Paginação limpa de 4 em 4 cards por slot:** em [workshop_tab.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/ui/workshop_tab.gd), cada slot exibe **exatamente 4 opções por página** com barra de paginação (`[ ◀ ] Pág. 1/3 [ ▶ ]`), filtro visual de Era (`ERA I`, `ERA II`, `ERA III`) e selo `"NOVO"` nas peças recém-liberadas na mudança de era.
- **Aviso do Conselheiro na Transição de Era:** ao avançar para a Era II ou Era III, o Conselheiro ([advisor_overlay.gd](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/scenes/ui/advisor_overlay.gd) + [advisor_lines.json](file:///c:/Users/Usuario/Documents/GitHub/projeto%20holloway/projeto-holloway/data/advisor_lines.json)) apresenta um comunicado dedicado anunciando as novas tecnologias liberadas para veículos terrestres, aéreos e navais, com botão rápido **"ABRIR OFICINA"**.

---

## 8. Nomes Culturais Automáticos, Ciclo de Vida de Frotas & Controle Total de Produção

1. **Gerador Automático de Nomes Culturais por Nação + Configuração (`core/vehicle_namer.gd`):**
   - Nomes militares autênticos específicos de **cada um dos 9 países** e **cada categoria + peso/perfil** (ex.: Brasil — Tanques: *Cascavel*, *Osório*, *Tamoyo*, *Urutu*, *Guarani*, *Sucuri*, *Jararaca*; Aviões: *Tucano*, *Bandeirante*, *Xavante*, *Falcão*, *Gavião*, *Tupã*; Navios: *Tamandaré*, *Riachuelo*, *Barroso*, *Niterói*, *Humaitá*, *Atlântico*; além de nomenclaturas próprias para Alemanha, EUA, URSS, Reino Unido, Japão, Suíça, Bolívia e Irã).
   - Sugestão automática instantânea ao trocar peças + botão de ícone **"Gerar outro nome"** + campo de edição livre caso o jogador queira batizar manualmente.
2. **Aposentar ou Exportar/Vender Veículos Defasados (`core/weapon_designer.gd`):**
   - Projetos em serviço de eras anteriores (eficiência `78%` na Era II ou `55%` na Era III) exibem badge `DEFASADO` e duas ações diretas:
     - **Aposentar / Desmanchar:** retira unidades antigas de serviço, reduz gasto contínuo de manutenção/petróleo e recupera ~45% do Minério.
     - **Vender para Nações Menores:** exporta o lote defasado para mercados emergentes/neutros, rendendo caixa imediato (`$ M` proporcional ao custo e era) + bônus leve de relação comercial.
3. **Arquivar Protótipos Antigos:**
   - Flag `archived: bool` no blueprint (`GameState`): permite arquivar projetos ultrapassados para tirá-los da lista principal da Oficina (com gaveta recolhível `"Protótipos Arquivados"` para consulta ou reativação).
4. **Estilização Nova da Fila de Produção + Pausar / Retomar / Cancelar:**
   - Cards redesenhados (Liquid Glass sem bordas rígidas, ícone vetorial da classe, barra gradiente, quantidade em linha e tempo restante).
   - Botões diretos em cada ordem ativa: **[ Pausar / Retomar ]** (congela consumo sem perder progresso) e **[ Cancelar ]** (encerra a ordem e estorna 60% do caixa/minério ainda não consumido caso o orçamento aperte).
5. **Custos Explícitos nos Botões:**
   - Botão de registro: `REGISTRAR PROTÓTIPO · Custo Projeto: $ XXM · YY MIN`
   - Botão de produção unitária: `PRODUZIR (+1) · $ XXM · YY MIN · Z Turnos`

---

## 9. Painel Global de Produção + Automação de Produção & Recrutamento

1. **Painel Consolidado de Produção Global (`core/production_planner.gd` + UI):**
   - Card de resumo no topo da área de produção (e acessível pela barra lateral do Mapa) mostrando:
     - **Fila consolidada:** ex.: `4 Tanques · 6 Aviões · 3 Navios em produção`,
     - **Custo total acumulado e impacto por período (`$ M` e `MIN`)** comparado ao **saldo atual do Tesouro e Estoque**,
     - **Estoque atual em serviço** lado a lado por categoria, permitindo pausar uma linha (ex.: aviões) e acelerar outra (ex.: tanques) em 1 toque.
2. **Automação de Produção (Até 4 Projetos Principais):**
   - Em `GameState.auto_production_rules` (persistido e sanitizado no save): o jogador pode marcar até **4 projetos favoritos/principais** e configurar a meta automática de cada um:
     - Frequência: `Por Semana` (`1` ou `2/sem`) ou `Por Trimestre/Temporada` (`1` a `4/trim`),
     - Trava financeira configurável (pausa automaticamente a rodada se o caixa projetado ficar abaixo da reserva de segurança ou sem Minério, emitindo aviso claro sem quebrar o país).
3. **Recrutamento Automático de Divisões (`GameState.auto_recruit_config`):**
   - No `MapTab` (e na gaveta de Tropas da barra lateral), toggle **Recrutamento Automático** + meta de divisões:
     - Antes de recrutar cada divisão (`$ 20M`, `8 MIN`, `8 ALI`), consulta `EconomySystem.preview_turn()` para checar o **balanço líquido de caixa**; só recruta automaticamente se o caixa atual e o balanço previsto permanecerem positivos!

---

## 10. Barra Lateral Rápida de Arsenal & Tropas no Mapa

- **Posição:** ancorada na borda lateral direita do Mapa (`_game_shell`, visível apenas na aba `"map"`), centralizada verticalmente entre o `TopHud` e o `BottomNav` (sem interferir no arraste do mapa nem no `MapTab`).
- **4 Botões Compactos em Liquid Glass (ícone vetorial + badge numérico):**
  1. **Tanques** (total em serviço + indicador de produção ativa)
  2. **Aviões** (total em serviço + indicador de produção ativa)
  3. **Navios** (total em serviço — exibido como "Sem Mar" desabilitado para países sem litoral)
  4. **Tropas / Divisões** (divisões totais e livres na reserva)
- **Ação ao tocar:** abre uma **Folha Tática Rápida (`scenes/ui/force_inspector_drawer.gd`)** exibindo todos os dados completos daquela força:
  - Modelos em serviço, poder de combate, eficiência da Era (`100% / 78% / 55%`), consumo de petróleo,
  - Ordens em produção com custo total e controles rápidos **[ Pausar / Retomar / Cancelar ]**,
  - Status da Automação (produção automática ou auto-recrutamento),
  - Ações rápidas de **Aposentar / Vender defasados** ou **Recrutar +1 Divisão** direto sem precisar navegar por várias telas.

---

## 11. Sequência de Execução, Persistência e Validação

### Ordem das Fases de Implementação
1. **Fase 1 — Performance Extrema & Eliminação da Travada Pós-Eleição:** `PerformanceManager` (RAM+GPU+5 perfis incluindo `ultra_light`), `liquid_glass_lite.gdshader` zero-copy, renderização sob demanda dos `SubViewport`, `world_hitgrid.bin` pré-assado, redução de VRAM de `world_id_map.png`/mapas, conversão `.wav → .ogg`, shader warm-up e `enter_campaign` em micro-estágios.
2. **Fase 2 — Biblioteca de Ícones (Phosphor MIT), Zero Emojis, Alinhamento do `TopHud` e Menu Inicial:** `assets/icons/` (~55 SVGs), `IconRegistry`, eliminação dos 143 emojis em 24 arquivos, novo layout alinhado de `top_hud.gd` e limpeza + créditos/versão em `title_screen.gd`.
3. **Fase 3 — Unificação de Cores de Alianças + Formação de Gabinete Pós-Eleição:** paleta distinta de blocos, remoção do tint amarelo no shader, lista de membros nos botões de bloco, expansão de `ministers.json` (formação/prós/contras/contextos), `CabinetSystem.analyze_candidate_for_context()` e nova tela `CabinetFormationScreen`.
4. **Fase 4 — Oficina 144 Peças (Paginação 4 em 4), Nomes Culturais, Aposentar/Vender, Pausar/Cancelar & Automação:** expansão dos JSONs de peças por Era, `vehicle_namer.gd`, `production_planner.gd`, aviso do Conselheiro na mudança de Era, arquivamento, custos nos botões, painel global de produção e auto-recrutamento com balanço de caixa.
5. **Fase 5 — Barra Lateral Rápida de Arsenal/Tropas no Mapa + Schema v3 & Testes:** `force_inspector_drawer.gd`, persistência retrocompatível (`schema_version` com migração automática de saves antigos), nova **Suíte 13** de testes automatizados (verificando 0 emojis, detecção de RAM 2 GB/4 GB, alinhamento HUD, cores de aliança, formação de gabinete, paginação 4 em 4, nomes culturais, aposentadoria/venda, pausa/cancelamento, automação e barra lateral) + **exportação do APK v0.7.0**.

### Garantias de Qualidade (`AGENTS.md`)
- Toda regra nova (análise contextual de ministros, gerador de nomes, aposentadoria/venda, planejamento global, automação de produção e recrutamento, detecção de RAM) viverá em módulos puros em `core/`, 100% desacoplados da UI e cobertos por testes CLI.
- Zero dependências online (`permissions/internet=false`) e 100% de retrocompatibilidade com saves existentes.
