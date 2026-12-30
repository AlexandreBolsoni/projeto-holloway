# Estudo Técnico Aprofundado — Sistema Gráfico e Pipeline de Renderização do PROJETO HOLLOWAY

**Versão analisada:** `v1.3` (Pacote A + Pacote B: 18 Recursos Visuais Escaláveis em GLES3)  
**Engine e Backend:** Godot Engine `4.7.2` · `gl_compatibility` (OpenGL ES 3.0 mobile / OpenGL 3.3 desktop)  
**Orientação e Viewport Base:** Retrato vertical `1080 × 1920` (`canvas_items` + `expand`, adaptando nativamente de `9:16` até `20:9` Edge-to-Edge)  
**Escopo:** Auditoria fiel 100% baseada no código-fonte real do projeto — detalhando renderização de mapas, Hangar 3D, shaders, materiais PBR, normal maps, roughness, ambient occlusion, HDR/HDRI, iluminação, sombras, reflexos, interface Liquid/Crystal Glass e otimizações de VRAM/FPS para celulares de entrada (`2 GB RAM`) até topos de linha (`120 Hz`).

> **Atualização (dezembro de 2026):** os materiais, o HDRI, as sombras, os reflexos do hangar e as nuvens do mapa mudaram. Onde este documento divergir, vale [ESTUDO_ILUMINACAO_E_MATERIAIS.md](ESTUDO_ILUMINACAO_E_MATERIAIS.md).

---

## 1. Visão Geral do Pipeline Gráfico

O **PROJETO HOLLOWAY** adota uma arquitetura gráfica híbrida **2D Cartográfico + 2.5D/3D Ortogonal + Estúdio PBR 3D**, executando exclusivamente sobre o renderizador **`gl_compatibility` (GLES3)** (`project.godot`):

- **Por que GLES3 (`gl_compatibility`) e não Forward+ / Vulkan Mobile?**
  - Garante ampla compatibilidade desde **Android 7.0 (`min_sdk = 24`)** até **Android 16 (`target_sdk = 36`)**, incluindo GPUs móveis GLES3 de entrada (ex.: Adreno 306+, Mali-T628+/G31/G52, PowerVR GE8320) e aparelhos de `2–4 GB RAM` sem depender de drivers Vulkan recentes. *(Nota: GPUs exclusivamente OpenGL ES 2.0, como Mali-400, não são compatíveis com GLES3.)*
- **Orçamento de VRAM e Compressão de Texturas:**
  - `textures/vram_compression/import_etc2_astc = true` (`ETC2/ASTC` em mobile e `S3TC/BPTC` em desktop).
  - Texturas cartográficas de cor (`world_base.png` e `world_borders.png`, geradas em `4096×2048`) usam **compressão VRAM + mipmaps** e limite **`process/size_limit = 2048`** (`2048×1024` efetivos em GPU).
  - Mapas de identificação por cor (`world_id_map.png` e `free_mode_id_map.png`, `2048×1024`) usam **`compress/mode = 0` (Lossless)** e **`mipmaps/generate = false`**, evitando que compressão por blocos ou filtragem de mip corrompam os índices RGB dos países.
  - Sprites de unidades (`assets/units/*.png`, `256×256` RGBA, gerados por supersampling 2× a partir de `512×512`) e overlays (`grain_subtle.png`, `map_vignette.png`) usam modo **Lossless**.

```mermaid
flowchart TB
    subgraph SCREEN["Viewport Raiz (1080×1920 Portrait · gl_compatibility / GLES3)"]
        BG["Camada Base<br/>TitleScreen 2D / GameShell / FreeModeShell"]
        MAPVP["SubViewport Mapa 2.5D<br/>Sprite2D + Shader Cartográfico (3 fetches/px)<br/>+ CartographicCamera2D"]
        MINI3D["SubViewport Miniaturas 3D (transparent_bg)<br/>Camera3D Ortogonal (-90° Nadir)<br/>UnitMiniatures3D / FreeModeLivingMap3D"]
        TAGS["CanvasLayer 4 — Tags Screen-Space<br/>Pílulas de Países e Conflitos (Solver anti-sobreposição)"]
        BBC["BackBufferCopy (COPY_MODE_VIEWPORT)<br/>Ativo apenas em Balanced / High / Ultra"]
        UI["Chrome UI — Liquid / Crystal Glass<br/>TopHud, Gavetas, Abas e Modais"]
        HANGAR["SubViewport Hangar 3D (Aba Oficina)<br/>Camera3D Perspectiva FOV 33° · ACES · Sky IBL · PBR"]
    end

    BG --> MAPVP --> MINI3D --> TAGS --> BBC --> UI
    BG -. "Alternância exclusiva (≤ 2 SubViewports ativos)" .-> HANGAR
```

