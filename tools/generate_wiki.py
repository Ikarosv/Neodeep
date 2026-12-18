"""Static Wiki generator from Neodeep /data/*.json -> docs/wiki/ (Markdown + HTML)."""

import json
import os
from html import escape


def load_json(root: str, name: str) -> dict:
    with open(os.path.join(root, "data", name), "r", encoding="utf-8") as f:
        return json.load(f)


def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_dir = os.path.join(root, "docs", "wiki")
    os.makedirs(out_dir, exist_ok=True)

    blocks = load_json(root, "blocks.json").get("blocks", [])
    items = load_json(root, "items.json").get("items", [])
    recipes = load_json(root, "recipes.json").get("recipes", [])
    bosses = load_json(root, "bosses.json").get("bosses", [])
    classes = load_json(root, "classes.json").get("classes", [])
    biomes = load_json(root, "biomes.json").get("biomes", [])

    items_by_id = {it["id"]: it for it in items}

    with open(os.path.join(out_dir, "index.md"), "w", encoding="utf-8") as f:
        f.write(
            "# Wiki Oficial — Neodeep\n\n"
            "Gerada automaticamente a partir de `/data/*.json`.\n\n"
            f"- **Blocos:** {len(blocks)} ([blocks.md](blocks.md))\n"
            f"- **Itens & Equipamentos:** {len(items)} ([items.md](items.md))\n"
            f"- **Receitas de Crafting:** {len(recipes)} ([recipes.md](recipes.md))\n"
            f"- **Chefes:** {len(bosses)} ([bosses.md](bosses.md))\n"
            f"- **Arquétipos & Biomas:** {len(classes)} classes / {len(biomes)} biomas ([classes.md](classes.md))\n"
        )

    with open(os.path.join(out_dir, "items.md"), "w", encoding="utf-8") as f:
        f.write("# Catálogo de Itens\n\n| ID | Nome | Tipo | Tier | Requisitos | Descrição |\n|---|---|---|---|---|---|\n")
        for it in items:
            reqs = ", ".join(f"{k} {v}" for k, v in it.get("requirements", {}).items()) or "—"
            f.write(f"| `{it['id']}` | {it['name']} | {it.get('kind', '')} | {it.get('tier', 0)} | {reqs} | {it.get('description', '')} |\n")

    with open(os.path.join(out_dir, "blocks.md"), "w", encoding="utf-8") as f:
        f.write("# Blocos & Paredes\n\n| ID | Código | Nome | Sólido | Dureza | Luz |\n|---|---|---|---|---|---|\n")
        for b in blocks:
            luz = f"Raio {b.get('light_radius', 0)}" if b.get("light_radius", 0) > 0 else "—"
            f.write(f"| {b['id']} | `{b['code']}` | {b['name']} | {b.get('solid', False)} | {b.get('hardness', 0)} | {luz} |\n")

    with open(os.path.join(out_dir, "recipes.md"), "w", encoding="utf-8") as f:
        f.write("# Receitas de Crafting\n\n| Saída | Qtd | Estação | Ingredientes |\n|---|---|---|---|\n")
        for r in recipes:
            out_name = items_by_id.get(r["output"], {}).get("name", r["output"])
            ings = ", ".join(f"{items_by_id.get(i['item'], {}).get('name', i['item'])} x{i['amount']}" for i in r.get("ingredients", []))
            f.write(f"| {out_name} (`{r['output']}`) | {r.get('amount', 1)} | `{r.get('station', 'hand')}` | {ings} |\n")

    with open(os.path.join(out_dir, "bosses.md"), "w", encoding="utf-8") as f:
        f.write("# Chefes de Neodeep\n\n| ID | Nome | Tier | Bioma | HP | Postura | Núcleos |\n|---|---|---|---|---|---|---|\n")
        for bo in bosses:
            f.write(f"| `{bo['id']}` | {bo['name']} | {bo.get('tier', 1)} | `{bo.get('biome', '')}` | {bo.get('hp', 0)} | {bo.get('poise', 0)} | +{bo.get('core_points', 0)} |\n")

    with open(os.path.join(out_dir, "classes.md"), "w", encoding="utf-8") as f:
        f.write("# Classes Implícitas & Biomas\n\n## Arquétipos\n")
        for cl in classes:
            f.write(f"- **{cl.get('name', cl.get('id', ''))}** (`{cl.get('id', '')}`): {cl.get('primary_stat', cl.get('role', ''))}\n")
        f.write("\n## Biomas\n")
        for bm in biomes:
            f.write(f"- **{bm['name']}** (`{bm['id']}`): profundidade `{bm['depth_min_tiles']}..{bm['depth_max_tiles']}` tiles\n")

    # Standalone HTML Wiki
    item_rows = "".join(
        f"<tr><td><code>{escape(it['id'])}</code></td><td>{escape(it['name'])}</td>"
        f"<td>{escape(str(it.get('kind', '')))}</td><td>{it.get('tier', 0)}</td>"
        f"<td>{escape(it.get('description', ''))}</td></tr>"
        for it in items
    )
    boss_rows = "".join(
        f"<tr><td>{escape(bo['name'])}</td><td>{bo.get('tier', 1)}</td>"
        f"<td>{bo.get('hp', 0)}</td><td>{bo.get('poise', 0)}</td><td>+{bo.get('core_points', 0)}</td></tr>"
        for bo in bosses
    )
    html = f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<title>Neodeep — Wiki Oficial</title>
<style>
body {{ font-family: system-ui, sans-serif; background: #0f1220; color: #e6eef8; max-width: 1080px; margin: 24px auto; padding: 0 16px; }}
h1, h2 {{ color: #00e5ff; }}
table {{ width: 100%; border-collapse: collapse; margin-bottom: 24px; }}
th, td {{ border: 1px solid #26314a; padding: 6px 10px; text-align: left; font-size: 14px; }}
th {{ background: #192038; color: #ffab00; }}
code {{ color: #80f3ff; }}
</style>
</head>
<body>
<h1>Neodeep — Wiki Estática (/data/*.json)</h1>
<p>Blocos: <b>{len(blocks)}</b> | Itens: <b>{len(items)}</b> | Receitas: <b>{len(recipes)}</b> | Chefes: <b>{len(bosses)}</b> | Biomas: <b>{len(biomes)}</b></p>
<h2>Chefes ({len(bosses)})</h2>
<table><tr><th>Nome</th><th>Tier</th><th>HP</th><th>Postura</th><th>Núcleos</th></tr>{boss_rows}</table>
<h2>Itens ({len(items)})</h2>
<table><tr><th>ID</th><th>Nome</th><th>Tipo</th><th>Tier</th><th>Descrição</th></tr>{item_rows}</table>
</body>
</html>
"""
    with open(os.path.join(out_dir, "index.html"), "w", encoding="utf-8") as f:
        f.write(html)

    print(f"Generated static wiki in {out_dir} ({len(blocks)} blocks, {len(items)} items, {len(recipes)} recipes, {len(bosses)} bosses)")


if __name__ == "__main__":
    main()
