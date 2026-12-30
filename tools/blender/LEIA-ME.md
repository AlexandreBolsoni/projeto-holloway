# Modelos 3D do Projeto Holloway

Todos os modelos do jogo são gerados por código no Blender. Não é preciso abrir o Blender para usá-los.

## Gerar de novo

Na pasta do projeto (PowerShell):

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python tools/blender/build_models.py
```

Leva cerca de 15 segundos e recria os arquivos `.glb` em `assets/models/`. Ao voltar para o Godot, ele reimporta sozinho.

Para abrir e olhar os modelos no Blender, acrescente `-- --blend` ao final do comando. Serão criados arquivos `.blend` nesta pasta.
Mudanças feitas à mão em um `.blend` são perdidas na próxima geração; o que vale é o código.

## Ver todos os modelos juntos

Abra `modelos.blend` nesta pasta: são todos os modelos em fileiras, com o nome embaixo. Se aparecerem cinza, aperte `Z` e escolha Material Preview.
O arquivo é só para ver e experimentar; o jogo não o lê. Para refazê-lo depois de gerar os modelos:

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python tools/blender/showcase.py
```

## Onde mexer

| Arquivo | Conteúdo |
| --- | --- |
| `vehicles.py` | Tanques, aviões, motores, blindagens e armas |
| `helicopters.py` | 12 fuselagens, rotores, turbinas e armas de helicóptero |
| `helicopter_frames.py` | As outras 12 fuselagens de helicóptero |
| `ships.py` | Navios, submarinos, chaminés, canhões e radares |
| `bases.py` | Os 10 tipos de base do mapa e interior do hangar da oficina |
| `lowpoly_kit.py` | Formas básicas, cores e sombreamento de contato |
| `build_models.py` | Lista do que é exportado |
| `showcase.py` | Monta o `modelos.blend` |
| `hangar_light.py` | HDRI do hangar e céu da porta, um por era (`assets/hangar/`) |

As cores são códigos `#RRGGBB` ao lado de cada peça. `tint=True` marca a área que recebe a cor da nação.
`"@1.0"` é pintura relativa: a peça recebe a cor do chassi escolhido na oficina.

`assets/models/mounts.json` guarda onde cada peça encaixa e também é gerado; não edite à mão.