---

## 2. Matriz Completa de Recursos Gráficos (O Que Existe vs. O Que Foi Evitado de Propósito)

Esta tabela resume com transparência técnica cada recurso gráfico moderno e como ele é tratado hoje no **PROJETO HOLLOWAY**:

| Recurso Gráfico | Estado Atual no Jogo | Implementação Exata e Motivo Mobile |
| :--- | :--- | :--- |
| **Materiais PBR** | **Implementado no Hangar 3D** | `StandardMaterial3D` em `vehicle_hangar_3d.gd` com `albedo_color`, `roughness`, `metallic`, `metallic_specular`, `clearcoat` (vidros/cabines), `emission` (`1.45×`) e `vertex_color_use_as_albedo`. No mapa 3D, miniaturas são intencionalmente `shaded = false`. |
| **Normal Maps / Bump** | **DEM Geodésico Real (Mapa) + Micro-Normal Procedural (Hangar)** | Mapa (`balanced`/`high`/`ultra`): `world_normal.png` (`2048×1024`, BPTC/ASTC + mipmaps) derivado offline do DEM numérico público **NOAA ETOPO2v2c** (em metros, Sobel geodésico compensado por `cos(lat)`), combinado com `world_base_neutral.png` (sem hillshade pré-assado, eliminando iluminação dupla). Em `ultra_light`/`eco`, preserva o caminho legado de 3 fetches em `world_base.png`. Hangar: `_shared_satin_normal_tex` (`128×128` RGB8 procedural, `< 50 KB` VRAM) + `NORMAL` analítico derivado das 2 ondas em `NavalWaterBasin` (`balanced`+). |
| **Roughness** | **Escalar PBR + `world_material.png` (Mapa) + Água Analítica (Hangar)** | Mapa (`balanced`+): `world_material.png` empacota `R = water_roughness`, `G = terrain_cavity` (`[0.78, 1.00]`, usado em `high`/`ultra`) e `B = bathymetry` piecewise (`0–200 m / 200–2000 m / >2000 m`). Hangar: calibração PBR/vidro LDR (`0.05` canopy até `0.72` borrachas/esteiras) e água naval com Fresnel + espuma de casco (`balanced`+). |
| **Ambient Occlusion (AO)** | **Vertex AO (Hangar) + Cavidade DEM (Mapa `high`/`ultra`)** | Hangar 3D usa Vertex AO assado em `_push_vertex()` (`up_ao * height_ao ∈ [0.62, 1.04]`). O gate experimental **`H2` (SSAO no Compatibility 4.7.2) foi testado em A/B real e REJEITADO** (`hangar_ssao = false` em todos os tiers: não produziu oclusão visível em GLES3 Compatibility e introduziu pico `worst = 34.69 ms`). **SSIL não existe no Compatibility.** |
| **HDR e Tonemapping** | **Saída LDR com Curva ACES (Hangar 3D)** | O renderer `gl_compatibility` opera com saída 3D **LDR** (`R10G10B10A2` sRGB), **sem HDR verdadeiro** e sem `viewport/hdr_2d`. No Hangar 3D aplicamos `TONE_MAPPER_ACES` (`exposure = 1.12`, `white = 4.5`) como curva tonal sobre saída LDR. |
| **HDRI / Sky / IBL** | **`ProceduralSkyMaterial` no Hangar** | Softbox de estúdio procedural (sem `.hdr`/`.exr` em disco) alimentando `AMBIENT_SOURCE_SKY` (`0.72`) e `REFLECTION_SOURCE_SKY` — não constitui HDRI de alto alcance dinâmico real. |
| **Glow / Bloom** | **Desativado (Gate `H3` Rejeitado em A/B)** | O gate experimental **`H3` (Glow LDR com `glow_bloom = 0.0` em Compatibility 4.7.2) foi testado em A/B real e REJEITADO** (`hangar_glow = false` em todos os tiers: lavou o fundo escuro do `SubViewport` do Hangar para cinza-claro leitoso sem gerar glow útil nos emissivos). |
| **Fog / Névoa Volumétrica** | **Omitido de propósito** | `fog_enabled = false`; névoa volumétrica 3D real não é suportada no Compatibility nem no Mobile (exclusiva do Forward+). |
| **Iluminação** | **3 Pontos no Hangar + Relevo Direcional NW no Mapa** | Hangar: 2 `DirectionalLight3D` (Key `1.72` + Rim `1.12`, cores por Era) + 1 `OmniLight3D` frontal (`0.62`). Mapa (`balanced`+): luz direcional NW `light_dir = (-0.62, -0.58, 0.53)` sobre `world_normal.png` + water glint analítico. Mapa 3D: 1 `DirectionalLight3D` (História) / ambient color (Modo Livre). |
| **Sombras** | **Analíticas (Base) + Key Light `SHADOW_ORTHOGONAL` (`high`/`ultra`)** | `ContactShadowQuad` analítico no Hangar e `Sprite3D` deslocados por altitude no mapa 3D permanecem como fallback universal. O gate **`H1` (`SHADOW_ORTHOGONAL` na Key Light do Hangar, frustum 6.5 m) foi APROVADO em A/B real** (silhuetas limpas sem acne) e promovido para `high` e `ultra` (`hangar_key_shadow = true`; `false` em `ultra_light`/`eco`/`balanced`). |
| **Reflexos** | **Sky Procedural + Refração Screen-Space UI** | Metais e cabines com `clearcoat` no Hangar refletem o `ProceduralSkyMaterial` via `REFLECTION_SOURCE_SKY`. Painéis de UI refratam o fundo via `hint_screen_texture` em `liquid_glass.gdshader`. **SSR não existe no Compatibility e `ReflectionProbe` é omitido.** |
| **Anti-Aliasing** | **MSAA Escalonado + SDF + 2× SSAA** | `msaa_3d`: Desligado (`ultra_light`/`eco`/`balanced`), `2×` (`high`), `4×` (`ultra`). UI usa `StyleBoxFlat.anti_aliasing = true`, SDF `smoothstep` nas barras e sprites gerados em 2× SSAA. |

