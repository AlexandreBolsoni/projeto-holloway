# Estudo: qualidade gráfica do mapa

Estado: **as partes 1 e 2 já estão no jogo, nos dois modos. A parte 3 é proposta.** Nada foi testado em celular ainda; as medições são de um computador com RTX 3050.

![Modo História, antes e depois](imagens/mapa_antes_depois_historia.png)

![Modo Livre, antes e depois](imagens/mapa_antes_depois_livre.png)

## De onde vinha o quadriculado

O jogo desenhava os países a partir de uma imagem de 2048×1024 em que cada ponto diz de quem é o território. No zoom máximo, cada ponto virava um quadrado de 8 a 11 pixels na tela. O contorno do jogador era pintado nessa mesma imagem, por isso saía em blocos.

Aumentar a imagem só adiaria o problema: com o dobro do tamanho, os quadrados teriam a metade do lado e quatro vezes a memória.

## Parte 1: o que já foi feito

**Bordas lisas em qualquer zoom.** Em vez de guardar só o dono de cada ponto, a imagem nova guarda também a distância até a fronteira mais próxima. O aparelho calcula a linha na hora, na resolução da tela. As linhas agora têm espessura em pixels de tela: não engrossam nem somem com o zoom.

**Contorno do jogador, da seleção e da guerra.** Traço cheio e limpo na borda, com um brilho curto para dentro do país.

**Relevo com o dobro da definição.** Refeito a partir dos mesmos dados reais de altitude, em 4096×2048. Cordilheiras aparecem como cordilheiras, não como manchas.

**Grão mais fino.** A textura que evita o aspecto liso de perto estava grande demais e parecia sujeira.

### Quanto custa

| | Antes | Agora |
| :--- | :--- | :--- |
| Desenho do mapa por quadro, nível leve, com zoom | 0,10 ms | 0,14 ms |
| Desenho do mapa por quadro, nível alto, com zoom | 0,16 ms | 0,20 ms |
| Memória de vídeo do relevo, níveis médio e alto | 2,8 MB | 11,2 MB |
| Memória de vídeo do relevo e materiais, níveis leves | carregava sem usar | não carrega |
| Tamanho do aplicativo | | cerca de 9 MB a mais (estimado pelos arquivos) |

### Como refazer as imagens

```powershell
node tools/bake_region_field.mjs free
node tools/bake_region_field.mjs story
```

É preciso rodar de novo se a lista de países ou as fronteiras mudarem.

## Parte 2: nitidez no zoom máximo (já feita)

![Zoom máximo, antes e depois](imagens/mapa_zoom_antes_depois.png)

- **Relevo com o dobro da definição de novo.** Nos níveis alto e ultra ele agora equivale a 8192×4096, perto do limite do dado de altitude. São duas imagens de 4096×4096, porque alguns celulares não abrem uma maior que isso.
- **Relevo nos celulares fracos.** Antes o nível leve mostrava os países em cor lisa; agora mostra as montanhas.
- **Fundo do mar.** Fossas, montanhas e taludes aparecem, e a profundidade usa 4096×2048.
- **Cor do terreno.** Deserto, floresta, tundra e neve tingem de leve cada país. As manchas são aproximadas, não são dado geográfico.
- **Detalhe de perto** só em terreno acidentado. O grão uniforme que parecia sujeira saiu da planície.

| | Antes | Agora |
| :--- | :--- | :--- |
| Desenho por quadro, zoom máximo, nível alto | 0,20 ms | 0,41 ms |
| Desenho por quadro, zoom máximo, nível leve | 0,14 ms | 0,18 ms |
| Imagens de terreno na memória de vídeo, alto e ultra | 16,8 MB | 30,8 MB |
| Imagens de terreno na memória de vídeo, médio | 16,8 MB | 14,0 MB |
| Imagens de terreno na memória de vídeo, leve | 2,8 MB | 8,4 MB |

Os tempos são de uma RTX 3050. O aplicativo cresce cerca de 20 MB (soma dos arquivos, sem contar a compressão do pacote).

Para refazer as imagens: `node tools/bake_terrain_detail.mjs <ETOPO2v2c_i2_LSB.bin>` (cerca de 1 minuto).

## Parte 3: próximos passos possíveis

Em ordem de ganho visual pelo custo. Os custos são estimativas.

| Passo | O que muda na tela | Custo |
| :--- | :--- | :--- |
| 1. Litoral mais detalhado | Mais recortes e ilhas pequenas no zoom máximo. Testado: o ganho existe, mas é pequeno | Alto: 32 MB em vez de 8 MB, só no nível ultra |
| 2. Rios e lagos grandes | Amazonas, Nilo, Danúbio, Grandes Lagos | Baixo a médio: linhas no mesmo sistema das fronteiras |
| 3. Sombra de nuvens | Manchas suaves passando sobre o mapa, sem cobrir informação | Baixo, só nos níveis médio e alto |

**Recomendação:** fazer os rios e lagos. Precisa baixar um arquivo do Natural Earth, de domínio público.

**O que não recomendo:** céu em HDRI, reflexos e luz volumétrica no mapa. A câmera olha quase de cima, então mal apareceriam, e pesam nos celulares de 2 a 4 GB. Cabem melhor no hangar da oficina.

## Limites conhecidos

- O dado de altitude tem emendas de levantamento. A mais visível é uma linha reta fraca na planície da Bolívia, no zoom máximo.
- No zoom máximo, ilhas minúsculas aparecem só como um contorno claro.
- O toque no mapa continua usando a imagem antiga; na beira de uma fronteira pode haver diferença de cerca de um ponto do mapa entre o desenho e o toque.
- Falta testar em celular de verdade, principalmente nos de 2 a 4 GB.
