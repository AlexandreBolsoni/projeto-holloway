# Guia de Vozes Offline por IA (Piper TTS — `pt_BR`)

O **PROJETO HOLLOWAY** já possui integração nativa no `AdvisorOverlay` (conectada ao AudioBus **`Voices`** e ao controle deslizante **Vozes do Conselheiro** nas Configurações).

- **Com arquivos `.ogg` gerados:** sempre que o Chefe de Estado-Maior exibir uma fala com `id` (ex.: `adv_candidacy_01`), o jogo reproduz automaticamente `res://assets/voices/<id>.ogg` e silencia o bipe de digitação.
- **Sem arquivos `.ogg` gerados:** o jogo opera normalmente sem erros, usando como fallback o bipe suave de cadência (ou silêncio caso o volume de Vozes esteja em `0%`).

---

## Como gerar todas as falas em Português (`pt-BR`) 100% Offline

### Passo 1 — Baixar o Piper TTS para Windows e a voz `pt_BR`
1. Baixe o pacote oficial do **Piper TTS para Windows (`piper_windows_amd64.zip`)** no repositório oficial [rhasspy/piper/releases](https://github.com/rhasspy/piper/releases) e extraia na pasta:
   `projeto-holloway/tools/piper/` (contendo `piper.exe`).
2. Baixe um modelo oficial em Português do Brasil (licença aberta, ~60 MB) no repositório `rhasspy/piper-voices` (`pt/pt_BR/faber/medium/`):
   - `pt_BR-faber-medium.onnx`
   - `pt_BR-faber-medium.onnx.json`
   Coloque ambos os arquivos dentro de `projeto-holloway/tools/piper/`.
3. Certifique-se de ter o `ffmpeg` instalado no `PATH` do Windows (`winget install Gyan.FFmpeg`) para codificação `.ogg` Vorbis com normalização automática de volume (`-16 LUFS`).

### Passo 2 — Validar o catálogo de falas
No PowerShell, na raiz de `projeto-holloway`:

```powershell
python tools/generate_voices_piper.py --check
```

### Passo 3 — Sintetizar todos os `.ogg` automaticamente
Execute um único comando offline:

```powershell
python tools/generate_voices_piper.py --force
```

*(Ou informe caminhos customizados com `--piper C:\caminho\piper.exe --model C:\caminho\pt_BR-faber-medium.onnx`.)*

O script lerá todas as falas de `data/advisor_lines.json`, adaptará abreviações (`20$` → *"vinte de caixa"*, `P&D` → *"pesquisa e desenvolvimento"*, `1.5x` → *"um vírgula cinco vezes"*) e salvará os arquivos:

- `assets/voices/adv_candidacy_01.ogg`
- `assets/voices/adv_candidacy_02.ogg`
- `assets/voices/adv_map_01.ogg`
- `assets/voices/adv_map_02.ogg`
- `assets/voices/adv_cabinet_01.ogg`
- `assets/voices/adv_country_01.ogg`
- `assets/voices/adv_workshop_01.ogg`

Ao abrir o projeto no Godot (ou reexportar o APK), todas as falas tocarão automaticamente com controle independente de volume!

---

## Substituição Customizada de Músicas das 3 Eras (`res://assets/music/`)

As 3 trilhas sonoras em loop (`era_1.wav`, `era_2.wav`, `era_3.wav`) são geradas por `tools/generate_era_music.py`.
Caso deseje usar faixas próprias, basta copiar arquivos com os nomes exatos abaixo para `projeto-holloway/assets/music/`:
- `era_1.ogg` (Era 1: 1938–1944)
- `era_2.ogg` (Era 2: Guerra Fria)
- `era_3.ogg` (Era 3: Guerra Tecnológica)

O `AudioManager` prioriza automaticamente qualquer `.ogg` presente na pasta com *crossfade* suave de `1.8s` na transição entre Eras.