---

## 3. Governança Adaptativa de Desempenho (`PerformanceManager`)

O arquivo `core/performance_manager.gd` detecta automaticamente a memória RAM física (`OS.get_memory_info()["physical"]`), a string da GPU (`RenderingServer.get_video_adapter_name()`), núcleos de CPU e plataforma mobile, escolhendo um entre **5 perfis reais** (além do modo `auto`):

- **Regra de proteção de RAM:** `≤ 2800 MB` força `ultra_light` (evita encerramento pelo Android LMK em celulares de 2 GB); `≤ 4600 MB` escolhe `eco`; `≥ 6000 MB` + GPU forte permite `high`.

| Parâmetro Técnico | `ultra_light` | `eco` | `balanced` | `high` | `ultra` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `scaling_3d_scale` | `0.60` | `0.75` | `1.00` | `1.25` | `1.50` |
| `msaa_3d` | `0` (Off) | `0` (Off) | `0` (Off) | `1` (2×) | `2` (4×) |
| Shader Liquid Glass | `Lite` (Zero-Copy) | `Lite` (Zero-Copy) | `5-tap Kawase` | `9-tap Óptico` | `9-tap Óptico` |
| `glass_blur_radius` | `0.0` | `0.0` | `1.6` | `2.4` | `3.0` |
| `map_fx_quality` (OS-1/OS-2) | `0` (3 fetches) | `0` (3 fetches) | `1` (4 fetches excl.) | `2` (5 fetches + AO) | `2` (5 fetches + AO) |
| `hangar_key_shadow` (Gate H1) | `false` | `false` | `false` | `true` | `true` |
| `hangar_water_pbr` (Gate H4) | `false` | `false` | `true` | `true` | `true` |
| `hangar_ssao` / `hangar_glow` | `false` / `false` | `false` / `false` | `false` / `false` | `false` / `false` | `false` / `false` |
| `map_particles_cap` (OS-4 GPU) | `0` | `0` | `8` (sem partículas) | `18` (guerra) | `24` (guerra) |
| `map_color_grade_strength` (OS-5) | `0.0` | `0.0` | `0.35` | `0.55` | `0.55` |
| Micro-ruído zoom + Cáusticas mapa | `false` | `false` | `false` | `true` | `true` |
| Hangar PBR Multi-Mapa + Panorama IBL | `false` | `false` | `false` | `true` | `true` |
| Hangar Holofotes Volumétricos / GPU Dust | `0` / `0` | `0` / `0` | `0` / `0` | `1` / `12` | `2` / `16` |
| Hangar Emissive Halo / Planar (B1) | `false` / `false` | `false` / `false` | `false` / `false` | `true` / `false` | `true` / `true` |
| Sombras secundárias (mapa 3D) | `false` | `false` | `true` | `true` | `true` |
| Granulação (`grain_subtle.png`) | `false` | `false` | `true` | `true` | `true` |
| Animação da `TitleScreen` | Desligada | Desligada | Ativa | Ativa | Ativa |
| `mini_stretch_shrink` (3D Mapa) | `2` (-75% px) | `2` (-75% px) | `1` | `1` | `1` |
| Cap de FPS das miniaturas | `15 Hz` | `30 Hz` | `60 Hz` | `60 Hz` | `120 Hz` |
| Segmentos do pedestal 3D | `16` (clamp) | `16` | `32` | `48` | `48` |
| `Engine.max_fps` | `30` | `60` | `60` | `60` | `120` |
| Orçamento alvo de RAM | `145 MB` | `220 MB` | `300 MB` | `380 MB` | `420 MB` |

