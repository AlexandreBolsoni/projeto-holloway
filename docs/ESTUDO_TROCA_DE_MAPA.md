# Estudo: melhorar ou trocar o mapa

Estado em 29/12/2026: **estudo.** Nada daqui foi aplicado ao jogo, e nenhum arquivo novo foi baixado. As melhorias já feitas estão em [ESTUDO_QUALIDADE_DO_MAPA.md](ESTUDO_QUALIDADE_DO_MAPA.md).

## Resposta curta

Vale trocar os **dados** do mapa, não o **sistema** que o desenha. A melhor fonte é a **Natural Earth**: domínio público, uso comercial liberado e a mesma origem das fronteiras de hoje. Google Maps não serve, e a foto de satélite da NASA fica como segunda opção.

## O que ainda limita a qualidade

No zoom máximo, cada pixel da tela mostra 1,7 km. Comparando com isso:

| Camada | Hoje | No zoom máximo |
| :--- | :--- | :--- |
| Fronteiras e contornos | Linhas calculadas na hora | Nítidas, mas o litoral tem poucos recortes |
| Relevo, nível alto | Dado de 3,7 km por ponto | Um ponto a cada 2 ou 3 pixels: bom |
| Cor do terreno | Manchas desenhadas à mão, 20 km por ponto | **O ponto mais fraco** |
| Rios e lagos | Rios não existem | **O que mais faz falta** |

Por isso, só trocar o relevo por um mais fino daria pouco ganho. Rios, lagos, litoral e cor real mudam mais.

## Fontes comparadas

| Fonte | O que traz | Pode usar? | Conclusão |
| :--- | :--- | :--- | :--- |
| Natural Earth, linhas 1:10m | Rios (1,98 MB), lagos (2,24 MB), litoral (2,93 MB), terra (3,12 MB) | Domínio público; uso comercial e sem crédito obrigatório | **Usar** |
| Natural Earth II, imagem | Cor idealizada do terreno, 21.600×10.800 (118,92 MB, só para gerar as imagens do jogo) | Igual à anterior | **Usar** |
| ETOPO 2022 (NOAA) | Altitude e fundo do mar, 1,9 km por ponto ou mais fino | Catálogo do governo dos EUA indica CC0; pede citação | Usar na última etapa |
| Blue Marble (NASA) | Foto de satélite, 21.600×10.800 | Em geral sem direito autoral nos EUA, mas a regra de uso comercial fala em uso editorial e não promocional | Segunda opção: confirmar antes de vender o jogo |
| OpenStreetMap | Ruas e detalhes de cidade | Licença ODbL: crédito obrigatório e regras para dados derivados | Não: detalhe que o jogo não usa |
| Google Maps | Mapa pronto | Os termos proíbem guardar o conteúdo, salvo exceções, e baixar os quadros em massa | Não: o jogo é 100% offline |
| Mapbox | Mapa pronto | Licença revogável; as regras offline não foram verificadas | Não: cria dependência de serviço |

## Como caber no celular

Uma imagem do mundo com 21.600×8.580 pontos ocuparia 124 MB de memória de vídeo. É demais para celulares de 2 a 4 GB.

A saída é cortar o mapa em **ladrilhos** de 512×512 e carregar só os que estão na tela, como fazem os aplicativos de mapa, mas com tudo dentro do jogo.

Medi com o relevo atual, em 64 ladrilhos:

- **No aplicativo:** 18 a 31 MB para uma camada do mundo inteiro. O APK atual tem 76 MB.
- **Para abrir cada ladrilho:** 2 a 3 ms no computador. No celular será mais, então precisa ser feito em segundo plano.
- **Na memória:** no máximo 15 ladrilhos ao mesmo tempo, cerca de 12 MB por camada colorida.

## Mostrar o terreno de perto

Hoje a cor do país cobre 80% do terreno. Mesmo uma imagem excelente ficaria escondida. A ideia é: de longe, países pintados; de perto, terreno à mostra e a cor do país concentrada na borda.

![Teste com as cores atuais](imagens/mapa_proposta_terreno.png)

O teste usa as cores aproximadas de hoje e fica lavado. Isso mostra que **a ideia só compensa junto com a cor real do terreno**.

## Etapas recomendadas

| Etapa | O que muda | Baixar | Peso no jogo |
| :--- | :--- | :--- | :--- |
| 1 | Rios, lagos e litoral mais recortado | Cerca de 10 MB, mais as fronteiras 1:10m (tamanho a conferir) | Pequeno para rios e lagos; o litoral pede uma imagem maior, só no nível ultra |
| 2 | Cor real do terreno, e terreno à mostra de perto | 118,92 MB | Pequeno, se a cor ficar em 4096×2048 |
| 3 | Ladrilhos e altitude nova | ETOPO 2022 (tamanho não informado na página) | 20 a 60 MB, estimado para duas camadas |

**Recomendação:** fazer a 1 e a 2 e olhar o resultado no celular. A 3 é a mais trabalhosa e só vale se ainda faltar nitidez.

## O que não verifiquei

- Nenhuma imagem nova foi testada no jogo; o visual da etapa 2 só será conhecido depois de baixar.
- A leitura das licenças é minha, não é parecer jurídico.
- Nada foi medido em celular.

## Fontes

- [Natural Earth: termos de uso](https://www.naturalearthdata.com/about/terms-of-use/)
- [Natural Earth: linhas 1:10m](https://www.naturalearthdata.com/downloads/10m-physical-vectors/)
- [Natural Earth II](https://www.naturalearthdata.com/downloads/10m-natural-earth-2/)
- [NOAA: ETOPO 2022](https://www.ncei.noaa.gov/products/etopo-global-relief-model) e [ficha no Data.gov](https://catalog.data.gov/dataset/etopo-2022-15-arc-second-global-relief-model)
- [NASA: Blue Marble](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/base-topography-bathymetry) e [regras de uso de imagens](https://www.nasa.gov/nasa-brand-center/images-and-media/)
- [Termos do Google Maps Platform](https://cloud.google.com/maps-platform/terms)
- [Termos da Mapbox](https://www.mapbox.com/legal/tos)
- [OpenStreetMap: licença](https://www.openstreetmap.org/copyright)
