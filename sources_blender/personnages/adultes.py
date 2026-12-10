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
              "pieds": 1.05, "couleurs": {"Haut": "3f9e8a", "Bas": "3f9e8a", "Cheveux": "a8572c"},
              # 0.0.8.99 (#309, choix de l'utilisateur) : une robe (le haut et une jupe de la même couleur, jambes nues).
              "robe": {"haut": 0.80, "ourlet": 0.40, "evase": 1.55, "epaisseur": 0.012, "cotes": 28}},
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


# 0.0.8.99 (#309) : la robe de la Femme : une jupe évasée (matière « Jupe », de la couleur du haut), de la taille au-dessus
# des genoux, fermée (deux parois et l'ourlet : on ne voit jamais l'intérieur, aussi à la première personne) ; les
# jambes deviennent nues (matière « Skin »). equiper_personnages.py lie la jupe au bassin et, vers l'ourlet, en partie
# aux cuisses (role « jupe ») : elle suit les jambes en marchant au lieu d'être traversée.
def add_dress(mesh, name, spec, tools):
    import bmesh, math
    robe = spec["robe"]
    parts = tools["islands"](mesh, name)
    cx, top, neck = tools["classify"](parts)
    mats = mesh.data.materials
    skin = next(i for i, m in enumerate(mats) if m.name.split(".")[0] == "Skin")
    top_mat = next(m for m in mats if m.name.split(".")[0] == name + "_Haut")
    jupe = top_mat.copy()
    jupe.name = name + "_Jupe"
    mats.append(jupe)
    jupe_index = len(mats) - 1
    leg_verts = set()
    hips = [p for p in parts if p["role"] == "bassin"]
    for p in parts:
        if p["role"] == "jambe" and "Bas" in p["kinds"]:
            leg_verts.update(p["verts"])
    for poly in mesh.data.polygons:
        if all(v in leg_verts for v in poly.vertices):
            poly.material_index = skin
    # La taille de la jupe : celle du bassin (pièce « Bas » du milieu), un peu plus large.
    half_x = max((p["high"].x - p["low"].x) * 0.5 for p in hips) + 0.012
    half_y = max((p["high"].y - p["low"].y) * 0.5 for p in hips) + 0.012
    center_x = sum(p["center"].x for p in hips) / len(hips)
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    sides = robe["cotes"]
    heights = [robe["haut"], robe["haut"] - 0.08, (robe["haut"] + robe["ourlet"]) * 0.5, robe["ourlet"]]
    rings = {"out": [], "in": []}
    for level, z in enumerate(heights):
        t = (robe["haut"] - z) / (robe["haut"] - robe["ourlet"])
        # Évasée en douceur (plus vers le bas), un peu plus profonde devant et derrière pour les genoux.
        flare = 1.0 + (robe["evase"] - 1.0) * (t ** 1.3)
        for shell, inset in (("out", 0.0), ("in", robe["epaisseur"])):
            ring = []
            for index in range(sides):
                angle = math.tau * index / sides
                rx = half_x * flare - inset
                ry = half_y * flare * (1.0 + 0.12 * t) - inset
                ring.append(bm.verts.new((center_x + math.cos(angle) * rx, math.sin(angle) * ry, z)))
            rings[shell].append(ring)
    def quad(a, b, c, d):
        face = bm.faces.new((a, b, c, d))
        face.material_index = jupe_index
        face.smooth = True
    for level in range(len(heights) - 1):
        for index in range(sides):
            nxt = (index + 1) % sides
            o0, o1 = rings["out"][level], rings["out"][level + 1]
            i0, i1 = rings["in"][level], rings["in"][level + 1]
            quad(o0[index], o1[index], o1[nxt], o0[nxt])
            quad(i0[nxt], i1[nxt], i1[index], i0[index])
    for level in (0, len(heights) - 1):
        o, i = rings["out"][level], rings["in"][level]
        for index in range(sides):
            nxt = (index + 1) % sides
            if level == 0:
                quad(o[index], o[nxt], i[nxt], i[index])
            else:
                quad(o[nxt], o[index], i[index], i[nxt])
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f.material_index == jupe_index])
    bm.to_mesh(mesh.data)
    bm.free()
    mesh.data.update()
    print("ROBE", name, "jambes nues", len(leg_verts), "jupe", round(half_x, 3), round(half_y, 3), "de", robe["haut"], "à", robe["ourlet"])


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
        if "robe" in spec:
            add_dress(mesh, name, spec, tools)
        print("ADULTE", name, "depuis", spec["source"], {k: round(v, 3) for k, v in sizes.items()}, "taille", [round(d, 3) for d in mesh.dimensions])
        if export_files:
            export(name, mesh)
        results[name] = mesh
    return results


if os.environ.get("ORBMEKA_SANS_EXPORT") != "1":
    run()