### Governador Dinâmico Anti-Travamento (Runtime)
Em `scenes/main.gd::_process()`, o `PerformanceManager` monitora:
1. **FPS sustentado:** média exponencial (EMA `alpha = 0.12`) acima de `22.0 ms/frame` (`< ~45 FPS`) mantida por `2.5 s` reduz automaticamente 1 degrau de qualidade.
2. **Detector de engasgos (*hitches*):** quadros `≥ 140 ms` somam `+1` hitch (`≥ 450 ms` somam `+2`); trocas de aba `≥ 220 ms` somam `+1` (`≥ 500 ms` somam `+2`). Ao acumular `3` hitches (com decaimento de `1` a cada `8 s`), o jogo reduz imediatamente 1 perfil gráfico sem precisar reiniciar.

---

## 4. Renderização dos Mapas (Modo História 2.5D e Modo Livre 40 Nações)

### 4.1. Pipeline Offline de Texturas e Malhas Binárias (`tools/`)
Antes mesmo do jogo abrir, scripts em `tools/` convertem dados geográficos reais (**Natural Earth 1:50m GeoJSON**, projeção equiretangular `lon ∈ [-180°, 180°]`, `lat ∈ [-60°, 83°]`) em ativos ultra-otimizados:

- **`world_base.png`** (`tools/generate_map_textures.py`): oceano com gradiente de latitude (`RGB 14..19, 21..28, 31..38`), grade náutica a cada `15°`, duas faixas de batimetria costeira (`±7 px` e `±3 px`) e **relevo direcional pré-assado** nos continentes (`+8` superior-esquerdo, `−6` inferior-direito e microvariação `±4` por território).
- **`world_borders.png`**: costas com anti-aliasing de `2 px` (`RGBA 224,234,244,230`) e fronteiras internacionais (`RGBA 184,200,216,185`).
- **Pré-assamento de bordas internas (`tools/bake_id_map_edges.gd` e `tools/generate_free_mode_map.mjs`):** o canal **Azul (`B = 255`)** das texturas `world_id_map.png` e `free_mode_id_map.png` guarda a borda interna de `2 px` de cada país. Isso reduziu o custo do shader de mapa de **7 buscas de textura para apenas 3 buscas por pixel**.
- **Hitgrids Binárias e Máscara Oceânica:**
  - `world_hitgrid.bin` e `free_mode_hitgrid.bin`: matrizes `512 × 256` = **`128 KB`** em CPU (substituindo uma imagem RGBA de `8.4 MB` em RAM — economia de **98%**).
  - `free_mode_ocean_mask.bin`: matriz `256 × 128` = **`32 KB`** usada tanto pelo A\* naval quanto pelo Teatro de Guerra da `TitleScreen`, com estreitos reais abertos manualmente (Gibraltar, Sicília, Estreitos Dinamarqueses, Bósforo/Dardanelos, Suez/Mar Vermelho/Bab el-Mandeb, Ormuz, Estreito da Coreia, Flórida/Yucatán e Luzon/Karimata).

