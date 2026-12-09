# OrbMeka 0.0.8.87 (signalé par l'utilisateur : « quand j'ai une arme dans ma main, je ne la vois pas », avec le personnage
# « Homme ») : l'Homme et la Femme étaient encore les anciens volumes simples faits par le jeu (character_model.gd,
# _human_model), sans squelette : rien ne tenait dans leurs mains, leurs bras ne bougeaient pas. Ils sont faits ici, dans
# Blender, à partir des grands de 14 ans (même style, mêmes pièces : tête, cheveux, haut, manches, avant-bras, mains,
# bas, chaussures), devenus adultes :
# - plus grands (Homme 1,80 m, Femme 1,72 m ; les 14 ans font environ 1,65 m) : le corps s'allonge du haut des chaussures
#   au cou (jambes, tronc, bras) ; les pieds restent à leur hauteur, un peu plus grands ;
# - la tête un peu plus petite par rapport au corps (tete) : moins « enfant » ;
# - les épaules et le bassin plus larges (largeur ; les jambes écartées à mi-chemin), le corps un peu plus épais, les bras
#   et les jambes un peu plus forts (bras, jambes) ;
# - leurs couleurs (celles du menu Personnage, character_preview.gd : haut, bas, cheveux).
# Le .glb écrit est sans squelette : equiper_personnages.py le lui donne (comme aux enfants), puis
# corps_premiere_personne.py fait son corps vu à la première personne. Lancer dans Blender, dans cet ordre :
#   exec(open(r"<dossier du jeu>/sources_blender/personnages/adultes.py").read())
#   (puis ORBMEKA_PERSOS=man,woman pour equiper_personnages.py et corps_premiere_personne.py)
# Variables : ORBMEKA_PERSOS=man (seulement ceux-là), ORBMEKA_SANS_EXPORT=1 (ne rien écrire). Scène : OrbMeka_Perso.
import bpy, os
from mathutils import Vector

GAME = os.environ.get("ORBMEKA_GAME", r"C:\Users\Dev\Desktop\Godot\orb-meka")
FOLDER = os.path.join(GAME, "assets", "characters")
HERE = os.path.join(GAME, "sources_blender", "personnages")

ADULTS = {
    "man": {"source": "boy14", "taille": 1.80, "tete": 0.86, "largeur": 1.14, "epaisseur": 1.08, "bras": 1.1, "jambes": 1.14,
            "pieds": 1.1, "couleurs": {"Haut": "d9a441", "Bas": "3a3a3a", "Cheveux": "151212"}},
    "woman": {"source": "girl14", "taille": 1.72, "tete": 0.88, "largeur": 1.06, "epaisseur": 1.04, "bras": 1.04, "jambes": 1.05,
              "pieds": 1.05, "couleurs": {"Haut": "3f9e8a", "Bas": "5b3a63", "Cheveux": "a8572c"}},
}


