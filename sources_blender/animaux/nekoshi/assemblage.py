# Nekoshi, pièce par pièce, dans Blender : « Brioche » (la peau, le visage, les coussinets : couleurs dans les sommets),
# « Poils » (la fourrure en coques, fourrure.py), « Couronne » et « Coussin », « Baton » (couronne.py).
import numpy as np
import bpy
import ecureuil as E
import modele as M
import fourrure as F
import couronne as K


def lineaire(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def donnees(pas=0.0125, couches=None):
    m, corps = M.construire("blanc", pas)
    p, n, c, w, f = m.tout()
    carres = [q for q in f if max(q) < corps]
    # La peau nue (autour des yeux, museau) de la même clarté que les poils vus de loin : pas de halo.
    peau = c.copy()
    peau[:corps] *= 0.945
    return {"peau": (p, n, peau, w, f), "corps": corps, "poils": F.coques(p[:corps], n[:corps], c[:corps], w[:corps], carres, couches)}


def objet(scene, nom, p, n, c, faces, mat, uv=None):
    mesh = bpy.data.meshes.new(nom)
    mesh.from_pydata([tuple(q) for q in p], [], [tuple(int(i) for i in q) for q in faces])
    mesh.shade_smooth()
    rgba = np.concatenate([lineaire(c[:, :3]), c[:, 3:4] if c.shape[1] > 3 else np.ones((len(c), 1))], axis=1)
    layer = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", rgba.ravel())
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = 0
    if uv is not None:
        mesh.uv_layers.new(name="UV").data.foreach_set("uv", np.asarray(uv).reshape(-1, 2).ravel())
    mesh.normals_split_custom_set_from_vertices([tuple(q) for q in n])
    mesh.materials.append(mat)
    o = bpy.data.objects.new(nom, mesh)
    scene.collection.objects.link(o)
    return o


def matiere_poils():
    """Pour Blender seulement (portraits, aperçus) : la même règle que dans le jeu (alpha de l'image × alpha du sommet > 0,5)."""
    cote = 256
    img = bpy.data.images.new("Poils", cote, cote, alpha=True)
    img.pixels[:] = F.image(cote)[::-1].ravel()
    img.pack()
    mat = bpy.data.materials.new("Poils")
    tree = E.arbre(mat)
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    colors = tree.nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Couleur"
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    mix = tree.nodes.new("ShaderNodeVectorMath")
    mix.operation = "MULTIPLY"
    tree.links.new(colors.outputs["Color"], mix.inputs[0])
    tree.links.new(tex.outputs["Color"], mix.inputs[1])
    tree.links.new(mix.outputs[0], bsdf.inputs["Base Color"])
    times = tree.nodes.new("ShaderNodeMath")
    times.operation = "MULTIPLY"
    tree.links.new(colors.outputs["Alpha"], times.inputs[0])
    tree.links.new(tex.outputs["Alpha"], times.inputs[1])
    cut = tree.nodes.new("ShaderNodeMath")
    cut.operation = "GREATER_THAN"
    cut.inputs[1].default_value = 0.5
    tree.links.new(times.outputs[0], cut.inputs[0])
    tree.links.new(cut.outputs[0], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return mat


def pieces(scene, d, poil=True):
    mat = E.matiere()
    p, n, c, w, f = d["peau"]
    made = [objet(scene, "Brioche", p, n, c, f, mat)]
    crown, cushion = K.couronne_neuve(scene)
    staff = K.baton(scene)
    for o in (crown, cushion, staff):
        o.data.materials.clear()
        o.data.materials.append(mat)
        made.append(o)
    if poil:
        pp, pn, pc, pw, pf, pu = d["poils"]
        made.append(objet(scene, "Poils", pp, pn, pc, pf, matiere_poils(), pu))
    for o in made:
        print("PIECE %-9s %6d triangles, %6d sommets" % (o.name, sum(len(q.vertices) - 2 for q in o.data.polygons), len(o.data.vertices)))
    return made


def poids_des_pieces(made, d):
    """Les poids de chaque pièce : un tableau (sommets × os)."""
    found = []
    for o in made:
        if o.name == "Brioche":
            found.append(d["peau"][3])
        elif o.name == "Poils":
            found.append(d["poils"][3])
        else:
            w = np.zeros((len(o.data.vertices), len(M.NOMS)))
            w[:, M.NOMS.index("AvPatte.D" if o.name == "Baton" else "Tete")] = 1.0
            found.append(w)
    return found