### 4.2. Shaders Cartográficos (`map_cartographic.gdshader` e `free_mode_cartographic.gdshader`)
Ambos são `shader_type canvas_item` aplicados diretamente ao `Sprite2D` (`2048×1024` lógicos) do mapa:

1. **Decodificação do País:**
   - **Modo História (9 nações):** `id.g > 0.5`, índice `idx = floor((id.r * 255.0 + 14.0) / 28.0)` (`1..9`), máscara de guerra em bitmask inteiro `conflict_mask & (1 << cid)`.
   - **Modo Livre (40 nações):** `id.g > 0.5`, índice `idx = floor((id.r * 255.0 + 3.0) / 6.0)` (`1..40`), estado de guerra em vetor `float country_war[41]` (pois 40 excede 31 bits de um `int` GLES3).
2. **Preservação do Relevo sob a Cor do Bloco/Dono:**
   - Extrai luminância do relevo pré-assado: `lum = dot(base.rgb, vec3(0.299, 0.587, 0.114))`.
   - Modula a cor do país: `shaded = owner_col * (0.80 + lum * 1.35)` (História) ou `owner_col * (0.78 + lum * 1.32)` (Modo Livre), mesclando em `76%–78%` com o relevo base.
3. **Destaque Sem Poluição Visual:**
   - **Borda interna (`id.b > 0.5`):** país selecionado destaca apenas o contorno interno com `accent_color` (`90%–94%`), mantendo a cor original intacta no preenchimento.
   - **Pulso de conflito:** `pulse = 0.5 + 0.5 * sin(pulse_phase * 3.5)` ilumina bordas em guerra (`68%–94%` vermelho) com pulso suave no interior (`10%–20%`).
   - **Oceano e Fronteiras:** oceano tingido pela Era (`mix 0.36–0.38`) e linhas de fronteira compostas via `border_sample.a * 0.76`.

### 4.3. Sincronização 2D ↔ 3D sem Lag e Miniaturas (`UnitMiniatures3D` e `FreeModeLivingMap3D`)
- A câmera 2D (`CartographicCamera2D`) aplica arrasto 1:1 com suavização exponencial (`1 - exp(-18 * dt)`) e dispara `camera_updated` logo após `force_update_scroll()`.
- A câmera 3D do `SubViewport` transparente sobreposto usa **`PROJECTION_ORTHOGONAL`**, `KEEP_HEIGHT`, orientação nadir exata `(-90°, 0°, 0°)` a `y = 14.0`, escala `PX_TO_3D = 0.01` (`20.48 × 10.24` unidades) e tamanho ortogonal analítico `size = (viewport_h / cam_zoom) * 0.01`. Resultado: **travamento sub-pixel perfeito com zero frames de atraso** entre mapa 2D e unidades 3D.
- **Unidades e Rotas:**
  - Sprites top-down (`Sprite3D`, `axis = AXIS_Y`, `shaded = false`) voltados ao Norte (`-Z`), tingidos dinamicamente por cor do país/bloco.
  - Rotas aéreas, diplomáticas, marítimas e corredores de guerra são construídos com `SurfaceTool` usando fitas poligonais planas (**`PRIMITIVE_TRIANGLES` / `PRIMITIVE_TRIANGLE_STRIP`**, `SHADING_MODE_UNSHADED`, `CULL_DISABLED`) — evitando `PRIMITIVE_LINE_STRIP` de 1 px que cintila em GPUs OpenGL ES móveis.
  - No Modo Livre, `FreeModeLivingMap3D` impõe permanentemente `_living_vpc.stretch_shrink = 2` (**−75% de pixels renderizados**) e usa A\* 8-direcional com wrap-around no Pacífico (`±180°`), penalidade costeira (`0.65` / `0.18`) e suavização segura na água.
