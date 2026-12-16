# PROJETO HOLLOWAY — Release Notes `v1.1.1`

**Data:** 03/12/2026  
**Desenvolvedor:** Alexandre Hackbardt Bolsoni  
**Engine:** Godot 4.7.2 (`gl_compatibility` / GLES3 · Retrato Vertical `9:16`–`20:9` · 100% Offline)  
**Versão Android:** `versionName="1.1.1"` · `versionCode=11` (`targetSdk=36`)

---

## 1. Menu Inicial Militar Tático (`TitleScreen` v1.1.1)
- **Nova Identidade Visual Militar:**
  - Remoção da imagem quadrada da estrela no menu inicial (`assets/icon.png` permanece exclusivamente como ícone de instalação do aplicativo) e remoção de `"1938–2040+"` do cabeçalho, mantendo `◆ ALTO COMANDO DE ESTADO ◆` limpo acima da tipografia monumental **`PROJETO HOLLOWAY`**.
  - **Teatro Estratégico Continental em Tempo Real:** sobre o mapa-múndi em movimento, mísseis balísticos/nucleares, retículas de travamento de alvo, rastros incandescentes, domos termais e ondas de choque concêntricas são simulados **100% em massa terrestre continental** (validados célula + vizinhança 3×3 via `free_mode_ocean_mask.bin`, com zero lançamentos ou explosões no mar).
  - **Lista Vertical Única em Apple Crystal / Liquid Glass (`VerticalCrystalMenuColumn`, retrato 9:16–20:9):**
    1. **Cabeçalho Crystal Glass (`TitleHeroPlate`):** placa translúcida com shader Kawase blur (`liquid_glass.gdshader`, variante `"crystal"`), menisco especular superior e barra contínua das 3 Eras.
    2. **Cartão Crystal Glass `MODO LIVRE` (Ciano Orbital · topo da lista):** dossiê translúcido (`País`, `Era III` e `Data/Turno`) seguido por **`NOVO MODO LIVRE`** e **`CONTINUAR MODO LIVRE`** empilhados verticalmente.
    3. **Espaço de Respiro + Cartão Crystal Glass `MODO CARREIRA` (Ouro · segundo da lista):** dossiê translúcido (bandeira, `País`, `Era` e `Data/Turno`) seguido por **`NOVA CARREIRA`** e **`CONTINUAR MODO CARREIRA`** empilhados verticalmente.
    4. **Dock Crystal Glass Inferior (`UtilityGlassDock`) + Rodapé:** **`DESAFIO SEMANAL`** | **`SALA DE LEGADO`**, botão compacto centralizado **`CONFIGURAÇÕES`** e rodapé `VERSÃO v1.1.1` / `Desenvolvido por Alexandre Hackbardt Bolsoni`.

## 2. Modo Livre — Frentes de Guerra, Realocação, Avanço/Recuo, Paz & Favorabilidade
- **Rotas de Guerra 3D Estilizadas (`FreeModeLivingMap3D`):**
  - Corredor tático dividido dinamicamente no ponto exato da frente (`front_ratio`), anel 3D pulsante de choque na linha de contato e movimentação direcional diferenciando **Avanço** vs. **Recuo**.
- **Comando Direto de Frentes Ativas (`FreeModeShell` + `TerritoryControlSystem`):**
  - Realocação imediata de tropas na frente (`−1 DIV`, `+1 DIV`, `MÁX`) e acionamento de **`OFENSIVA`** blindada/aérea (`+14%` de impulso).
  - Indicador explícito de tendência militar: **`▲ AVANÇANDO`** vs. **`▼ RECUANDO`**.
  - Encerramento diplomático de guerras ativas via **`CESSAR-FOGO`** ou **`PAZ NEGOCIADA ($25M)`**, selando trégua vinculante de 6 turnos.
- **Medidores de Tensão & Favorabilidade (`0–100%`):**
  - Exibição contínua da **Tensão Global (`0–100`)** no TopHUD do Modo Livre.
  - Cartão bilateral com barras de **Nível de Tensão (`0–100`)** e **Favorabilidade Diplomática (`0–100%`)** tanto na gaveta de territórios quanto no modal de **Bastidores (`A ↔ B`)**.

## 3. Navegação Interna, Gabinete Automático, Conselheiro no Modo Livre & UX de Saves
- **Menu Interno de Pausa no Modo Livre (`FreeModePauseMenuModal`):**
  - Clicar no botão **`MENU`** durante o Modo Livre agora pausa o relógio e abre um menu centralizado com **`CONTINUAR PARTIDA`**, **`CONSELHEIRO DE ESTADO-MAIOR`**, **`CONFIGURAÇÕES DO SISTEMA`** e **`SALVAR E SAIR PARA O MENU INICIAL`** (em vez de encerrar a partida diretamente).
- **Seleção Aleatória Válida de Gabinete ao Pular para o Mapa (Modo Livre):**
  - Ao iniciar o Modo Livre indo direto para o Mapa (sem passar por Eleição + Gabinete), as 4 pastas (**Defesa, Economia, Saúde e Ciência**) são preenchidas automaticamente por sorteio válido entre os ministros oficiais da Era III (`ministers.json`), incluindo autocura automática para saves anteriores.
- **Conselheiro de Estado-Maior Integrado ao Modo Livre (`AdvisorOverlay` + `advisor_lines.json`):**
  - O Chefe de Estado-Maior agora orienta o jogador proativamente nas telas do Modo Livre (`Mapa`, `Gabinete`, `País` e `Oficina 3D`, além da Eleição 2026) em estilo visual Ciano Orbital (Era III), com suporte a **`MAIS DETALHES`**, **`GUIA & SIGLAS`**, **`PULAR`** e acionamento sob demanda pelo botão **`?`**.
- **Pop-up Centralizado para Exclusão de Save-Game (`SettingsModal`):**
  - A confirmação de exclusão de campanha salva foi convertida em um **modal sobreposto centralizado na tela** (`ConfirmDeletePopupOverlay`), exibindo imediatamente o alerta e os botões **`CANCELAR`** e **`CONFIRMAR EXCLUSÃO`** sem exigir rolagem.
- **Salvar e Sair para o Menu no Modo História (`SettingsModal` + `TopHud`):**
  - Adicionado botão **`MENU`** no `TopHud` do Modo História e botões explícitos **`SALVAR E SAIR PARA O MENU`** / **`SALVAR CAMPANHA E SAIR PARA O MENU`** dentro de **Configurações** durante partidas ativas.
- **Autosaves por Ocasião no Modo Livre:** Gravação automática atômica (`SHA-256` + `.tmp` + `.bak`) em todas as decisões-chave e ao pausar/sair.
- Correção integral do nome do desenvolvedor (**Alexandre Hackbardt Bolsoni**) em todos os créditos, documentos, política de privacidade e suítes de teste.

## 4. Verificação Automatizada
- **22/22 suítes automatizadas PASS** (`2.398` asserções aprovadas, `0` falhas, `0` `SCRIPT ERROR`).
- **Auditoria estática e de conteúdo:** `111` scripts verificados (`0` problemas, `0` emojis Unicode, `0` chamadas de rede) + **Gate GLES3 ao vivo PASS**.
- **Bundle Android (`v1.1.1`):** alinhamento ELF64 `16 KB` (`0x4000`) aprovado, `permissions/internet=false` e todos os binários cartográficos presentes.
