# Neodeep — Sandbox 2D Lateral

Jogo sandbox 2D em Godot com exploração lateral, combate, construção e criação de itens.

## Por onde começar

- [src/main.gd](./src/main.gd)
- [src/gameplay/player_entity.gd](./src/gameplay/player_entity.gd)
- [src/core/save_manager.gd](./src/core/save_manager.gd)

## Sugestão de validação

Validar uma partida curta em que o jogador coleta recursos, cria um item, salva e volta ao mesmo estado.

**Neodeep** é um jogo sandbox 2D gratuito (F2P justo, zero P2W), leve para PCs modestos (`OpenGL 3 / GL Compatibility`) e preparado para Mobile e Co-op desde o dia 1.

- **Documentação completa (Obsidian):** `C:\Users\ikaro\Workspace\Cerebro Obsidian\Profissional\Neodeep\`
- **Contexto técnico:** ver [`CONTEXT.md`](./CONTEXT.md) e [`GEMINI.md`](./GEMINI.md)

---

## Como Rodar

### Abrir no Editor / Jogar
1. Abra o **Godot 4.8 Standard** (`C:\Program Files\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe`).
2. Importe `project.godot` e aperte **F5** (ou clique em Play).
3. No menu inicial:
   - **Jogar Solo:** inicia um Host local transparente na hora.
   - **Hospedar Co-op:** abre servidor ENet na porta informada (padrão `7777`).
   - **Entrar Co-op:** conecta em um amigo via IP/Radmin/LAN.

### Controles (Marco 1B)
- `A` / `D` ou `←` / `→`: Mover (com **auto-step** automático em degraus de 1 bloco)
- `Espaço` / `W`: Pular
- `Shift`: **Dodge Roll** (consome Stamina e concede `0.20s` de i-frames com rastro ciano)
- `F` (ou `Botão Direito` com arma): **Parry** (anula dano corpo-a-corpo no timing e quebra Postura)
- `Botão Esquerdo do Mouse`: Minerar bloco, atacar com arma ou usar poção/selo/núcleo
- `Botão Direito do Mouse`: Colocar bloco, parede ou estação selecionada na hotbar
- `1–9` ou `Scroll`: Trocar slot da hotbar
- `Tab` / `E` / `I`: Abrir **Mochila (36 slots) + Crafting + Atributos (6 stats)**
- `=` / `-`: Ajustar zoom da câmera (`1.0x` a `2.2x`, padrão `1.4x`)
- `Q` / `Ctrl + Q`: Jogar 1 item / pilha inteira do slot selecionado no chão
- `F3`: Alternar Painel Debug (FPS, posição, chunk, bioma, spawn de inimigos/Bosses 01–04, Dia/Noite, kits Combate/Base/Classes/Marco 3)

### Rodar Testes Automatizados (`--headless`)
```powershell
& 'C:\Program Files\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe' --headless --path C:\Users\ikaro\Workspace\Neodeep --script res://tests/run_tests.gd
```

---

## Checklist Vivo de Funcionalidades

> Sem tutorial forçado dentro do jogo: toda funcionalidade concluída é marcada aqui e futuramente alimentará a **Wiki automática** via `/data/*.json`.

### Marco 0 — Fundação Co-op Jogável
- [x] Configuração Godot 4.8 (`gl_compatibility` / OpenGL 3, pixel art `Nearest`, cena única `scenes/main.tscn`)
- [x] Arquitetura 100% Code-First & Data-Driven (`/data/*.json`: `blocks`, `items`, `recipes`, `biomes`, `classes`, `bosses`)
- [x] Gerador Python stdlib de sprites placeholder seguindo a Bíblia Visual (`assets/tileset.png`, `assets/player.png`)
- [x] Mundo procedural infinito em chunks `32x32` determinístico por `seed` (superfície, árvores, cavernas, cobre, ferro, Neo-Cristais)
- [x] Física lateral AABB + `auto-step` de 1 bloco + **Dodge Roll com Stamina e i-frames**
- [x] Mineração e colocação de blocos + suporte a paredes de fundo + cursor de mira no grid
- [x] Motor de iluminação colorida por tile (luz solar, tochas âmbar `#FFAB00`, Neo-Cristais ciano `#00E5FF`)
- [x] Co-op Host-Client autoritativo via ENet (`Jogar Solo`, `Hospedar Co-op`, `Entrar Co-op`, sync de blocos e jogadores)
- [x] Menu inicial sem tutorial + HUD mínima (HP, Stamina, Energia, Hotbar 9 slots, Debug `F3`)
- [x] Suíte de testes automatizados `--headless` validada na Godot 4.8

### Marco 1 — Vertical Slice Viciante (Core Loop + 1º Boss)
- [x] Inventário completo, drops físicos no chão e coleta magnética
- [x] Bancada + Fornalha + Crafting data-driven (Tiers 0–2: Madeira, Cobre, Ferro)
- [x] Ciclo Dia/Noite completo e spawns de inimigos comuns (Slime Voltaico, Espectro de Caverna)
- [x] Combate completo com escala nos 6 atributos (`VIT, VIG, FOR, DES, INT, ESP`), Stagger e Parry
- [x] **Boss 01: Vigia da Raiz Férrea** (telegraphing, golpe atrasado, Fase 2, Núcleo de atributo permanente)
- [x] Save/Load persistente de mundos e personagens em `user://worlds/`

### Marco 2 — Base Viva & Biomas
- [x] Renderização em camadas no personagem (item equipado na mão + armaduras visíveis no corpo)
- [x] Detecção de casa válida + NPCs moradores (Ferreiro, Mercador, Médica)
- [x] Baús inteligentes + **Drones/Espíritos Neo-Auxiliares flutuantes** (coleta e organização automática)
- [x] Cavernas de Neo-Cristal e Cavernas Profundas dedicadas
- [x] **Boss 02: Golem do Veio Voltaico** + **Boss 03: Dama dos Ecos Abissais**
- [x] Mecânicas assinatura de Curandeiro, Summoner, Bardo, Engenheiro, Alquimista e Ladino (Stealth/Bleed/Perfect Dodge)

### Marco 3 — Endgame, Mods, Mobile & F2P
- [x] Revisão & Polimento de Física (gravidade, aceleração/inércia, coyote time, jump buffer, colisão AABB, plataformas/escadas)
- [x] Abismo Profundo + **Boss 04: Soberano do Núcleo Neo** + item de Respec (*Lágrima do Núcleo*)
- [x] Carregador oficial de mods em `user://mods/`
- [x] Gerador automático de Wiki estática a partir de `/data/*.json`
- [x] Controles Touch + HUD adaptativa para Android/iOS
- [x] Áudio, partículas, screen shake, lobby P2P (GodotSteam) e loja cosmética não-P2W