- **Tags Screen-Space (`CanvasLayer 4`):** pílulas de nome de país e conflito ficam em camada estritamente acima do 3D com resolvedor vertical anti-colisão de 6 passadas.

---

## 5. Hangar 3D e Renderização Procedural PBR (`VehicleHangar3D`)

Localizado em `scenes/workshop/vehicle_hangar_3d.gd` e embutido na aba **Oficina** (`300 px` de altura com desambiguação de gesto horizontal = girar 360° vs. vertical = rolar página):

### 5.1. Câmera, Ambiente, ACES HDR e Sky IBL
- **Câmera:** `Camera3D` perspectiva com **`fov = 33.0°`** (lente telefoto de estúdio, evitando distorção de perspectiva nas pontas dos veículos), distância orbital `3.65`, foco em `(0, 0.30, 0)`, inclinação limitada a `[0.22, 0.62]` rad, rotação automática em `0.34 rad/s` após `1.5 s` de inatividade e inércia amortecida (`dt * 5.2`).
- **Tonemapping ACES:** `Environment.tonemap_mode = TONE_MAPPER_ACES`, `tonemap_exposure = 1.12`, `tonemap_white = 4.5`.
- **Softbox Procedural (`ProceduralSkyMaterial`):**
  - Céu superior `#E4EEF8`, horizonte `#62778F` (`sky_curve = 0.26`), solo `#131B26` → `#314255` (`ground_curve = 0.18`).
  - `ambient_light_source = AMBIENT_SOURCE_SKY` (`sky_contribution = 0.72`, `ambient_light_color = #C8D8E8`, `energy = 0.66`).
  - `reflected_light_source = REFLECTION_SOURCE_SKY` — fornece reflexos metálicos e de cabine com custo próximo de zero na GPU.

### 5.2. Iluminação de Estúdio em 3 Pontos (Dinâmica por Era)
Todas as luzes operam com `shadow_enabled = false`:
1. **Key Light (`DirectionalLight3D`):** rotação `(-42°, 36°, 0°)`, `energy = 1.72`, cor derivada de `(era_pal["light_color"]).lerp(WHITE, 0.42)`.
2. **Rim Light (`DirectionalLight3D`):** rotação `(-20°, -144°, 0°)`, `energy = 1.12`, cor derivada de `(era_pal["accent_secondary"]).lerp(#A8ECFF, 0.40)` — recorta a silhueta metálica do veículo contra o fundo escuro.
3. **Fill Light (`OmniLight3D`):** posição `(-2.4, 1.45, 2.5)`, `omni_range = 10.0`, `energy = 0.62`, cor `#E2EEF8` — suaviza as áreas escuras voltadas à câmera.

### 5.3. Motor de Geometria Procedural, Normal Map, Vertex AO e Materiais PBR
Os **144 módulos** (48 Tanque + 48 Avião + 48 Navio) são montados em tempo real via `SurfaceTool` com primitivas sólidas estanques (*lofts* multi-seção incluindo perfis aerofólio de 6 pontos, caixas chanfradas, troncos de cone e canopis em bolha):

- **Verificação automática de orientação CW (`_emit_tri_oriented`):** testa o produto escalar da normal de cada triângulo contra o centroide da seção e inverte índices automaticamente — garantindo 100% de malhas fechadas sem faces invertidas.
- **Normais híbridas:** suaves (radiais) em fuselagens, canhões, rodas, canopis e submarinos; facetadas (duras) em blindagens inclinadas, torres e caças furtivos.
- **UVs Triplanares (`_box_uv`, escala `1.4`):** projeção pelo eixo dominante para aplicar o micro-normal acetinado sem costuras.
- **Batching de Draw Calls:** toda a geometria estática é fundida por chave de material em no máximo **10 `MeshInstance3D`** (mais pivôs animados de hélice a `20 rad/s` e radar naval a `2.4 rad/s`).
- **Vertex AO Pré-Assado (`_push_vertex`):**
  ```text
  up_ao     = clamp(0.84 + norm.y * 0.14, 0.68, 1.04)
  height_ao = clamp(0.76 + clamp(p.y, 0.0, 0.85) * 0.30, 0.76, 1.02)
  ao        = clamp(up_ao * height_ao, 0.62, 1.04)
  ```
