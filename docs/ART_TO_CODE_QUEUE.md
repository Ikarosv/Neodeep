# Fila Compartilhada: Arte → Código (`Neodeep`)

Protocolo de sincronia entre dois chats em paralelo:
- **Chat Arte:** empacota PNG + JSON com `Nearest Neighbor`, roda `--headless --import` e adiciona itens `[ ]` aqui. **Não altera lógica de gameplay.**
- **Chat Programação:** lê apenas itens `[ ]`, implementa no GDScript, roda `run_tests.gd` + `--headless --quit`, e marca `[x]`. **Não regera nem altera PNGs.**

---

## Lote 01 — Terreno, Quebra, Árvores & Parry (`2026-12-18`)

### [x] 1. Auto-Tiling Orgânico 16-mask + Variações `4x1`
Assets prontos e importados:
- `res://assets/tiles/dirt_variations.png` + `.json` (`64x16`, 4× `16x16` sólidos)
- `res://assets/tiles/stone_variations.png` + `.json` (`64x16`, 4× `16x16` sólidos)
- `res://assets/tiles/grass_variations.png` + `.json` (`64x16`, 4× `16x16`, topo transparente)

Tarefas de código:
- Gerar em código (`ArtLoader` ou helper de render) as 16 máscaras de vizinho exposto (N/E/S/W) com recorte irregular pixel-art (relevo orgânico) + contorno `#141020` **apenas nos lados voltados para o ar**, mantendo 100% preenchido nos lados conectados a vizinhos (zero espaço branco).
- Na geração procedural, escolher a variação `0..3` por hash determinístico `(wx, wy)`.
- Permitir ao jogador ciclar a variação do bloco na mão (ex.: tecla `R` ou botão) antes de posicionar, persistindo a variação escolhida no `Chunk` / `SaveManager`.

### [x] 2. Overlay de Quebra em 4 Estágios
Asset pronto e importado:
- `res://assets/vfx/block_crack_overlay_spritesheet.png` + `.json` (`64x16`, 4× `16x16`: `iniciando`, `iniciando_medio`, `meio`, `quase_quebrando`)

Tarefas de código:
- Carregar em `world_renderer.gd` e sobrepor o frame `0..3` correspondente ao progresso da mineração do bloco em `mine_info` (substituindo o desenho procedural de rachaduras).

### [x] 3. Árvores Modulares (`troncos` + `copas` variadas)
Assets prontos e importados:
- `res://assets/tiles/tree_oak_trunks_spritesheet.png` + `.json` (`96x32`, 3× `32x32`: `base`, `trunk`, `branch`, tronco central `16px` de largura)
- `res://assets/tiles/tree_oak_crowns_spritesheet.png` + `.json` (`256x64`, 4× `64x64`, `anchor: {x: 32, y: 62}`: `lush`, `messy`, `bare`, `sapling`)

Tarefas de código:
- Substituir renderização retangular de árvores (`wood` + `leaves`) usando `base` no bloco raiz, `trunk`/`branch` empilhados no meio e uma variação de copa (`lush`, `messy`, `bare`, `sapling`) determinística por `x` no topo.

### [x] 4. Parry com Todas as Armas + Faísca
Assets prontos e importados:
- `res://assets/characters/viajante/viajante_parry_spritesheet.png` + `.json` (`320x64`, 4× `80x64`, `anchor: {x: 40, y: 62}`, `draw_equipped_item: true`, `animations.parry.frames[].hand` com `{x, y, pose, rot_deg}`)
- `res://assets/vfx/parry_spark_spritesheet.png` + `.json` (`128x32`, 4× `32x32`)

Tarefas de código:
- Em `_draw_viajante` (`world_renderer.gd`), quando `pl.is_parrying()`, usar `viajante_parry_spritesheet` acoplando **qualquer arma equipada** (`weapon_sheets`) na mão via `f["hand"]`.
- Disparar `parry_spark_spritesheet` (4 frames) no ponto de impacto de parry bem-sucedido (mantendo compatibilidade com os testes).

---

## Lote 02 — Fundo Parallax, Estações & Slime Voltaico (`2026-12-18`)

### [x] 1. Fundo Parallax da Superfície (`480x270`)
Asset pronto e importado:
- `res://assets/backgrounds/bg_surface_parallax.png` (`480x270`, RGBA8, horizontalmente *tileable*)

Tarefas de código:
- Renderizar atrás do mundo na superfície (acompanhando `cam_pos.x` com fator de parallax ~`0.15`–`0.25`, repetindo horizontalmente com `Nearest` filter), modulando suavemente pela cor de `DayNightCycle` à noite e ocultando/esmaecendo em profundidade subterrânea.

### [x] 2. Estações da Superfície (`32x32` por prop)
Asset pronto e importado:
- `res://assets/tiles/surface_stations_spritesheet.png` + `.json` (`96x32`, 3× `32x32`, `anchor: {x: 16, y: 32}`, `props`: `workbench`, `furnace`, `wood_chest`)

Tarefas de código:
- Ao renderizar os blocos `workbench`, `furnace` e `wood_chest` no mundo (substituindo o tile `16x16` antigo), desenhar o prop `32x32` apoiado no chão do bloco (`anchor: {x: 16, y: 32}` centrado no tile) mantendo hitbox/interação existentes.

### [x] 3. Inimigo Animado: Slime Voltaico (`32x32` x4)
Asset pronto e importado:
- `res://assets/enemies/slime_voltaic_spritesheet.png` + `.json` (`128x32`, 4× `32x32`, `anchor: {x: 16, y: 30}`, `facing: "right"`, `animations`: `idle`, `squash`, `hop`, `zap`)

