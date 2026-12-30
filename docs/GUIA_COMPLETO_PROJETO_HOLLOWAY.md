# PROJETO HOLLOWAY — Guia Completo do Jogo

**Versão de referência:** `v1.1.1`  
**Desenvolvedor:** Alexandre Hackbardt Bolsoni  
**Gênero:** Estratégia Geopolítica, Gestão Econômica, Diplomacia e P&D Militar Modular em 3D  
**Plataforma:** Mobile (Android / iOS), orientação estritamente **vertical (`9:16`–`20:9`)** para uso confortável com uma mão  
**Operação:** **100% Offline**, sem login, sem anúncios, sem microtransações e sem coleta de dados (`permissions/internet = false`)

---

## 1. O Que é o PROJETO HOLLOWAY?

**PROJETO HOLLOWAY** é um jogo de grande estratégia desenvolvido para celular em que você não controla um único líder passageiro — você conduz o **destino de uma nação inteira ao longo das décadas**.

Seu papel como Chefe de Estado e Alto Comando envolve equilibrar quatro pilares interdependentes a cada trimestre:

1. **Economia e Recursos Nacionais:** controlar o orçamento público (100%), arrecadação, manutenção, estoques estratégicos (`MIN`, `PET`, `ALI`), refinarias de petróleo e comércio global.
2. **Política Interna e Gabinete:** vencer eleições, cumprir ou administrar promessas de campanha, gerir quatro ministros com competência e lealdade próprias e responder a crises com antecedência.
3. **Diplomacia e Geopolítica:** construir alianças, tratados comerciais, pactos de não-agressão, acordos secretos, espionagem e intrigas de bastidores enquanto monitora a **Tensão Global (0–100)**.
4. **Engenharia Militar e Guerra:** projetar seus próprios **Tanques, Aviões e Navios em 3D** na Oficina Modular, fabricar frotas e comandar frentes de combate ativas em um mapa-múndi vivo.

O jogo foi desenhado para ser **difícil, profundo, justo e legível**: toda crise severa (epidemia, greve, queda de lealdade, falta de combustível ou sobrecarga imperial) emite **alerta prévio com 2 turnos de antecedência**, permitindo reação estratégica antes de qualquer punição.

---

## 2. Identidade Visual, Crystal Glass & As 3 Eras Dinâmicas

Uma das marcas do **PROJETO HOLLOWAY** é que a atmosfera visual — cores, refração de vidro (*Liquid / Crystal Glass*), tipografia, música e ícones — evolui dinamicamente conforme a época histórica ou o modo de jogo:

| Era / Modo | Período | Paleta Principal | Identidade Visual e Atmosfera |
| :--- | :---: | :--- | :--- |
| **◆ Era I · Aço & Pólvora** | `1938–1949` | **Ouro / Latão** (`#C9A24D`) + **Petróleo** (`#5B9EA6`) | Sala de guerra clássica em ardósia escura, títulos em *Barlow Condensed* e clima pré-guerra/Segunda Guerra. |
| **▪ Era II · Cortina & Átomo** | `1950–1989` | **Âmbar Atômico** (`#E08238`) + **Radar Frio** (`#4AA8AD`) | Guerra Fria, corrida armamentista e espacial, espionagem, radares e painéis táticos âmbar. |
| **┼ Era III · Malha & Órbita** | `1990–2040+` | **Ciano Orbital** (`#3CCEE8`) + **Violeta Ciber** (`#7B89F4`) | Guerra tecnológica contemporânea/futura, defesa cibernética, títulos em *Rajdhani* e alto contraste luminoso. |
| **🌐 Modo Livre (Sandbox)** | `2026+` | **Ciano Orbital** (`#3CCEE8`) | Geopolítica contemporânea aberta com 40 nações, rotas 3D em tempo real e fronteiras dinâmicas. |

### Menu Inicial Crystal Glass & Teatro de Guerra Continental
A tela inicial combina uma **coluna estritamente vertical em acabamento Crystal Glass** (shader de vidro fosco com desfoque óptico, refração e bordas especulares) flutuando sobre o mapa-múndi animado. Ao fundo, um **Teatro de Guerra Continental em tempo real** dispara arcos balísticos, retículas de alvo, impactos e ondas de choque **100% restritos à massa terrestre continental** (validados via malha oceânica binária).

Os modos são organizados em blocos separados e empilhados:
- **MODO LIVRE:** dossiê do país/data salvos + `NOVO MODO LIVRE` + `CONTINUAR MODO LIVRE`.
- **MODO CARREIRA:** dossiê da bandeira/país/era/data salvos + `NOVA CARREIRA` + `CONTINUAR MODO CARREIRA`.
- **Dock Inferior:** `DESAFIO SEMANAL` | `SALA DE LEGADO` + `CONFIGURAÇÕES`.

