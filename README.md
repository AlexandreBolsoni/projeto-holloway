<div align="center">

<img src="docs/readme/hero_banner.svg" alt="PROJETO HOLLOWAY — Alto Comando de Estado (1938–2040+)" width="100%" />

<br />

<p align="center">
  <a href="https://github.com/AlexandreBolsoni/projeto-holloway/releases/latest/download/ProjetoHolloway.apk">
    <img src="https://img.shields.io/badge/⬇_BAIXAR_APK_ANDROID-Última_Versão-C9A24D?style=for-the-badge&logo=android&logoColor=0D1014" alt="Baixar APK Android (Última Versão)" />
  </a>
  <a href="https://github.com/AlexandreBolsoni/projeto-holloway/releases/latest">
    <img src="https://img.shields.io/github/v/release/AlexandreBolsoni/projeto-holloway?style=for-the-badge&label=VERSÃO&color=3CCEE8" alt="Versão Atual" />
  </a>
  <a href="https://github.com/AlexandreBolsoni/projeto-holloway/releases">
    <img src="https://img.shields.io/github/downloads/AlexandreBolsoni/projeto-holloway/total?style=for-the-badge&label=DOWNLOADS&color=52AD8F" alt="Total de Downloads" />
  </a>
</p>

**[Baixar APK](#-download-direto-android-apk-auto-atualizável)** ·
**[Visão Geral](#-em-30-segundos-o-que-é-o-projeto-holloway)** ·
**[Telas do Jogo](#-galeria-real-do-jogo-retrato-916)** ·
**[Temas & Cores](#-identidade-visual--os-3-temas-dinâmicos)** ·
**[Modos de Jogo](#-dois-modos-completos-no-mesmo-aplicativo)** ·
**[Oficina 3D](#-oficina-modular-de-armamentos-em-3d-204-peças)** ·
**[Como Jogar](#-como-funciona-cada-turno-fácil-de-entender)** ·
**[Arquitetura](#-arquitetura-limpa--otimização-mobile)** ·
**[Como Rodar & Testar](#-como-executar-testar-e-exportar)**

</div>

---

## 📲 Download Direto Android (APK Auto-Atualizável)

- **Link permanente sempre na última versão:** [`ProjetoHolloway.apk`](https://github.com/AlexandreBolsoni/projeto-holloway/releases/latest/download/ProjetoHolloway.apk)
- **Todas as versões e notas de lançamento:** [GitHub Releases](https://github.com/AlexandreBolsoni/projeto-holloway/releases)
- **Requisitos:** Android 8.0+ (`arm64-v8a` / `16 KB page size`), 100% offline, sem anúncios e sem login.

---

## ✨ Novidades da v1.2.1

- **Ícone novo:** o selo do governo em desenho chapado, com o H formado por uma coluna e um míssil. Acompanha as cores do celular nos aparelhos com ícone temático.
- **Logo nova** na abertura, no menu, nos créditos e no carregamento, com uma versão para cada época e outra para o Modo Livre.
- **Selo do governo** na posse, no relatório do turno, nas decisões de crise e nos finais com vitória.

### Da v1.2.0

- **Visual novo em todas as telas:** menus, mapa, gabinete, país, oficina e configurações redesenhados, sempre no escuro, com uma cor para cada época.
- **Mapa novo:** de longe, só ícones; de perto, bases desenhadas vistas de cima, com hangares, pistas e portos, e zoom até três vezes mais próximo.
- **Guerra em tempo real:** a invasão avança no mapa enquanto o tempo corre (`1x`, `5x` ou `10x`).
- **Oficina com helicópteros:** 60 peças novas e modelos 3D refeitos para tanques, aviões, navios e helicópteros.
- **Som novo:** ambiente, música, veículos e toques próprios de cada época.
- **Abertura animada** e tela de carregamento, com o jogo sendo lido por trás.

---

## 🎯 Em 30 Segundos: O Que é o Projeto Holloway?

**PROJETO HOLLOWAY** é um jogo mobile de **estratégia geopolítica, gestão econômica, diplomacia e engenharia militar modular em 3D**, feito especialmente para ser jogado **na vertical (retrato `9:16`) com apenas uma mão** e **100% offline**.

Diferente de jogos em que você controla apenas um governante temporário, aqui **você conduz o destino de uma NAÇÃO inteira ao longo das décadas**:

- **Sem internet, sem login e sem anúncios:** abriu, jogou — em qualquer lugar.
- **Fácil de ler, profundo de dominar:** fontes amplas (`≥ 22 px`), ícones vetoriais limpos, zero poluição visual e um **Conselheiro de Estado (`?`)** disponível em todas as telas para explicar cada sigla ou mecânica na hora.
- **Dificuldade justa (zero punição surpresa):** toda crise grave (epidemia, greve, falta de combustível, sobrecarga imperial ou risco fiscal) avisa o jogador com **2 turnos de antecedência** para você reagir com estratégia.

<img src="docs/readme/divider_era1_gold.svg" alt="" width="100%" />

## 📱 Galeria Real do Jogo (Retrato `9:16`)

> Todas as capturas abaixo foram geradas diretamente da engine **Godot 4.7.2 (`gl_compatibility` / GLES3)** rodando o jogo real na proporção mobile vertical.

### Menu Cinemático, Mapa Estratégico 2.5D & Oficina 3D

| **1. Menu Inicial Militar Tático** | **2. Mapa Estratégico 2.5D (Era I · Ouro)** | **3. Oficina Modular 3D (Hangar 360°)** |
| :---: | :---: | :---: |
| <img src="docs/readme/01_menu_inicial.png" alt="Menu Inicial do Projeto Holloway" width="265" /> | <img src="docs/readme/02_mapa_era1_ouro.png" alt="Mapa Estratégico 2.5D na Era I" width="265" /> | <img src="docs/readme/03_oficina_3d_hangar.png" alt="Oficina Modular com Hangar 3D" width="265" /> |
| **Modo História** e **Modo Livre** em destaque, com Desafio da Semana, Sala de Legado e Configurações logo abaixo. | Mapa com relevo, bases do país em ícones, contador de forças à direita e gaveta de comandos ao alcance do polegar. | Protótipo **M3A1 Xingu** girável em 360° no Hangar 3D, com ataque, defesa e mobilidade na hora e o parecer dos engenheiros. |

### Gabinete Geracional (Era II), Modo Livre (2026+) & Sala de Legado

| **4. Gabinete de Estado (Era II · Âmbar)** | **5. Modo Livre 40 Nações (Tema Azul 2026+)** | **6. Sala de Legado & Árvore *"E se?"*** |
| :---: | :---: | :---: |
| <img src="docs/readme/04_gabinete_era2_atomo.png" alt="Gabinete Ministerial na Era II" width="265" /> | <img src="docs/readme/05_modo_livre_azul_2026.png" alt="Modo Livre Contemporâneo 2026+" width="265" /> | <img src="docs/readme/06_sala_de_legado.png" alt="Sala de Legado e Finais Múltiplos" width="265" /> |
| Na Guerra Fria (`1962`), a interface assume o tema **Cortina & Átomo** e seus **4 Ministros** evoluem para uma nova geração de especialistas. | Paleta **Azul/Ciano Orbital**, **40 nações jogáveis**, rotas vivas 3D de aviões e navios desviando dos continentes via malha oceânica A*. | Registro permanente offline dos **10 Finais da História**, **8 Finais do Modo Livre**, Museu de Engenharia e dicas contrafactuais *"E se?"*. |

<img src="docs/readme/divider_era2_amber.svg" alt="" width="100%" />

## 🎨 Identidade Visual & Os 3 Temas Dinâmicos

Uma das marcas registradas do **PROJETO HOLLOWAY** é que **o próprio aplicativo muda de atmosfera visual, cores, refração de vidro (*Liquid Glass*), tipografia e trilha sonora** conforme sua nação avança pelas Eras históricas ou entra no Modo Livre contemporâneo:

<p align="center">
  <img src="docs/readme/era_palettes_showcase.svg" alt="Paletas Oficiais das 3 Eras e Cores dos Blocos Geopolíticos" width="100%" />
</p>

| Tema / Era | Período | Cor Principal | Cor Secundária | Sensação Visual & Tipografia |
| :--- | :---: | :---: | :---: | :--- |
| **◆ Era I · Aço & Pólvora** | `1938–1949` | **Ouro / Latão** `#C9A24D` | **Petróleo** `#5B9EA6` | Sala de comando clássica em ardósia quente (`#191D23`), instrumentos metálicos e títulos em **Barlow Condensed Bold**. |
| **▪ Era II · Cortina & Átomo** | `1950–1989` | **Âmbar Atômico** `#E08238` | **Radar Frio** `#4AA8AD` | Estética de radar estratégico e corrida espacial/científica (`#161D22`), alertas âmbar e painéis de inteligência. |
| **┼ Era III · Malha & Órbita** *(+ Modo Livre)* | `1990–2040+` / `2026+` | **Ciano Orbital** `#3CCEE8` | **Violeta Ciber** `#7B89F4` | Centro de comando digital contemporâneo/futurista (`#131A27`), alto contraste luminoso e títulos em **Rajdhani Bold**. |

### Princípios de Design para Uso com Uma Mão
- **Liquid Glass Adaptativo:** painéis translúcidos com refração suave sobre o mapa nos aparelhos potentes, e **modo Zero-Copy automático** para rodar liso a 60 FPS até em celulares de entrada (`2–4 GB RAM`).
- **Tipografia Calibrada (`1080×1920`):** corpo de leitura em **Inter**, títulos táticos em **Barlow Condensed / Rajdhani** e números econômicos alinhados em **JetBrains Mono** — nunca abaixo de `22 px`.
- **Zero Emojis Genéricos:** 100% dos ícones são vetoriais SVG (**Phosphor Icons**) tingidos dinamicamente pela cor da Era atual via `IconRegistry`.

<img src="docs/readme/divider_era3_cyan.svg" alt="" width="100%" />

## 🌍 Dois Modos Completos no Mesmo Aplicativo

Você pode escolher entre uma **grande campanha histórica guiada por Eras** ou um **sandbox geopolítico contemporâneo aberto**:

| Característica | 📜 Modo História (`1938–2040+`) | 🌐 Modo Livre (`2026+` Sandbox) |
| :--- | :--- | :--- |
| **Ponto de Partida** | Prólogo Eleitoral em **1938** (5 debates dinâmicos + promessas de campanha) + Formação do Gabinete. | Entrada **Direta no Mapa** ou via **Eleição + Gabinete 2026** em tema azul contemporâneo. |
| **Nações Jogáveis** | **9 potências assimétricas:** Brasil, Estados Unidos, Alemanha, União Soviética, Reino Unido, Japão, Suíça, Irã e Bolívia. | **40 nações influentes** em todos os continentes (Américas, Europa, África, Eurásia/Oriente Médio e Ásia-Pacífico). |
| **Progressão** | **3 Eras conectadas no mesmo save** (6 fases históricas + Modo Infinito após `2035`), com renovação geracional de ministros e depreciação de armas antigas. | Sandbox contínuo trimestral com **posse dinâmica de territórios**, fronteiras vivas em shader e IA de Utilidade autônoma. |
| **Diplomacia & Rotas** | Missões diplomáticas de ida/volta, Acordos Secretos, Embargos, 6 Flashpoints 3D animados e Blocos Geopolíticos. | **Tratados Vinculantes** (Comércio, Não-Agressão, Aliança), **Propostas da IA**, **Bastidores A↔B** (aproximar ou instigar atrito entre terceiros) e **3 tipos de rotas 3D** (Mercantil, Diplomática e Militar). |
| **Narrativa & Desafios** | **52 Storylets** com memória intergeracional, **12 Megaprojetos**, **42 Eventos**, **6 Cenários de História Alternativa** e eleições periódicas. | **24 Arcos Paramétricos**, **10 Grandes Reviravoltas** (*Dossiê Vazado*, *Cúpula de Genebra*, *Último Bastião*...), **Sobrecarga Imperial** e **Coalizão Global de Contenção**. |
| **Finais na Sala de Legado** | **10 Finais Históricos** (6 vitórias + 4 quedas com *Dossiês Desclassificados* de aprendizado). | **8 Finais Exclusivos** (4 vitórias — incluindo *Federação Global Pacífica* e *Mestre das Sombras* — + 4 quedas, como *O Império que Caiu*). |

---

## 🔄 Como Funciona Cada Turno? (Fácil de Entender)

Cada turno representa **1 Trimestre (12 semanas)**. Você pode deixar o **Relógio Semanal** avançar em tempo real (`1x`, `5x` ou `10x`) vendo os aviões, navios e frentes se moverem pelo mapa, ou avançar diretamente quando terminar suas decisões.

Toda virada de trimestre segue **sempre a mesma ordem limpa e determinística**:

```mermaid
flowchart LR
    A["1. Coleta & Manutenção<br/>(Caixa, MIN, PET, ALI)"] --> B["2. Bônus do Gabinete<br/>(Defesa, Economia,<br/>Saúde e Ciência)"]
    B --> C["3. Suas Decisões<br/>(Orçamento, Oficina 3D,<br/>Diplomacia & Crises)"]
    C --> D["4. Reação Global da IA<br/>(Blocos, Tratados, Rotas<br/>e Tensão 0–100)"]
    D --> E["5. Resolução & Autosave<br/>(Frentes, Virada de Era,<br/>Finais e Save Local)"]
```

### As 4 Abas na Parte Inferior da Tela (Acesso com o Polegar)
1. **🗺️ MAPA:** gire/arraste o mundo, toque em qualquer país para ver recursos e tratados, envie missões diplomáticas, mobilize divisões ou abra a barra rápida de Forças à direita.
2. **🏛️ GABINETE:** gerencie seus **4 Ministros** (*Defesa*, *Economia*, *Saúde* e *Ciência*). Ministros competentes e leais multiplicam sua eficiência; cortar a verba de uma pasta derruba a lealdade deles!
3. **📊 PAÍS:** distribua o **Orçamento Nacional (100%)** vendo na hora a previsão de lucro ou déficit do próximo trimestre, invista na **Indústria Petrolífera**, negocie no **Mercado Global** ou construa **Megaprojetos**.
4. **🔧 OFICINA:** projete seus próprios Tanques, Aviões, Helicópteros e Navios em 3D.

---

## 🔧 Oficina Modular de Armamentos em 3D (204 Peças)

Nada de física pesada que trava o celular nem fórmulas escondidas: na **Oficina Modular**, você monta tanques, aviões, helicópteros e navios combinando **4 slots** (*Chassi/Fuselagem/Casco*, *Motor*, *Blindagem/Sistemas* e *Armamento*) dentre **204 peças divididas nas 3 Eras**, visualizando o modelo **3D em 360°** no Hangar.

Os engenheiros avaliam seu projeto na hora com **4 regras matemáticas transparentes**:

| Equilíbrio Técnico | O Que Significa na Prática? | O Que Acontece se Exagerar? |
| :--- | :--- | :--- |
| **1. Peso Total × Empuxo do Motor** | O motor aguenta carregar o peso da blindagem e do canhão? | Mobilidade cai ou o veículo fica inviável — os engenheiros sugerem um motor mais forte ou blindagem mais leve. |
| **2. Recuo da Arma × Chassi** | A estrutura suporta o tranco do armamento escolhido? | Chassi leve com canhão pesado perde estabilidade estrutural — pede chassi médio/pesado. |
| **3. Custo Industrial × Indústria** | Suas fábricas conseguem produzir esse modelo em escala? | Modelos caros demais levam mais trimestres por lote se sua Indústria Nacional for baixa. |
| **4. Complexidade × Pesquisa** | Seus cientistas dominam a tecnologia embarcada? | Complexidade acima do seu nível de Pesquisa gera risco real de falha mecânica em operação. |

> **Automação Inteligente:** ativando a **Auto-Produção** ou o **Auto-Recrutamento**, o Estado produz lotes automaticamente **somente quando o Caixa e os estoques de Minério/Petróleo estão saudáveis**, sem nunca falir sua nação por acidente.

---

## 🏗️ Arquitetura Limpa & Otimização Mobile

O código segue uma **separação estrita entre Simulação Pura (`core/`) e Interface Visual (`scenes/`)** definida em [`AGENTS.md`](AGENTS.md): toda a matemática econômica, IA, validação de veículos, crises, tratados e persistência roda de forma 100% determinística sem depender de nós visuais ou da câmera.

```mermaid
flowchart TB
    subgraph UI["Camada Visual — scenes/ (Godot Control + 2.5D + Hangar 3D)"]
        Title["TitleScreen & Fluxos<br/>(Eleição, Seleção, Legado)"]
        StoryUI["GameShell (Modo História)<br/>Mapa 2.5D + 4 Abas + Modais"]
        FreeUI["FreeModeShell (Modo Livre)<br/>Mapa 40 Nações + Rotas 3D A*"]
        Theme["HollowayTheme + IconRegistry<br/>(3 Paletas + Liquid Glass)"]
    end

    subgraph CORE["Núcleo Puro & Determinístico — core/ (Zero Dependência de UI)"]
        Turn["TurnEngine & WeeklyClock<br/>Economia, Gabinete & Crises"]
        Work["WeaponDesigner & Production<br/>204 Peças & Validador Matemático"]
        Dip["Diplomacy, BlocAI & Market<br/>Storylets & Flashpoints"]
        FreeCore["core/free_mode/<br/>Utility AI, Tratados, Bastidores,<br/>Sobrecarga & 8 Finais"]
        Save["SaveManager & LegacyProfile<br/>JSON Versionado 100% Local (user://)"]
    end

    subgraph DATA["Catálogos Estáticos Embutidos — data/ & assets/"]
        JSONs["21 Catálogos JSON Auditados<br/>(Países, Peças, Eventos, Debates)"]
        Bins["Malhas Binárias Cartográficas<br/>(Hitgrids & Ocean Mask A* 32 KB)"]
    end

    UI --> CORE
    CORE --> DATA
```

### Estrutura de Pastas do Repositório

```text
projeto-holloway/
├── assets/                  # Ícones SVG Phosphor, fontes (Inter/Barlow/Rajdhani/JetBrains), música/SFX e mapas (.png/.bin)
├── core/                    # Simulação pura e determinística (Economia, Turnos, Gabinete, Oficina, Crises, SaveManager)
│   └── free_mode/           # Motor completo do Modo Livre (40 nações, Tratados, Bastidores, Sobrecarga, Twists e Finais)
├── data/                    # 21 catálogos JSON 100% offline (9 + 40 países, 204 peças, 48 ministros, crises, storylets)
├── docs/                    # Documentação técnica, Política de Privacidade HTML, Kit das Lojas e mídia deste README
├── ios/                     # Manifesto oficial Apple (PrivacyInfo.xcprivacy)
├── scenes/                  # Telas, componentes Liquid Glass, Mapa 2.5D, Rotas 3D e Temas (HollowayTheme)
├── tests/                   # Testes automatizados via CLI headless (4.302 asserções)
└── tools/                   # Geradores de malha oceânica e verificadores de release (.py / .mjs)
```

### Destaques de Engenharia Mobile
- **Orçamento rigoroso de VRAM:** o `FreeModeShell` é instanciado e liberado sob demanda, mantendo **no máximo 2 `SubViewport`s ativos simultaneamente** e hibernando viewports ocultos (`UPDATE_DISABLED`).
- **Ciclo de Vida Mobile Nativo:** roteador completo do **Botão Voltar do Android** (fechando modais/gavetas em ordem de prioridade e protegendo contra saída acidental) + **Auto-Pause em Background** (pausa relógios, silencia áudio sem perder preferências e grava autosave ao minimizar).
- **Compatível com Páginas de 16 KB (Android 15/16+):** bibliotecas nativas `arm64-v8a` alinhadas em `0x4000` (`16 KB`) e `target_sdk = 36`.

---

## 🚀 Como Executar, Testar e Exportar

### Pré-requisitos
- **Godot Engine `4.7.2` Standard** (renderizador `gl_compatibility` / GLES3).
- *(Opcional para scripts auxiliares em `tools/`)* **Node.js 20+** ou **Python 3.8+**.

### 1. Abrir e Jogar no Desktop (Simulando Tela Vertical Mobile)
Basta abrir a pasta `projeto-holloway` no **Godot 4.7.2** e pressionar **F5**, ou rodar via terminal:

```powershell
godot --path projeto-holloway --rendering-driver opengl3
```

### 2. Executar os Testes Automatizados (`4.302` Asserções)
Todo o motor de simulação, layout responsivo (`9:16` e `9:20`), persistência, Modo Livre, UX mobile e conformidade de conteúdo das lojas é validado via CLI headless em poucos segundos:

```powershell
godot --headless --path projeto-holloway --script res://tests/run_tests.gd
```

### 3. Verificar um Pacote de Release Android (`.aab` ou `.apk`)
Confirma empacotamento dos `.bin`/`.json`, ausência de permissões sensíveis e alinhamento de memória de **16 KB**:

```powershell
# Usando Node.js (zero dependências):
node projeto-holloway/tools/verify_release_bundle.mjs "projeto-holloway/builds/Projeto Holloway.apk"

# Ou usando Python 3:
python projeto-holloway/tools/verify_release_bundle.py "projeto-holloway/builds/Projeto Holloway.aab"
```

---

## 🛡️ Privacidade, Conformidade & Licenças

- **Privacidade Zero-Coleta:** o **PROJETO HOLLOWAY** opera **100% offline**, com `permissions/internet = false`, sem contas, sem SDKs de anúncios e sem telemetria. Veja a [Política de Privacidade Bilíngue](docs/privacy-policy/index.html), a [Bíblia de Conformidade](docs/STORE_COMPLIANCE_BIBLE.md) e o [Kit de Submissão das Lojas](docs/STORE_SUBMISSION_KIT.md).
- **Atribuições Open Source (também acessíveis dentro do jogo em *Configurações → Sobre, Licenças & Privacidade*):**
  - **Godot Engine** — Licença MIT
  - **Phosphor Icons** — Licença MIT
  - **Natural Earth (1:110m Vectors)** — Domínio Público
  - **Tipografia (Inter, Barlow Condensed, Rajdhani, JetBrains Mono)** — SIL Open Font License 1.1 (OFL)

---

<div align="center">

**PROJETO HOLLOWAY · v1.2.1**  
Desenvolvido por **Alexandre Hackbardt Bolsoni**

*Estratégia geopolítica, economia nacional e engenharia modular 3D — 100% offline na palma da mão.*

</div>