Tarefas de código:
- Substituir o retângulo procedural de `slime_voltaic` em `_draw_enemy` (`world_renderer.gd`) usando a spritesheet animada: `idle` parado, `squash` preparando pulo, `hop` no ar (`vel.y != 0` / não grounded) e `zap` no ataque/telegraph, respeitando `e.facing` e `hurt_flash`.

---

## Lote 03 — Subsolo, Minérios, Espectro & Ajuste de Copa da Árvore (`2026-12-18`)

### [x] 1. Ajuste de Encaixe Tronco → Copa (Sem Quina Reta)
Asset atualizado e importado:
- `res://assets/tiles/tree_oak_trunks_spritesheet.png` + `.json` (`96x32`, tronco agora com **`trunkWidthPx: 10`**, altura cheia `32px` na faixa `y=0..31` para `trunk`/`branch` e `16px` na base `y=16..31`)

Tarefas de código:
- Renderizar `base` apoiado no chão (`16px` de altura) e `trunk`/`branch` usando a fatia `y=16..31` (ou `32px` empilhando de `16` em `16`).
- Deslocar a copa (`tree_oak_crowns_spritesheet.png`) **`~4–6px` para baixo** sobrepondo o topo do tronco para ficar 100% contínuo sem degrau (testado em preview com resultado perfeito!).

### [x] 2. Blocos Subterrâneos `4x1` com Auto-Tiling 16-mask
Assets prontos e importados (`64x16`, 4× `16x16` sólidos sem bordas escuras):
- `res://assets/tiles/deepstone_variations.png` + `.json`
- `res://assets/tiles/copper_ore_variations.png` + `.json`
- `res://assets/tiles/iron_ore_variations.png` + `.json`
- `res://assets/tiles/neo_crystal_variations.png` + `.json`

Tarefas de código:
- Adicionar os 4 blocos ao mesmo pipeline de Auto-Tiling 16-mask + hash determinístico `(wx, wy)` + variação na mão já usado em `dirt`/`stone`/`grass`.

### [x] 3. Inimigo Animado: Espectro de Caverna (`cavern_wraith`)
Asset pronto e importado:
- `res://assets/enemies/cavern_wraith_spritesheet.png` + `.json` (`192x48`, 4× `48x48`, `anchor: {x: 24, y: 44}`, `facing: "right"`, `animations`: `float`, `drift`, `attack`, `hurt`)

Tarefas de código:
- Substituir o retângulo procedural de `cavern_wraith` em `_draw_enemy` (`world_renderer.gd`) pela spritesheet animada (`float`/`drift` em movimento, `attack` no ataque, `hurt` durante `hurt_flash`), respeitando `e.facing`.

---

## Lote 04 — Ícones de Recursos/Drops, Paredes de Fundo & Buffs (`2026-12-19`)

### [x] 1. 12 Ícones Dedicados de Recursos/Drops (`24x24`)
Assets prontos e importados:
- `res://assets/items/<id>.png` (`24x24`, RGBA8, `Nearest`) + `res://assets/items/resource_icons_manifest.json`: `dirt`, `stone`, `wood_planks`, `wood_log`, `deepstone`, `copper_ore`, `iron_ore`, `neo_crystal`, `copper_bar`, `iron_bar`, `minor_hp_potion`, `energy_elixir`.
- Tiles `16x16` atualizados em `res://assets/items.png` (dimensões `128x96` preservadas): `copper_bar` `[0,1]`, `iron_bar` `[1,1]`, `minor_hp_potion` `[6,1]`, `energy_elixir` `[7,1]`.

Tarefas de código:
- Priorizar `res://assets/items/<item_id>.png` em `hud_builder.gd` (hotbar/inventário) e em `world_renderer.gd` (drops no mundo em escala ~`0.55`–`0.65` / `14`–`16px` nítido) para os 12 IDs acima.

### [x] 2. Paredes de Fundo Dedicadas (`64x16`, 4× `16x16`)
Assets prontos e importados:
- `res://assets/tiles/dirt_wall_variations.png` + `.json` (`64x16`, `isWall: true`)
- `res://assets/tiles/stone_wall_variations.png` + `.json` (`64x16`, `isWall: true`)

Tarefas de código:
- Carregar e usar no render das paredes de fundo (`dirt_wall` / `stone_wall`) com seleção determinística de variação `0..3` por `(wx, wy)` em vez de modular `dirt`/`stone`.

### [x] 3. Ícones Dedicados da Barra de Buffs (`24x24`)
Assets prontos e importados:
- `res://assets/ui/buff_bard.png` (`24x24`, RGBA8)
- `res://assets/ui/buff_stealth.png` (`24x24`, RGBA8)

Tarefas de código:
- Substituir os ícones procedurais atuais da barra de buffs em `hud_builder.gd` por `res://assets/ui/buff_bard.png` e `res://assets/ui/buff_stealth.png`.

---

## Lote 05 — Grama Sólida para LightOverlay (`2026-12-19`)

### [x] 1. `grass_variations` 100% opaca + tufos por código
Asset atualizado e importado:
- `res://assets/tiles/grass_variations.png` + `.json` (`64x16`, 4× `16x16`, alpha 255 em todos os pixels incluindo `y=0..1`, topo reto, sem contorno externo; JSON `"solid": true`, `"topTransparent": false`)

Tarefas de código:
- Remover o tratamento `topTransparent` do auto-tiler para grama (contorno `#141020` só nas faces expostas ao ar, como nos demais blocos).
- Desenhar os relvos/tufos decorativos proceduralmente no tile de ar acima (`wy - 1`), variando por hash `(wx, wy)`, para que o `LightOverlay` (`BLEND_MODE_MUL`) ilumine limpo.