---

## 3. Modos de Jogo Completos

### 3.1. Modo História (Carreira · `1938–2040+`)
Uma campanha contínua que conecta **3 Eras no mesmo save** (divididas em **6 fases históricas**, com **Modo Infinito** opcional após `2035`).

- **9 Potências Assimétricas Jogáveis:**
  - **Alinhadas / Eixo / Blocos:** **Estados Unidos** (Aliados, costeiro), **Reino Unido** (Aliados, costeiro), **Alemanha** (Eixo, costeiro), **Japão** (Eixo, costeiro), **União Soviética** (Bloco Oriental, costeiro).
  - **Não-Alinhadas / Autônomas:** **Brasil** (costeiro), **Irã** (costeiro), **Suíça** (sem litoral — foco em indústria, aviação e acordos secretos) e **Bolívia** (sem litoral — foco continental e diplomático).
- **Prólogo Eleitoral (1938):** 5 debates dinâmicos com impacto imediato nas urnas (`1.5×`). Promessas rendem mais votos, mas exigem metas até o Turno 4 (`+8%` Aprovação e `+$ 20M` se cumpridas; `−10%` se quebradas); respostas técnicas fortalecem Caixa e Pesquisa (`P&D`) na posse.
- **Formação de Gabinete & Renovação Geracional:** você escolhe seus 4 Ministros no início do mandato e os acompanha atravessando gerações (16 perfis × 3 gerações históricas).
- **História Alternativa & Narrativa Viva:**
  - **6 Cenários de História Alternativa** (*Divergência*).
  - **52 Storylets** com **Memória Histórica** e **12 Cicatrizes Intergeracionais** que repercutem décadas depois.
  - **42 Eventos Aleatórios**, **18 Crises**, **6 Flashpoints 3D animados** e eleições periódicas.
  - **12 Megaprojetos Nacionais** de médio prazo (8–14 turnos): *Plano Nacional de Reconstrução & Siderurgia*, *Rede Integrada de Saneamento & Hospitais*, *Corredor Continental de Portos & Ferrovias*, *Matriz Hidrelétrica Nacional*, *Programa Nuclear Civil & Isótopos*, *Programa Espacial & Rede de Satélites*, *Sistema Logístico Estratégico Integrado*, *Complexo Nacional de Semicondutores*, *Centro Soberano de Supercomputação & IA*, *Matriz de Usinas Limpas & Hidrogênio*, *Escudo Antimísseis & Domo Cibernético* e *Plataforma Orbital da Nova Ordem*.
- **9 Finais Históricos:** 6 vitórias distintas + 3 quedas produtivas acompanhadas de *Dossiês Desclassificados* para aprendizado.

---

### 3.2. Modo Livre (Sandbox Contemporâneo · `2026+`)
Um mundo geopolítico aberto, contínuo e imprevisível no século XXI, com **posse dinâmica de territórios**, fronteiras pintadas ao vivo em shader e uma **IA de Utilidade** autônoma que negocia, forma coalizões e declara guerras por conta própria.

- **40 Nações Jogáveis por Região:**
  - **Américas (8):** Brasil, Estados Unidos, Canadá, México, Argentina, Colômbia, Bolívia, Venezuela.
  - **Europa (8):** Espanha, França, Alemanha, Reino Unido, Itália, Polônia, Suíça, Ucrânia.
  - **África (7):** Senegal, Marrocos, Egito, Nigéria, África do Sul, Etiópia, Angola.
  - **Eurásia & Oriente Médio (8):** Rússia, Turquia, Irã, Arábia Saudita, Israel, Cazaquistão, Iraque, Palestina.
  - **Ásia & Oceania (9):** China, Índia, Japão, Coreia do Sul, Indonésia, Vietnã, Paquistão, Austrália, Coreia do Norte.
- **Duas Formas de Começar:**
  - **Eleição + Gabinete (2026):** 5 debates contemporâneos + escolha manual dos 4 Ministros.
  - **Ir Direto ao Mapa:** entra imediatamente na partida com **4 ministros válidos sorteados automaticamente** para Defesa, Economia, Saúde e Ciência.
- **Mapa Vivo 3D com Navegação Oceânica Real (A\*):**
  - **Rotas Verdes / Âmbar:** navios mercantes (desviando dos continentes via malha oceânica) e voos comerciais priorizando países com tratados ativos.
  - **Rotas Ciano:** missões diplomáticas e negociações de paz.
  - **Rotas Vermelhas:** frentes de guerra com linha de contato pulsante e deslocamento direcional mostrando avanço ou recuo.