def lin(hex_color):
    c = [int(hex_color[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def rigging_tools():
    """Les fonctions de equiper_personnages.py (lire un modèle, ses pièces et leur rôle), sans rien lancer."""
    tools = {}
    before = os.environ.get("ORBMEKA_SANS_EXPORT")
    os.environ["ORBMEKA_SANS_EXPORT"] = "1"
    try:
        exec(open(os.path.join(HERE, "equiper_personnages.py"), encoding="utf-8").read(), tools)
    finally:
        if before is None:
            del os.environ["ORBMEKA_SANS_EXPORT"]
        else:
            os.environ["ORBMEKA_SANS_EXPORT"] = before
    return tools


def grow(mesh, source, spec, tools):
    parts = tools["islands"](mesh, source)
    cx, top, neck = tools["classify"](parts)
    verts = mesh.data.vertices
    ground = min(v.co.z for v in verts)
    feet_top = max(p["high"].z for p in parts if p["role"] == "pied")
    head = spec["tete"]
    new_top = ground + spec["taille"]
    new_neck = new_top - (top - neck) * head
    stretch = (new_neck - feet_top) / (neck - feet_top)
    wide = spec["largeur"]
    legs_wide = (1.0 + wide) * 0.5
    deep = spec["epaisseur"]

    def height(z):
        # Les pieds ne bougent pas ; du haut des chaussures au cou, le corps s'allonge ; au-dessus du cou (le col),
        # comme la tête.
        if z <= feet_top:
            return z
        if z <= neck:
            return feet_top + (z - feet_top) * stretch
        return new_neck + (z - neck) * head

    for p in parts:
        role = p["role"]
        center = p["center"]
        for index in p["verts"]:
            co = verts[index].co
            if role == "tete":
                # Tête, cheveux, visage : la même forme, plus petite, posée sur le cou.
                verts[index].co = Vector((cx, 0.0, new_neck)) + (co - Vector((cx, 0.0, neck))) * head
            elif role == "pied":
                # Les chaussures suivent les jambes (écartées), un peu plus grandes, la semelle au sol.
                shift = (center.x - cx) * (legs_wide - 1.0)
                base = Vector((center.x, center.y, ground))
                verts[index].co = base + (co - base) * spec["pieds"] + Vector((shift, 0.0, 0.0))
            elif role in ("manche", "avantbras", "main"):
                # Les bras suivent les épaules (plus larges), un peu plus forts, plus longs.
                shift = (center.x - cx) * (wide - 1.0)
                x = center.x + shift + (co.x - center.x) * spec["bras"]
                y = center.y * deep + (co.y - center.y) * spec["bras"]
                verts[index].co = Vector((x, y, height(co.z)))
            elif role == "jambe":
                # Écartées comme le bassin (à mi-chemin des épaules), un peu plus épaisses (JAMBES).
                shift = (center.x - cx) * (legs_wide - 1.0)
                x = center.x + shift + (co.x - center.x) * spec["jambes"]
                y = center.y * deep + (co.y - center.y) * spec["jambes"]
                verts[index].co = Vector((x, y, height(co.z)))
            else:
                # Tronc, bassin : plus larges, plus épais, plus hauts.
                verts[index].co = Vector((cx + (co.x - cx) * wide, co.y * deep, height(co.z)))
    mesh.data.update()
    return {"cou": new_neck, "haut": new_top, "allonge": stretch}


def recolor(mesh, source, name, colors):
    """Les matières du personnage à son nom (« man_Haut »…), ses couleurs ; la peau (« Skin ») et le visage (« O_… »)
    restent ceux de tous les personnages."""
    for slot, material in enumerate(mesh.data.materials):
        base = material.name.split(".")[0]
        if not base.startswith(source + "_"):
            continue
        kind = base[len(source) + 1:]
        made = material.copy()
        made.name = name + "_" + kind
        if kind in colors:
            bsdf = next((n for n in made.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if made.use_nodes else None
            if bsdf is not None:
                bsdf.inputs["Base Color"].default_value = (*lin(colors[kind]), 1.0)
            made.diffuse_color = (*lin(colors[kind]), 1.0)
        mesh.data.materials[slot] = made


def export(name, mesh):
    for obj in bpy.context.scene.objects:
        obj.select_set(False)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.export_scene.gltf(filepath=os.path.join(FOLDER, name + ".glb"), use_selection=True, use_active_scene=True,
                              export_format="GLB", export_apply=True, export_yup=True, export_materials="EXPORT")


def run(export_files=True):
    tools = rigging_tools()
    only = [n for n in os.environ.get("ORBMEKA_PERSOS", "").split(",") if n in ADULTS] or list(ADULTS)
    results = {}
    for name in only:
        spec = ADULTS[name]
        mesh = tools["import_character"](spec["source"])
        mesh.name = name
        mesh.data.name = name
        sizes = grow(mesh, spec["source"], spec, tools)
        recolor(mesh, spec["source"], name, spec["couleurs"])
        print("ADULTE", name, "depuis", spec["source"], {k: round(v, 3) for k, v in sizes.items()}, "taille", [round(d, 3) for d in mesh.dimensions])
        if export_files:
            export(name, mesh)
        results[name] = mesh
    return results


if os.environ.get("ORBMEKA_SANS_EXPORT") != "1":
    run()
