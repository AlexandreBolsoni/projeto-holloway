# Bíblia de Publicação e Conformidade nas Lojas — PROJETO HOLLOWAY (Google Play & Apple App Store · 2026)

> **Finalidade:** Documento mestre de referência técnica, jurídica e editorial (pode ser salvo em `docs/STORE_COMPLIANCE_BIBLE.md`) reunindo todas as políticas vigentes em **dezembro de 2026** da **Google Play Store** e da **Apple App Store**, aplicadas especificamente ao **PROJETO HOLLOWAY** (Godot 4.7.2, 100% offline, sem anúncios, estratégia geopolítica vertical 9:16).

---

## 1. Requisitos Técnicos Obrigatórios em 2026

| Requisito | Google Play Store (Android) | Apple App Store (iOS) | Padrão Obrigatório no Projeto Holloway |
| :--- | :--- | :--- | :--- |
| **Conta de Desenvolvedor** | **US$ 25** (taxa única) + verificação de identidade | **US$ 99/ano** (Apple Developer Program) | Priorizar publicação inicial na Google Play; expandir para App Store após validação real. |
| **SDK / API Mínima** | **Android 16 (API level 36)** obrigatório desde 31/08/2026 ([Android Developers](https://developer.android.com/google/play/requirements/target-sdk)) | **Xcode 26 + iOS 26 SDK** obrigatório desde 28/04/2026 ([MobiLoud 2026](https://www.mobiloud.com/blog/app-store-requirements-and-pitfalls/)) | Configurar `target_sdk = 36` no export Gradle do Godot 4.7.2. Para iOS, compilar em macOS/CI com Xcode 26. |
| **Formato de Pacote** | **AAB (Android App Bundle)** assinado com *Release Keystore* ([Godot Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)) | **IPA** assinado (arm64) via Xcode / Transporter | Nunca subir `.apk` na Play Store; usar **Play App Signing** e guardar backup criptografado da keystore. |
| **Páginas de Memória 16 KB** | Obrigatório em dispositivos 64-bit para API 35+; bloqueio total de updates em 01/02/2027 ([Android Page Sizes](https://developer.android.com/guide/practices/page-sizes)) | N/A | Compilar com Godot 4.7.2 (NDK r28+) e validar alinhamento de todas as `.so` no *APK Analyzer* do Android Studio + emulador 16 KB. |
| **Teste Pré-Produção** | Contas pessoais novas exigem **Teste Fechado com ≥ 12 testadores contínuos por 14 dias** ([Play Console Help](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)) | TestFlight opcional + revisão humana direta da Apple | Recrutar **16–18 testadores reais** no Android para manter folga acima de 12 durante os 14 dias seguidos. |
| **Privacidade & Manifesto** | Formulário **Data Safety** + URL pública HTTPS de Política de Privacidade | Arquivo **`PrivacyInfo.xcprivacy`** obrigatório ([Apple Docs](https://developer.apple.com/documentation/bundleresources/adding-a-privacy-manifest-to-your-app-or-third-party-sdk)) + rótulo *App Privacy* | Declarar **"Nenhum dado coletado"**; hospedar Política de Privacidade no GitHub Pages e linkar nas Configurações. |

---

## 2. Auditoria de Conteúdo Sensível (Guerra, Geopolítica e Países Reais)

Jogos de estratégia sobre Segunda Guerra Mundial e geopolítica são permitidos nas duas lojas, desde que respeitem **4 linhas vermelhas** da [Apple App Review Guideline 1.1](https://developer.apple.com/app-store/review/guidelines/) e da **Política de Eventos Sensíveis / Discurso de Ódio da Google Play**:

### 2.1 Conflitos Reais Atuais / Recentes (Maior Risco do Modo Livre 2026)
- **Regra:** Apple **Guideline 1.1.7** e Google **Sensitive Events** proíbem conceitos que capitalizem ou explorem conflitos violentos atuais, terrorismo ou epidemias reais.
- **Ponto de atenção no Holloway:** O Modo Livre contemporâneo (2026) incluiu pares atualmente em conflito real sensível (`isr/pse`, `rus/ukr`).
- **Blindagem obrigatória:**
  1. **Nunca** retratar atrocidades, terrorismo ou eventos reais em andamento nos textos de `free_mode_storylets.json`, `free_mode_debates.json` ou nas capturas de tela da loja.
  2. Apresentar o Modo Livre explicitamente como **simulador abstrato de diplomacia, logística e estratégia fictícia** (com foco em acordos, economia, paz e engenharia).
  3. Evitar destacar países em conflito ativo nas imagens promocionais da Play Store / App Store — priorizar prints com Brasil, EUA, Europa Ocidental, Japão, Oficina 3D e Gabinete.

### 2.2 Símbolos Extremistas e Criminosos de Guerra (Era I — 1938)
- **Regra:** Proibição absoluta de suásticas, símbolos nazistas e uso de nomes de criminosos de guerra reais em jogos (especialmente rigoroso na Alemanha/UE).
- **Status do Holloway:** **Aprovado.** O projeto já utiliza bandeiras estilizadas sem símbolos proibidos e ministros/generais 100% fictícios (`Gen. Artur Vasconcelos`, `Dr. Roberto Caldas`, etc.). Manter essa regra estritamente em futuras expansões.

### 2.3 Proibição de "Inimigo Único" de Uma Nacionalidade (Apple 1.1.2)
- **Regra:** *"Inimigos dentro de um jogo não podem mirar exclusivamente uma raça, cultura, governo real ou entidade real específica."*
- **Status do Holloway:** **Aprovado.** Todas as 9 nações do Modo História e todas as 40 nações do Modo Livre são jogáveis de forma simétrica, com blocos dinâmicos e sem vilanização fixa de nenhum povo.

### 2.4 Classificação Etária (IARC / Apple Age Rating) & Armadilha COPPA
- Combate no Projeto Holloway é **100% abstrato em mapa** (sem sangue, gore ou violência gráfica realista).
- Responder aos questionários declarando **temas militares/guerra abstrata e crises políticas** → resulta na classificação segura **`12+` (Adolescentes)**.
- **Regra crítica:** **NUNCA** marcar o jogo como voltado para crianças (`< 13 anos` / *Designed for Families*), o que acionaria auditorias COPPA desnecessárias para um jogo de estratégia adulta/juvenil.

---

## 3. Boas Práticas Técnicas, UX e Licenças Exigidas na Revisão

1. **Botão Voltar Nativo do Android (`NOTIFICATION_WM_GO_BACK_REQUEST`):**
   - Pressionar "Voltar" no Android deve fechar o modal/gaveta aberto, retornar à tela anterior ou exibir confirmação limpa de saída no Menu Inicial — nunca travar nem encerrar abruptamente sem salvar.
2. **Ciclo de Vida em Background (`NOTIFICATION_APPLICATION_PAUSED` / `FOCUS_OUT`):**
   - Ao minimizar o app ou receber uma ligação, pausar automaticamente o relógio semanal, o áudio (`AudioServer`) e gravar o autosave se houver alteração pendente.
3. **Permissões Mínimas no Manifesto:**
   - Manter **zero permissões sensíveis** (sem Câmera, Microfone, Localização, Contatos ou Armazenamento Externo). O Godot grava saves nativamente em `user://` sem pedir nenhuma permissão ao usuário.
   - Enquanto o jogo for 100% offline, manter `permissions/internet = false` no `export_presets.cfg`.
4. **Tela de Sobre, Créditos & Licenças Open Source (dentro de `SettingsModal`):**
   - Exibir de forma acessível:
     - **Desenvolvedor:** Alexandre Hackbardt Bolsoni + versão do app.
     - **Engine:** Godot Engine (Licença MIT).
     - **Ícones:** Phosphor Icons (Licença MIT) *(e Game-icons.net CC BY 3.0 caso algum ícone deles seja utilizado)*.
     - **Mapa Cartográfico:** Natural Earth 1:110m (Domínio Público).
     - **Tipografia:** Inter / Barlow Condensed / JetBrains Mono (SIL OFL).
     - **Link clicável:** Política de Privacidade (abre navegador externo via `OS.shell_open()`).
5. **Higiene de Produção (Zero Debug / Zero Menção Cruzada):**
   - Remover qualquer rótulo `"debug"`, `"beta"`, `"teste"`, `"em breve"` ou botão sem ação.
   - Garantir que **nenhuma variável `{...}` crua** apareça em nenhum texto.
   - **Apple Guideline 2.3.10:** na build e página da App Store, nunca mencionar "Android" ou "Google Play" em textos, capturas de tela ou ícones (e vice-versa na Play Store).
6. **Vantagem Estratégica do Modelo Offline + Sem Anúncios:**
   - Zero SDKs de anúncios ou analytics → sem prompt ATT (iOS), sem risco de banners quebrando layout, sem obrigação de fluxo de exclusão de conta em servidor (obrigatório apenas quando o app cria contas online).

---

## 4. Modelo Pronto — Política de Privacidade (GitHub Pages)

Salve como `index.html` ou `privacidade.md` em um repositório público (GitHub Pages) para gerar uma URL HTTPS permanente exigida pela Google Play e pela Apple App Store:

```markdown
# Política de Privacidade — PROJETO HOLLOWAY

**Última atualização:** Dezembro de 2026  
**Desenvolvedor:** Alexandre Hackbardt Bolsoni  
**Contato de suporte:** [seu-email-de-suporte@exemplo.com]

## 1. Coleta de Dados
O aplicativo **PROJETO HOLLOWAY** é um jogo de estratégia **100% offline** e **sem anúncios**. Nós **não coletamos, não armazenamos em servidores externos, não vendemos e não compartilhamos** nenhum dado pessoal, dado de localização, identificador de dispositivo ou telemetria de uso.

## 2. Armazenamento Local no Dispositivo
Todo o progresso de jogo (campanhas salvas, configurações de áudio/gráficos e Sala de Legado) é armazenado exclusivamente no armazenamento interno privado do seu próprio dispositivo. Você pode apagar esses dados a qualquer momento usando a opção **"Excluir Campanha Salva"** nas Configurações do jogo ou desinstalando o aplicativo.

## 3. Serviços de Terceiros e Anúncios
O aplicativo não utiliza redes de anúncios, SDKs de rastreamento ou serviços de análise de terceiros.

## 4. Privacidade de Crianças
O jogo é classificado para o público geral a partir de 12 anos (estratégia geopolítica abstrata) e não coleta dados de crianças ou adultos.

## 5. Alterações e Contato
Caso futuras atualizações adicionem recursos opcionais online, esta Política de Privacidade será atualizada antes do lançamento. Para dúvidas ou suporte, entre em contato pelo e-mail: **[seu-email-de-suporte@exemplo.com]**.
```

---

## 5. Modelo Pronto — App Review Notes (Para os Revisores da Apple e Google)

Cole no campo **App Review Notes** (App Store Connect) ou notas de acesso (Play Console) ao enviar para revisão:

> **PROJETO HOLLOWAY** is a 100% offline, ad-free, single-player abstract geopolitical, economic, and modular engineering strategy game.
> - **No account or internet required:** All modes (Story Mode and Free Mode) work completely offline with zero data collection.
> - **Symmetrical, non-discriminatory gameplay:** Players can choose any nation symmetrically; there is no targeted real-world enemy group, no extremist/prohibited symbols, and no realistic violence or gore (all military actions are abstract map indicators).
> - **Fictionalized strategy sandbox:** Historical and contemporary modes focus on logistics, diplomacy, peacebuilding, domestic management, and modular vehicle engineering rather than exploiting real-world current events.

---

## 6. Checklist Final Pré-Publicação

- [ ] **Código & UX:** Botão Voltar do Android funcionando em todas as telas + pausa automática de áudio/relógio ao minimizar o app.
- [ ] **Conteúdo:** Revisão final dos textos do Modo Livre (sem explorar conflitos reais atuais) e zero placeholders `{...}` ou strings `"debug"/"beta"`.
- [ ] **Créditos & Licenças:** Modal *Sobre & Licenças* nas Configurações + link para Política de Privacidade.
- [ ] **Build Android (Play Store):** `target_sdk = 36`, `permissions/internet = false`, *Release Keystore* com backup seguro, exportação `.aab`, validação de **16 KB page size** no Android Studio e 100% das suítes + Gate GLES3 verdes.
- [ ] **Play Console:** Data Safety (*No data collected*), classificação etária **12+**, URL da Política de Privacidade ativa, 4–8 screenshots limpos na vertical e **Teste Fechado com 15–18 pessoas por 14 dias consecutivos**.
- [ ] **App Store (quando avançar para iOS):** Compilação no **Xcode 26 / iOS 26 SDK**, `PrivacyInfo.xcprivacy` válido, zero menções a Android/Play Store e *App Review Notes* preenchidas.

---

## 7. Fontes Oficiais (2026)

1. [Android Developers — Target API Level Requirement (Android 16 / API 36)](https://developer.android.com/google/play/requirements/target-sdk)
2. [Android Developers — Support 16 KB Memory Page Sizes](https://developer.android.com/guide/practices/page-sizes)
3. [Google Play Console Help — Closed Testing Requirements (12 Testers / 14 Days)](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)
4. [Apple Developer — App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
5. [Apple Developer Documentation — Adding a Privacy Manifest (`PrivacyInfo.xcprivacy`)](https://developer.apple.com/documentation/bundleresources/adding-a-privacy-manifest-to-your-app-or-third-party-sdk)
6. [MobiLoud — App Store Requirements for 2026 (Xcode 26 / iOS 26 SDK)](https://www.mobiloud.com/blog/app-store-requirements-and-pitfalls/)
7. [Godot Engine Docs — Exporting for Android (Gradle AAB & Keystore)](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)