- **Diplomacia Profunda & Bastidores:**
  - **Tratados Vinculantes:** Comércio, Pacto de Não-Agressão e Aliança (romper um tratado gera penalidade severa de traição e queda de legitimidade).
  - **Propostas da IA (`PROPOSTAS`):** aceite ou recuse ofertas enviadas ativamente por outros governos.
  - **Bastidores (`BASTIDORES` · `A ↔ B`):** influencie a relação entre *dois outros países* — aproximando-os diplomaticamente ou instigando atrito nos bastidores.
  - **Medidores de Tensão e Favorabilidade (`0–100%`):** leitura clara tanto da **Tensão Global** no topo quanto da relação bilateral com qualquer país.
- **Pressão Estratégica & 10 Grandes Reviravoltas:**
  - **Sobrecarga Imperial** (custo crescente ao anexar muitos territórios) e **Coalizão Global de Contenção** contra impérios excessivamente agressivos.
  - **10 Reviravoltas Exclusivas:** *Dossiê Vazado na Imprensa Mundial*, *Os Rivais Fazem as Pazes Contra Você*, *A Primavera das Províncias*, *Cúpula da Paz em Genebra*, *Guerra Comercial do Petróleo e Lítio*, *Traição do Aliado Mais Próximo*, *Crise Eleitoral no Apogeu do Império*, *Chantagem do Mercador de Armas*, *Rebelião de um Governador de Ocupação* e *O Último Bastião*.
- **UX Especial do Modo Livre:**
  - **Banner Tático de Invasão no Topo do Mapa:** destaca imediatamente em vermelho quando **você está sendo invadido** ou em âmbar-carmesim quando **você está invadindo**, com botão direto para comandar a defesa/ofensiva.
  - **Painel Inferior Expansível ao Rolar:** sem botão fixo de expandir — basta deslizar o conteúdo da gaveta para ler mais dados (ou arrastar a alça superior) que o painel cresce progressivamente e recolhe ao arrastar o mapa.
  - **Menu Interno de Pausa (`MENU`):** pausa o relógio e oferece *Continuar Partida*, *Conselheiro de Estado-Maior*, *Configurações do Sistema* e *Salvar e Sair para o Menu Inicial*, somado a **autosaves automáticos** em toda decisão-chave.
- **8 Finais Exclusivos:** 4 vitórias (como *Federação Global Pacífica* e *Mestre das Sombras*) e 4 quedas (como *O Império que Caiu*).

---

### 3.3. Desafio Semanal & Sala de Legado
- **Desafio Semanal:** cenário estratégico determinístico gerado offline com condições especiais e pontuação registrada localmente.
- **Sala de Legado:** registro permanente no aparelho reunindo os **9 Finais da História**, os **8 Finais do Modo Livre**, o **Museu de Engenharia** (seus melhores protótipos), **Maestria (Níveis 1 a 10)** e a árvore contrafactual **"E se?"** com dicas de caminhos alternativos.

---

## 4. Como Funciona Cada Turno (Ritmo e Controle)

Cada turno equivale a **1 Trimestre (12 semanas)**. Você controla o ritmo livremente: pode manter o relógio em **`PAUSADO`**, deixá-lo rodar em **`EM CURSO` (`1x`, `5x`, `10x`)** observando rotas e frentes avançarem semana a semana, ou tocar em **`AVANÇAR TURNO`** assim que finalizar suas ordens.

Toda virada de trimestre executa a mesma ordem fixa e determinística:

```mermaid
flowchart LR
    A["1. Coleta e Manutenção<br/>Caixa, MIN, PET, ALI e P&D"] --> B["2. Multiplicadores do Gabinete<br/>Defesa, Economia, Saúde e Ciência"]
    B --> C["3. Ações do Jogador<br/>Orçamento, Oficina 3D,<br/>Diplomacia e Crises"]
    C --> D["4. Reação Global da IA<br/>Blocos, Tratados, Rotas<br/>e Tensão Global (0–100)"]
    D --> E["5. Resolução e Autosave<br/>Frentes, Transição de Era,<br/>Finais e Save Local"]
```

### As 4 Abas na Barra Inferior (Ergonomia para Uma Mão)

