# CONTEXT.md — Neodeep

- **Gênero:** Sandbox 2D de corte vertical (lateral) — DNA de *Terraria* (progressão vertical + equipamentos + chefes), *Minecraft* (mundo procedural infinito por chunks), *Necesse* (base viva com drones/espíritos auxiliares e NPCs) e *Elden Ring* (chefes com telegraphing, golpes atrasados, Dodge Roll com i-frames, Stamina, quebra de postura/Stagger, Parry e Fase 2).
- **Identidade:** Homenagem a *Neoenergia* + *Aetherdeep* — contraste de subsolo profundo com relés, veios e cristais de Neo-Energia.
- **Modelo:** F2P justo (zero Pay-to-Win; cosméticos/supporter/hospedagem opcional).
- **Plataformas & Baseline:** PC instalável primeiro (Windows/Linux, baseline `GT 730 4 GB` @ 60 FPS) e Mobile nativo no futuro.
- **Stack:** Godot `4.8.stable` Standard, GDScript estritamente tipado, `gl_compatibility` (OpenGL 3 / GLES3), `Nearest` filter.
- **Arquitetura:**
  - 100% Code-First: única cena mínima `res://scenes/main.tscn`, restante instanciado em GDScript.
  - Data-Driven (`/data/*.json`): pronto para mods e futura geração automática de Wiki.
  - Host-Client autoritativo via `ENetMultiplayerPeer` (Solo = host local transparente).
  - Chunks `32x32` (`16x16 px` por tile), física AABB com `auto-step` de 1 bloco e `InputState` abstrato (PC + Mobile).
- **Base de Contexto Detalhada (Obsidian):** `C:\Users\ikaro\Workspace\Cerebro Obsidian\Profissional\Neodeep\`
  - Inclui Bíblia de Direção de Arte + Paleta Hex + Prompts de imagem, pastas individuais para as **9 classes implícitas**, **4 bosses** e **catálogos de itens/blocos**.
