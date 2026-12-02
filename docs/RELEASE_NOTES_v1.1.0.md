# PROJETO HOLLOWAY · Release v1.1.0

**Data:** 02 de dezembro de 2026  
**Engine:** Godot Engine `4.7.2` (`gl_compatibility` / GLES3 · Android 16 `API 36` · 16 KB Page Size Ready)  
**Qualidade Verificada:** **21/21 suítes automatizadas PASS (2.223 asserções, 0 falhas)** · **100% Offline** · **Zero Anúncios**

---

## Destaques da Versão `v1.1.0`

### 1. Novo MODO LIVRE Completo (`2026+` · 40 Nações Influentes · Tema Azul Orbital)
- **40 Nações Jogáveis Simetricamente** distribuídas por Américas, Europa, África, Eurásia/Oriente Médio e Ásia-Pacífico (`data/free_mode_nations.json`), com posse dinâmica de territórios em shader GPU (`free_mode_cartographic.gdshader`).
- **Paridade 100% com os Sistemas Principais:** acesso integral à **Oficina Modular 3D (144 peças + Hangar 360°)**, **Gabinete de 4 Pastas**, **Gaveta Rápida de Forças** com Auto-Recrutamento seguro, **Relatório Completo de Turno** e **9 Popovers Explicativos** ao tocar nos indicadores do TopHUD.
- **Fluxo Duplo de Entrada:** opção **Mapa Direto** ou **Eleição + Formação de Gabinete (2026+)** com 10 debates contemporâneos inéditos (`data/free_mode_debates.json`).
- **Mapa Vivo 3D com Malha Oceânica A\* (`free_mode_living_map_3d.gd` + `free_mode_ocean_mask.bin`):**
  - 3 categorias de rotas 3D vivas: **Mercantil/Passageiros**, **Diplomática** e **Militar/Guerra**.
  - Navegação marítima estritamente oceânica por busca **A\*** com *wrap-around* transpacífico contínuo (zero navios atravessando continentes).
- **Tratados Vinculantes & Bastidores A↔B:** pactos reais de Comércio, Não-Agressão (bloqueando invasão por 8–12 turnos) e Aliança Mútua, propostas ativas da IA (`Utility AI`) e intriga diplomática entre terceiros países.

### 2. Sobrecarga Imperial, 10 Grandes Reviravoltas & 8 Finais Exclusivos do Modo Livre
- **Sobrecarga Imperial + Coalizão Global de Contenção (`imperial_overstretch_system.gd`):** expansão acelerada sem Legitimidade ou guarnições eleva custos exponenciais, dispara alertas justos com **2 turnos de antecedência** e pode desencadear rebeliões coordenadas em efeito dominó.
- **24 Storylets Paramétricos + 10 Grandes Reviravoltas (`free_mode_storylets.json`, `free_mode_twists.json`):** arcos reativos ao estado real da campanha (*Dossiê Vazado*, *Primavera das Províncias*, *Cúpula de Genebra*, *Guerra do Petróleo e Lítio*, *Traição do Aliado*, *O Último Bastião*...).
- **8 Finais Exclusivos na Sala de Legado (`free_mode_endings.gd`):** 4 vitórias (*Soberano Absoluto do Globo*, *O Mestre das Sombras*, *Federação Global Pacífica*, *Arquitetos do Caos Lucrativo*) e 4 quedas (*O Império que Caiu*, *Desmascarado pelo Mundo*, *Fragmentação Interna*, *Colapso da Máquina de Guerra*), registrados na nova 4ª aba **`MODO LIVRE`** da Sala de Legado.

### 3. Estabilidade Mobile (2–4 GB RAM) & Orçamento de VRAM
- Instanciação e liberação sob demanda (`lazy-load / queue_free`) do `FreeModeShell`, mantendo **no máximo 2 `SubViewport`s ativos simultaneamente** na GPU.
- Uniforms `country_war[41]` compatíveis com precisão mobile GLES3 e empacotamento garantido de todos os `.bin` no APK/AAB.

### 4. Conformidade Google Play & Apple App Store (2026)
- **Roteador Nativo do Botão Voltar Android (`NOTIFICATION_WM_GO_BACK_REQUEST`):** fecha modais/gavetas em ordem estrita de Z-order, retorna abas secundárias ao Mapa, protege decisões obrigatórias e exibe confirmação limpa antes de sair ao Menu ou encerrar o jogo.
- **Ciclo de Vida em Background (`PAUSED` / `FOCUS_OUT` / `RESUMED`):** pausa automaticamente os relógios semanais (Modo História e Modo Livre), silencia o áudio sem sobrescrever o mudo/volumes do jogador e grava autosave imediato.
- **Novo Modal Institucional (`scenes/ui/about_licenses_modal.gd`):** acessível em *Configurações*, exibindo créditos, versão `v1.1.0`, licenças Open Source (Godot MIT, Phosphor MIT, Natural Earth Domínio Público, Inter/Barlow/Rajdhani/JetBrains SIL OFL) e Política de Privacidade 100% legível offline + botão web.
- **Auditoria de Conteúdo (Apple 1.1 & Google Sensitive Events):** revisão integral dos 20 catálogos JSON e designações de veículos, mantendo simetria total, zero símbolos extremistas e suíte permanente `test_store_content_policy.gd`.
- **Kit Completo de Publicação:** preset `Android Play Store (AAB Release)` (`target_sdk = 36`), `ios/PrivacyInfo.xcprivacy`, `docs/privacy-policy/index.html`, `docs/STORE_SUBMISSION_KIT.md` e verificadores `tools/verify_release_bundle.py` / `.mjs` (alinhamento ELF64 de **16 KB** confirmado).

### 5. Novo `README.md` Visual e Tematizado
- Galeria com **6 capturas reais** em retrato `9:16`, vitrines vetoriais SVG das **3 Paletas de Era (`HollowayTheme`)**, fluxogramas de arquitetura/turno e guia rápido de execução.

---

## Verificação Técnica da Release
- **Suíte Headless CLI:** `21/21 suítes PASS` (`2.223` asserções, `0` falhas, `0` `SCRIPT ERROR`).
- **Verificador de Pacote (`verify_release_bundle`):** `10/10` assets `.bin`/`.json` presentes, `0` permissões proibidas (`permissions/internet = false`), `4/4` bibliotecas `.so` 64-bit alinhadas em `0x4000` (**16 KB Page Size OK**).
- **Gate GLES3 Ao Vivo:** `GLES3_LIVE_GATE_PASSED` (`Active SubViewports <= 2`).
