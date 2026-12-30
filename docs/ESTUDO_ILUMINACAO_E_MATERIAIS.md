# Estudo: luz, materiais e atmosfera

Dezembro de 2026. O que foi pedido, o que já existia, o que entrou no jogo e o que o celular não permite.

![Hangar antes e depois](imagens/luz_hangar_antes_depois.png)

*As três primeiras linhas são do nível ultra; a última é do nível médio.*

## Conclusão

Boa parte dos efeitos já existia, mas quase nada chegava aos veículos: eles usavam uma pintura lisa, sem relevo, sem variação de brilho e sem reflexo do ambiente. O ganho maior veio de dar um material de verdade ao veículo e ao hangar, e de iluminar os dois com um HDRI próprio de cada era.

## Item por item

| Pedido | Antes | Agora |
| --- | --- | --- |
| Ruído procedural | No relevo do mapa | Também gera a textura dos veículos e as nuvens |
| Mapa de normais | Só na plataforma do hangar | Veículos, hangar, piso e água |
| Mapa de rugosidade | Só na plataforma | Veículos e hangar: riscos, lascas até o metal, poeira nas esteiras, piso polido por partes |
| Oclusão de ambiente | Calculada nos modelos; sombra de contato igual para todo tanque | Mantida nos modelos; a sombra de contato mede cada projeto e segue o tamanho dele |
| HDRI | Imagem comum de 512×256, sem alcance de luz real | Três HDRIs, um por era, gerados do próprio hangar do jogo |
| Céu | Painel de cor lisa atrás da porta | Céu com nuvens: fim de tarde, dia claro e entardecer |
| Sombras suaves | Filtro padrão | Filtro médio no alto e máximo no ultra |
| Reflexos | Navio refletido em degraus na água | Imagem do reflexo maior e sem degraus; no ultra o piso também reflete o veículo |
| Dispersão de luz | Névoa nos polos do mapa | Mais o ar claro na pista e a luz que atravessa a beirada das nuvens |
| Partículas | Poeira e faíscas de solda | Mantidas; no mapa, ficaram só fumaça e faísca de guerra |
| Luz volumétrica | Dois feixes de refletor | Mais os raios de luz que entram pela porta |
| Correção de cores | Brilho, contraste e saturação | Curva de cor por era: quente, neutra e fria |

## Mapa

![Mapa antes e depois](imagens/luz_mapa_antes_depois.png)

As 14 manchas de nuvem foram trocadas por uma camada contínua, com sombra no chão e luz vinda do noroeste. Três cuidados para não poluir:

- somem ao aproximar: começam a sumir no zoom 2,4 e não existem mais no 5,5;
- são mais finas sobre a terra que sobre o mar;
- ficam por baixo das fronteiras, da seleção, das frentes de guerra, das bases e das tropas.

## O que entra em cada nível gráfico

| | Ultraleve e eco | Médio | Alto | Ultra |
| --- | --- | --- | --- | --- |
| Material dos veículos | Pintura lisa | Detalhado, uma projeção | Detalhado, três projeções | Igual ao alto |
| HDRI, sombra em tempo real e raios de luz | Não | Não | Sim | Sim |
| Curva de cor e ar claro na pista | Não | Sim | Sim | Sim |
| Reflexo do veículo na água e no piso | Não | Não | Não | Sim |
| Nuvens no mapa | Não | Sim | Sim | Sim |
| Céu na porta e sombra de contato medida | Sim | Sim | Sim | Sim |

## Peso

Tempo da placa de vídeo para desenhar o hangar em um computador, em milésimos de segundo:

| Nível | Antes | Agora |
| --- | --- | --- |
| Eco | 0,20 | 0,20 |
| Médio | 0,25 | 0,30 a 0,55 |
| Alto | 0,64 | 0,83 |
| Ultra | 0,98 | 1,27 |

No mapa a diferença ficou dentro da variação normal entre uma medida e outra. As imagens novas somam cerca de 2,5 MB. **Nada disso foi medido em um celular.** O nível médio é o que mais merece teste, porque foi o que mais cresceu em proporção.

## O que o celular não permite

O jogo usa o modo de compatibilidade do Godot, que roda em aparelhos de 2 a 4 GB. Ele não tem três recursos, e cada um ganhou um substituto:

| Recurso | Substituto |
| --- | --- |
| Névoa volumétrica | Planos de luz com faixas de poeira em movimento |
| Reflexo de tudo que está na tela | HDRI, mais um espelho só para o veículo no ultra |
| Luz atravessando materiais | Beirada das nuvens mais clara e quente |

A oclusão de ambiente e o brilho em tempo real continuam desligados: um teste anterior mostrou fundo acinzentado e pouco ganho.

## Como refazer as imagens

Tudo é gerado por código do projeto. Nada foi baixado, então não há licença de terceiros.

| Imagem | Comando |
| --- | --- |
| `assets/hangar/surface_detail.png` | `node tools/bake_surface_detail.mjs` |
| `assets/map/cloud_layer.png` | `node tools/bake_cloud_layer.mjs` |
| `assets/hangar/hangar_era*.hdr` e `sky_era*.jpg` | `blender -b --factory-startup --python tools/blender/hangar_light.py` |

Os arquivos `.import` não vão para o GitHub. Em outro computador, `surface_detail.png` e `cloud_layer.png` devem ser importadas com compressão VRAM e mipmaps; sem isso funcionam, mas ocupam mais memória.

## Onde fica no código

| Arquivo | Papel |
| --- | --- |
| `scenes/shared/lowpoly_surface.gdshader` | Material detalhado |
| `scenes/workshop/vehicle_hangar_3d.gd` | Luz, HDRI, céu, sombra e reflexo do hangar |
| `scenes/workshop/light_shaft.gdshader` | Raios de luz da porta |
| `scenes/map/map_clouds.gdshaderinc` | Nuvens dos dois mapas |
| `core/performance_manager.gd` | O que liga em cada nível |
| `tests/test_surface_and_light.gd` | Testes |