- **Micro-Normal Procedural (`_shared_satin_normal_tex`):** `128×128` RGB8 gerado uma vez via hash XOR (`nx ∈ [0.35, 0.65]`, `ny ∈ [0.40, 0.60]`, `nz = 0.985`, `< 50 KB` VRAM).

| Material PBR | `roughness` | `metallic` | `metallic_specular` | `normal_scale` | Recursos Especiais |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `hull` (Tanque/Navio · Avião) | `0.40` · `0.32` | `0.34` · `0.56` | `0.70` | `0.14` | `vertex_color_use_as_albedo = true` |
| `armor` | `0.28` | `0.52` | `0.70` | `0.16` | `vertex_color_use_as_albedo = true` |
| `dark` (esteiras/entradas) | `0.64` | `0.24` | `0.70` | `0.10` | `vertex_color_use_as_albedo = true` |
| `steel` (canhões/aros) | `0.18` | `0.88` | `0.70` | `0.12` | `vertex_color_use_as_albedo = true` |
| `deck` (convés) | `0.56` | `0.24` | `0.70` | `0.08` | `vertex_color_use_as_albedo = true` |
| `glass` (canopi/ponte) | `0.08` | `0.40` | `0.94` | `0.0` | **`clearcoat = 0.88`, `clearcoat_roughness = 0.06`** |
| `antifoul` (quilha naval) | `0.46` | `0.22` | `0.70` | `0.0` | `vertex_color_use_as_albedo = true` |
| `emissive` / `amber_glow` | `0.25` | `0.0` | padrão | `0.0` | **`emission_energy_multiplier = 1.45`** |

### 5.4. Shaders Espaciais Inline do Hangar
1. **Sombra de Contato Analítica (`ContactShadowQuad`):** `PlaneMesh 2.45×2.45` (`unshaded`, `depth_draw_never`) com queda radial elíptica `ALPHA = (1.0 - smoothstep(0.18, 1.0, d)) * shadow_opacity`, calibrada dinamicamente para Tanque (`0.60`), Avião (`0.34`) e Navio (`0.42`).
2. **Tanque Naval Animado (`NavalWaterBasin`):** visível apenas para navios (`specular_schlick_ggx`), combina ondas concêntricas (`sin(r * 22 - TIME * 2.2)`) com ondulação diagonal (`sin(x*14 + y*12 + TIME*1.4)`), modulando `ALBEDO`, `ROUGHNESS = 0.14 + wave * 0.06`, `METALLIC = 0.26` e `SPECULAR = 0.74`.

---

## 6. Shaders de Interface: Liquid / Crystal Glass e Barras SDF

### 6.1. `liquid_glass.gdshader` vs. `liquid_glass_lite.gdshader`
Gerenciados por `scenes/theme/holloway_theme.gd` com cache por `"%d_%s" % [era, variant]` em **5 variantes ópticas**:

| Variante | Onde é Usada | `tint.a` | `sheen.a` | `refraction` | `frost_mix` |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `"crystal"` | Cartões verticais da `TitleScreen` (com borda especular externa 2px/1px) | `0.56` | `0.26` | `0.0075` | `0.56` |
| `"pill"` | Barra de recursos e barra lateral de forças | `0.68` | `0.18` | `0.0060` | `0.66` |
| `"chrome"` | `TopHud`, `BottomNav`, gaveta do Mapa | `0.76` | `0.16` | `0.0050` | `0.72` |
| `"backdrop"` | Fundos de Gabinete, País e Oficina | `0.78` | `0.08` | `0.0025` | `0.76` |
| `"modal"` | Crises, Conselheiro, Configurações, Relatórios | `0.86` | `0.15` | `0.0040` | `0.82` |