1. **MAPA:** explore o globo em 2.5D/3D, toque em qualquer nação para negociar ou invadir, acompanhe a barra de recursos no topo, abra a barra rápida de Forças à direita (*Tanques, Aviões, Navios e Tropas*) e comande frentes ativas.
2. **GABINETE:** administre seus **4 Ministros** (*Defesa*, *Economia*, *Saúde* e *Ciência*). Alta **Competência** amplia o desempenho da pasta; **Engajamento** sustenta a Aprovação; cortar o orçamento de uma pasta abaixo de `15%` reduz a **Lealdade** do ministro todo turno. É possível trocar titulares por `$ 15M`.
3. **PAÍS:** disponível no mesmo padrão completo tanto no Modo História quanto no Modo Livre:
   - **Balanço Fiscal Previsto:** mostra em tempo real `Receita − Manutenção = Saldo` e ganho de `P&D` antes de virar o turno.
   - **Pilares & Estoques:** barras de Saúde, Indústria, Pesquisa, Aprovação (e Saneamento no Modo História) + estoques de `MIN`, `PET`, `ALI` e `P&D`.
   - **Controle Orçamentário (`100%`):** ajuste fino de `−5% / +5%` por setor, presets rápidos (*Equilibrado, Guerra, Indústria, Ciência*) e **Postura Fiscal** (*Austeridade `0.85×`*, *Padrão `1.00×`*, *Emergência `1.20×`*).
   - **Indústria Petrolífera Nacional (Níveis 0 a 3):** construa refinarias para gerar até `+10 PET` permanentes por turno e conquistar autossuficiência de combustível.
   - **Mercado Global:** compra emergencial de lotes de Minério (`MIN`), Petróleo (`PET`) e Alimentos (`ALI`).
   - **Automação Militar (Modo Livre) & Tratados Ativos:** Auto-Recrutamento com reserva fiscal segura (só recruta acima de `$ 40M` e com saldo positivo) e painel de tratados vigentes.
4. **OFICINA:** crie, valide, pesquise e fabrique seus próprios veículos militares em 3D.

---

## 5. Oficina Modular de Armamentos 3D (144 Peças)

Na Oficina, você projeta **Tanques**, **Aviões** e **Navios** combinando **4 módulos** (*Chassi/Fuselagem/Casco*, *Motor*, *Blindagem/Sistemas* e *Armamento*) dentre **144 peças distribuídas pelas 3 Eras**, inspecionando o protótipo em **360° no Hangar 3D**.

Em vez de simulação física pesada (que aqueceria o celular), a validação é **100% matemática e transparente**. O parecer dos engenheiros sempre aponta o gargalo exato e sugere uma solução concreta:

| Regra de Engenharia | O Que Avalia | Consequência / Sugestão dos Engenheiros |
| :--- | :--- | :--- |
| **Peso × Motor** | Se o motor suporta o peso somado da estrutura, blindagem e arma. | Mobilidade cai ou projeto bloqueia → sugere motor mais potente ou blindagem mais leve. |
| **Recuo × Chassi** | Se a estrutura absorve o recuo do armamento montado. | Chassi frágil com canhão/míssil pesado perde estabilidade → sugere chassi reforçado. |
| **Custo × Indústria** | Se seu parque industrial sustenta a fabricação em escala. | Projetos caros demais demoram mais turnos por lote quando a Indústria é baixa. |
| **Complexidade × Pesquisa** | Se seu nível científico domina a tecnologia embarcada. | Complexidade acima da Pesquisa gera risco real de pane mecânica em combate. |

- **Obsolescência no Modo História:** veículos de Eras passadas perdem eficiência nas décadas seguintes (`78%` / `55%`), incentivando pesquisa contínua, modernização, aposentadoria ou exportação de modelos antigos.
- **Auto-Produção Segura:** enfileira novos lotes automaticamente somente quando Caixa e estoques estão saudáveis, nunca levando o país à falência.

---

## 6. Guerra, Frentes Ativas & Diplomacia de Paz

Quando uma guerra começa — seja porque **você invadiu** ou porque **foi atacado** — o conflito abre uma **Frente Ativa** visível no mapa e no painel tático:

- **Mobilização e Reforço:** recrute divisões na reserva e aloque tropas diretamente na linha de frente usando **`−1 DIV`**, **`+1 DIV`** ou **`MÁX`**.
- **Ofensiva Tática (`OFENSIVA`):** consome suprimentos/combustível para aplicar um impulso imediato de avanço na linha de frente.
- **Leitura de Tendência:** cada frente mostra o progresso (`-100%` a `+100%`) e o indicador explícito **`▲ AVANÇANDO`** vs. **`▼ RECUANDO`**.
- **Combustível é Vital:** se o estoque de **Petróleo (`PET`)** zerar, a eficiência militar despenca (`−35%`).
- **Encerramento Diplomático (Modo Livre):** negocie **`CESSAR-FOGO`** ou **`PAZ NEGOCIADA ($ 25M)`**, selando trégua vinculante de 6 turnos.
- **Pós-Conquista (Modo História):** ao vencer uma invasão, escolha entre **Ocupação Cooperativa** (menor extração, maior estabilidade) ou **Ocupação Extrativa** (maior receita, maior risco de revolta).

