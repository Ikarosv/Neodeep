# GEMINI.md — Diretrizes do Workspace Neodeep

1. **Engine & Caminho Oficial:**
   - Godot `4.8.stable` Standard (`gl_compatibility` / OpenGL 3).
   - GUI: `C:\Program Files\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe`
   - Console/Testes: `C:\Program Files\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe`
2. **Regra 100% Code-First:**
   - Manter **apenas 1 cena mínima** (`res://scenes/main.tscn`) com `res://src/main.gd`.
   - Não criar arquivos `.tscn` ou `.tres` complexos — construir nós, TileMapLayer, câmeras, overlays e UI via GDScript tipado.
3. **Sem Tutorial In-Game + README Vivo:**
   - Nunca adicionar pop-ups ou tutoriais forçados no jogo.
   - Sempre marcar `[x]` no `README.md` (e espelhar em `04-Roadmap-e-Checklist.md` no Obsidian) conforme funcionalidades forem concluídas e testadas.
4. **Data-Driven & Sincronia com Obsidian:**
   - Blocos, itens, receitas, biomas, classes e chefes devem viver em `/data/*.json`.
   - Sempre que novos itens, classes ou bosses forem adicionados, manter a documentação correspondente em `C:\Users\ikaro\Workspace\Cerebro Obsidian\Profissional\Neodeep\` atualizada.
5. **Verificação Obrigatória antes de concluir:**
   - Rodar a suíte `--headless`:
     `& 'C:\Program Files\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe' --headless --path C:\Users\ikaro\Workspace\Neodeep --script res://tests/run_tests.gd`
   - Validar boot da cena principal:
     `& 'C:\Program Files\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe' --headless --path C:\Users\ikaro\Workspace\Neodeep --quit`
