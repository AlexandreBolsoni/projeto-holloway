# Plano Mestre — Liquid Glass, Otimização Mobile (Baixa RAM a Topo de Linha), Segurança Offline & Comando Tático

Documento técnico de referência registrado no repositório antes da implementação, consolidando as 14 diretrizes aprovadas em revisão prática.

---

## 1. Engenharia de Otimização para Celulares Antigos & Pouca Memória (1,5–3 GB RAM)

Objetivo: rodar fluido desde aparelhos antigos de entrada (GPUs Mali-G52 / PowerVR / Adreno 610 e 2 GB RAM) até telas de 120 Hz, **sem perda visual, sem vazamentos de memória e sem travamentos**:

1. **Redução de 98% na Memória RAM do Clique Cartográfico (`8,4 MB` → `128 KB`):**
   - Converter `world_id_map.png` no boot para uma grade compacta `PackedByteArray` (`512×256`, 1 byte por célula) e liberar a `Image` RGBA descompactada da RAM imediatamente.
2. **Ciclo de Memória de Áudio por Era & Cache Único (`ResourceCache`):**
   - Liberar da RAM a trilha musical da Era anterior ao avançar para 1950 (Era II) e 2025 (Era III).
   - Instância única compartilhada para texturas SVG/PNG, fontes e materiais (zero `load()` ou `StyleBoxFlat.new()` redundante em loops).
3. **Gating Inteligente dos 3 `SubViewports` (`0,0 ms` quando ocultos):**
   - Na Tela Inicial, Seleção e Prólogo: todos os `SubViewports` 3D/2.5D permanecem em `UPDATE_DISABLED` + `set_process(false)`.
   - Na aba **Mapa**: Hangar 3D da Oficina fica `100%` pausado (`0,0 ms`).
   - Nas abas **Gabinete / País / Oficina**: o Mapa congela o último quadro renderizado na VRAM (`UPDATE_DISABLED`), permitindo que o shader **Liquid Glass** refrate as cores reais do mapa ao fundo a **custo zero de GPU**.
4. **Shader do Mapa `-57%` Mais Leve (7 → 3 Leituras de Textura por Pixel):**
   - Pré-gravar o contorno interno dos países no canal Azul (`B`) de `world_id_map.png`, eliminando 4 leituras vizinhas por pixel em `map_cartographic.gdshader` com fidelidade visual 100% idêntica, e usar `LINEAR_WITH_MIPMAPS` (sem anisotrópico desperdiçado) nos sprites zenitais 90°.
5. **Atualização Preguiçosa (`Dirty-Flag Lazy UI`) & HUD *In-Place*:**
   - `_refresh_all()` reconstrói apenas a aba visível e marca as abas ocultas como `dirty`; o relógio semanal (`1x / 5x / 10x`) atualiza textos e barras do `TopHud` *in-place* sem destruir nós; a previsão fiscal calcula o próximo turno sem clonar `GameState.to_dict()`.
6. **4 Modos de Performance (`PerformanceManager`) + Auto-Detecção & Governador Anti-Travamento:**
   - **Econômico (`eco`):** escala 3D `0.75×`, sem MSAA, Liquid Glass Leve (1-tap mipmap + refração SDF), sombras secundárias desligadas e geometria enxuta no hangar (`24` segs).
   - **Equilibrado (`balanced` · Padrão Mobile 60 FPS):** escala nativa `1.00×` (substituindo o antigo `1.5×` que renderizava `2,25×` pixels), Liquid Glass Kawase 5-tap, todas as unidades ativas.
   - **Alta (`high`):** escala `1.25×` + MSAA 2× + Liquid Glass 9-tap.
   - **Ultra (`ultra`):** escala `1.50×` (teto seguro de VRAM) + MSAA 4×.
   - **Governador Dinâmico:** se o tempo médio de quadro passar de `22 ms` (`< 45 FPS`) por 3 segundos seguidos, reduz automaticamente 1 degrau de blur/escala 3D para evitar engasgos.

---

## 2. Arquitetura de Segurança, Privacidade & Integridade Offline

1. **Escrita Atômica Transacional (`autosave.json.tmp` → Verificação → `.bak` → `autosave.json`):**
   - Impede corrupção de save caso a bateria acabe ou o Android encerre o processo por pouca memória; restaura automaticamente `autosave.json.bak` se o arquivo principal falhar.
2. **Assinatura de Integridade `SHA-256`:**
   - Calcula e verifica hash `SHA-256` do estado salvo, acionando fallback limpo para `.bak` em caso de truncamento ou adulteração inválida.
3. **Sanitização Estrita de Estado (`NaN` / `Inf` / Limites):**
   - `GameState.from_dict()` valida `is_finite()`, aplica `clampf`/`clampi` em todos os indicadores, garante soma orçamentária exata de `100%` e higieniza nomes digitados na Oficina (`<= 32` caracteres seguros).
4. **Confinamento de Caminhos (`user://`) & Zero Permissão de Rede:**
   - Bloqueio de *path traversal* fora de `user://`, manutenção de `permissions/internet=false` no Android e autosave automático em `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_WM_CLOSE_REQUEST`.

---

## 3. Liquid Glass Sem Bordas, UX, Mapa Livre, Guerra & Indústria Petrolífera

7. **Liquid Glass Sem Bordas & Simetria Total:** `liquid_glass.gdshader` + `BackBufferCopy` sobre o mapa; remoção de `border_width` das caixas internas; margens laterais idênticas (`24px`) e colunas 100% simétricas.
8. **Ampliação de Fontes e Componentes (`1080w`):** mínimo de `25–26px` em legendas/selos, `30–32px` em textos e botões, `38–50px` em títulos/números, ícones `30–40px` e fim de cortes por `clip_text`.
9. **Navegação 100% Livre no Mapa-Múndi:** desbloqueio do pan vertical (`pos.y`) no zoom inicial compensando `TopHud` e gaveta inferior, zoom panorâmico ampliado e recolhimento automático da gaveta ao arrastar o mapa.
10. **Pausa e Velocidade Separados:** botões dedicados **`[ ⏸ / ▶ ]`** (pausa/retomada em 1 toque) e **`[ 1x · 5x · 10x ]`** no `TopHud`.
11. **Comando `Enviar / Lançar Ofensiva` + `MÁX` nas Frentes:** controles **`[ −1 ] [ +1 ] [ MÁX ]`** e botão **`[ ⚔ ENVIAR / LANÇAR OFENSIVA ]`** despachando colunas visuais no mapa e resolvendo avanço **semana a semana**.
12. **Ancoragem Matemática 1:1 dos Ícones 3D e Linhas de Guerra:** sincronização de `Camera3D` via `canvas_transform.affine_inverse()` após o movimento da câmera 2D no mesmo frame e remoção da trava `maxf(1.2)`.
13. **Guia `?` Completo & Escalas Financeiras:** explicação clara na tela e barra de recursos clicável para `$ mil` (milhares), `$ M` (milhões), `$ B` (bilhões), `MIN`, `PET`, `ALI`, `P&D`, `CORRIDA`, `CIBER`, **Espionagem** (`+14 P&D` roubado), **Tecnologia** e **Guerra**, mais alerta ativo de falta de Petróleo com atalho de 1 toque ao Mercado Global.
14. **Programa Nacional de Indústria Petrolífera & Combustível Sintético:** investimento nacional na aba **País** (3 níveis progressivos: `+3`, `+6` e `+10 Petróleo/turno` permanentes) para conquistar autossuficiência energética própria.