---

## 7. Conselheiro de Estado-Maior (`?`) & Acessibilidade

Em todas as telas do jogo (tanto no Modo História quanto na Eleição 2026+ e abas do Modo Livre), o **Chefe de Estado-Maior** oferece orientação em linguagem direta, sem jargões obscuros:

- **Abertura contextual:** explica o que fazer na tela atual usando os nomes exatos dos botões visíveis.
- **`MAIS DETALHES`:** aprofunda dicas estratégicas daquela tela.
- **`GUIA & SIGLAS`:** abre o glossário rápido de todos os indicadores.
- **`PULAR`:** permite dispensar avisos introdutórios e reabri-los quando quiser pelo botão **`?`** ou pelo menu de pausa.
- **Acessibilidade visual:** todas as fontes respeitam mínimo de `22 px`, ícones 100% vetoriais (Phosphor SVG) e navegação compatível com o botão **Voltar do Android** e áreas seguras (*notch / gesture bar*).

---

## 8. Arquitetura Técnica, Desempenho & Privacidade

Construído na **Godot Engine `4.7.2`** (`gl_compatibility` / GLES3) em GDScript estritamente tipado:

- **Separação Estrita `core/` vs. `scenes/`:** toda a simulação (economia, turnos, gabinete, crises, validador da oficina, IA de blocos, Modo Livre e persistência) vive em módulos puros em `core/`, completamente desacoplados da interface visual.
- **100% Offline e Privacidade Zero-Coleta:** catálogos embutidos em **20 arquivos JSON** locais + malhas cartográficas binárias (`.bin`); saves gravados apenas no dispositivo (`user://`) com escrita atômica (`.tmp` + `.bak`), integridade `SHA-256` e versionamento de schema (`schema_version`).
- **Otimização Mobile Real:**
  - **Liquid Glass Adaptativo:** blur Kawase em aparelhos potentes e modo **Zero-Copy** automático para celulares de `2–4 GB RAM`.
  - **Orçamento de VRAM:** máximo de **2 `SubViewport`s ativos simultaneamente**, hibernando viewports ocultos (`UPDATE_DISABLED`).
  - **Compatível com Android 15/16+ (`target_sdk = 36`):** bibliotecas nativas `arm64-v8a` alinhadas em **páginas de `16 KB` (`0x4000`)**.
  - **Auto-Pause em Background:** ao minimizar o aplicativo, o jogo pausa relógios, silencia áudio temporariamente e grava autosave automaticamente.
- **Qualidade Verificada por Testes Automatizados:** **22 suítes automatizadas** rodando em CLI headless com **2.406 asserções aprovadas e 0 falhas**, além de auditoria estática de scripts, conformidade de lojas e verificação binária do APK/AAB.

---

## 9. Glossário Rápido de Siglas

| Sigla / Termo | Significado no Jogo |
| :--- | :--- |
| **`$ mil` / `$ M` / `$ B`** | Escala monetária do Tesouro Nacional (milhares, milhões e bilhões). |
| **`MIN` (Minério)** | Matéria-prima usada por fábricas, recrutamento de divisões e produção de veículos. |
| **`PET` (Petróleo)** | Combustível para blindados, aviões, navios e ofensivas (zerar reduz força em `−35%`). |
| **`ALI` (Alimentos)** | Abastecimento da população e das tropas; falta prolongada derruba Saúde e Aprovação. |
| **`P&D` (Pesquisa)** | Pontos científicos gastos na Oficina para desbloquear peças e armas mais modernas. |
| **`DIV` (Divisões)** | Unidades terrestres disponíveis para defender fronteiras ou atacar em frentes ativas. |
| **Tensão Global (`0–100`)** | Termômetro geopolítico mundial que influencia crises, alianças e guerras. |
| **Favorabilidade (`0–100%`)** | Probabilidade e disposição diplomática de outro país aceitar acordos ou paz. |
| **Lealdade / Competência** | Atributos dos 4 Ministros do Gabinete (eficiência da pasta e estabilidade política). |
| **Sobrecarga Imperial** | Custo administrativo e fiscal crescente ao manter muitos territórios ocupados no Modo Livre. |