- **Modo Completo (`liquid_glass.gdshader`):** lê `hint_screen_texture` via um único `BackBufferCopy` compartilhado, aplica refração radial + micro-ondulação (`refraction_strength`), executa desfoque **Kawase 5-tap** (`balanced`) ou **9-tap óptico** (`high`/`ultra`), preserva o drop-shadow externo (`base_px.a < 0.45`) e soma **brilho especular superior exponencial**, **menisco óptico de `3.5 px`** e **cáustica sutil**.
- **Modo Zero-Copy (`liquid_glass_lite.gdshader`):** ativado em `ultra_light` e `eco` — **zero `hint_screen_texture`, zero `BackBufferCopy` e zero `glGenerateMipmap`**, evitando *tile-flush* em GPUs móveis TBDR (Mali/Adreno/PowerVR) enquanto reproduz analiticamente profundidade vítrea, menisco de `3.5 px` e cáustica.

### 6.2. `gradient_capsule.gdshader` e `TitleScreen` 2D
- **`gradient_capsule.gdshader`:** cápsula vetorial por SDF 2D (`smoothstep(-0.85, 0.85, dist)`), brilho superior interno (`0.13`), glow na ponta do preenchimento (`0.16`) e marcador luminoso opcional de meta/limiar, amostrado de uma `GradientTexture2D` `128×4`.
- **Teatro de Guerra 2D (`title_screen.gd`):** canvas panorâmico `4800×2400` com movimento senoidal suave e `WarTheaterCanvas._draw()` renderizando até `8` mísseis balísticos simultâneos em parábolas (`_eval_parabola`), retículas de travamento e ondas de choque concêntricas — 100% em terra firme.
- **Overlays:** `grain_subtle.png` (`128×128`, opacidade `1.5%–3.5%`, desligado em `ultra_light`/`eco`) e `map_vignette.png` (`256×256` assimétrica, `alpha = 0.62`).

---

## 7. Gestão de VRAM, Dormência de GPU e Pré-Aquecimento

1. **Gating Estrito de `SubViewport`s (`scenes/main.gd` e `free_mode_shell.gd`):**
   - Mantém **no máximo 2 `SubViewport`s ativos simultaneamente** (Mapa + Miniaturas 3D, ou apenas o Hangar 3D na Oficina).
   - `FreeModeShell` é instanciado sob demanda e liberado ao sair, poupando mais de `50%` da VRAM no Modo História.
2. **Dormência Inteligente no Mapa (`main.gd`):**
   - Quando o relógio está pausado, a câmera parada e não há voos/flashpoints ativos, após `1.2–1.6 s` o `_subviewport` entra em `UPDATE_DISABLED` e ativa `OS.low_processor_usage_mode = true` nos perfis leves (reduzindo o uso de GPU em repouso para `~5%`).
3. **Warmup de Shaders Fora da Tela (`_warmup_shaders_once`):**
   - Em perfis `balanced`+, pré-compila `liquid_glass_lite`, `liquid_glass` e `map_cartographic` em quads `4×4` fora da tela (`-64, -64`) por 2 frames durante a `TitleScreen`, eliminando engasgos ao entrar pela primeira vez na partida.
4. **Cache Centralizado (`core/resource_cache.gd`):**
   - Reutiliza texturas, fontes e shaders em dicionários estáticos, evitando alocações repetidas durante reconstruções de UI.

---

## 8. Diagnóstico e Oportunidades Futuras de Evolução Gráfica

A arquitetura atual é **extremamente coerente para mobile GLES3**: entrega estética premium (*Crystal/Liquid Glass* + Hangar PBR ACES + Mapa Vivo 3D) cabendo em `145–420 MB` de RAM. Caso no futuro se deseje expandir ainda mais o visual exclusivamente nos perfis `high`/`ultra` (ou versão PC/tablet):

1. **Normal Map Procedural na Água do Hangar:** derivar `NORMAL` analiticamente das duas ondas em `NavalWaterBasin` para reflexos especulares quebrados ainda mais realistas na água dos navios.
2. **Sombra Direcional Opcional no Hangar (`ultra`):** ativar `shadow_enabled = true` apenas na Key Light do Hangar no perfil `ultra` (mantendo o quad analítico nos demais perfis) para auto-sombreamento entre torre e chassi.
3. **Shader de Relevo Dinâmico no Mapa (`high`/`ultra`):** adicionar uma camada opcional de micro-iluminação especular no oceano e relevo direcional sutil sincronizado com a cor da Era sem ultrapassar 4 fetches/pixel.
