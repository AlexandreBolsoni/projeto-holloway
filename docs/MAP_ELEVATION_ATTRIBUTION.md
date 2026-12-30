# Atribuição e Especificação dos Dados de Elevação e Batimetria (`world_relief*.png` & `world_depth.png`)

## 1. Fonte de Dados Numéricos (DEM)
- **Dataset:** **NOAA NCEI ETOPO2v2c** (*2-Minute Gridded Global Relief Data — Cell-Centered*, versão 2006)
- **URL oficial de origem:** `https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2/ETOPO2v2-2006/ETOPO2v2c/raw_binary/ETOPO2v2c_i2_LSB.zip`
- **Resolução nativa:** `10.800 × 5.400` células (`2 arc-minutes` ≈ `3,7 km` no equador), inteiro com sinal 16-bit (`Int16` little-endian) em **metros inteiros reais** (topografia terrestre positiva e batimetria oceânica negativa).
- **Licença / Termos de Uso:** Obra do Governo Federal dos Estados Unidos (**Domínio Público / NOAA National Centers for Environmental Information**), com atribuição explícita:
  > *National Geophysical Data Center / NESDIS / NOAA / U.S. Department of Commerce (2006). 2-minute Gridded Global Relief Data (ETOPO2v2). NOAA National Centers for Environmental Information.*
- **Separação de papéis:** `tools/ne_50m_admin_0_countries.geojson` (Natural Earth 1:50m, Domínio Público CC0) é usado exclusivamente para contornos políticos/fronteiras; 100% das altitudes e profundidades vêm do DEM numérico ETOPO2v2c (jamais de imagens pré-iluminadas de *shaded relief*).

## 2. Projeção, Recorte e Reamostragem Offline
- **Projeção alvo:** Equiretangular `2048 × 1024`, cobertura `lon ∈ [-180°, +180°]` e `lat ∈ [-60°, +83°]` (`UV.y = 0` em `+83° N`, `UV.y = 1` em `-60° S`), 100% alinhada à grade de `world_base.png`, `world_id_map.png` e `free_mode_id_map.png`.
- **Reamostragem:** interpolação cúbica do DEM para `8192 × 4096`; as versões de `4096 × 2048` são a média de cada bloco de 2×2.

## 3. Relevo (`world_relief.png`, `world_relief_w.png`, `world_relief_e.png`)
- Gerado por `tools/bake_terrain_detail.mjs` e guardado já iluminado, em um canal só: `0,5` é plano, acima é encosta clara, abaixo é sombra ou vale.
- Inclinação física em metros, com compensação de `cos(latitude)` limitada a `75°`, medida em três escalas (detalhe, serras e cordilheiras), com uma luz principal a noroeste e uma de apoio.
- Inclinações muito pequenas são atenuadas: nelas o DEM mostra degraus e emendas, não terreno.
- A terra e o fundo do mar são calculados separados e unidos no litoral de `world_region_field.png`.

## 4. Profundidade (`world_depth.png`)
- `raiz(profundidade / 6000 m)`, de 0 no litoral a 1 em 6000 m ou mais.

## 5. Cor do terreno (`world_base_neutral.png`)
- Sem luz embutida. A altitude vem do DEM; desertos e florestas são manchas aproximadas desenhadas no próprio gerador.

## 6. Imagens antigas
- `world_normal.png` e `world_material.png` (`tools/generate_map_relief_and_material.mjs`) não são mais usadas pelo jogo e ficam fora do aplicativo. Aquele gerador também grava `world_base_neutral.png`: se for rodado, rode depois o `bake_terrain_detail.mjs`.
