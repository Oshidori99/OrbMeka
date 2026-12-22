# OrbMeka 0.0.9.35 (#388, choix de l'utilisateur du 22.12 : piste 1, « blanc, petites touffes aux joues » ; fourrure entre
# A et B, vers 80 000 triangles) : Nekoshi, le chat céleste, refait en entier (avant : brioche.py, dérivé du personnage).
# Un petit céleste très mignon : grosse tête, grands yeux ambre, étoile d'or au front, petit corps rond, vraies pattes
# courtes avec leurs coussinets, touffes au bout des oreilles, queue au bout gris, une tache brune et une grise ; couronne
# d'or plus large. Tout original.
#
# Le dossier nekoshi/ : formes.py (surfaces fondues ensemble), modele.py (ses formes et ses couleurs), squelette.py (poses,
# pattes calculées), animations.py (15 animations), fourrure.py (coques de poils courts), couronne.py (couronne, coussin,
# bâton), assemblage.py (pièces dans Blender), apercu.py (images d'essai).
#
# Résultat : assets/animals/brioche.glb (pièces Brioche, Poils, Couronne, Coussin, Baton ; le personnage jouable prend le
# même), brioche_loin.glb (Assis, Court : simples, sans poils), poils.png (l'image des brins), et le .blend (hors du dépôt).
# Portrait : portraits.py (ORBMEKA_PORTRAITS=brioche).
# Lancer, sans fenêtre (environ 40 s) :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\nekoshi.py
import math, os, sys, time
ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(ICI, "nekoshi"), ICI]
import bpy, bmesh
import numpy as np
from mathutils import Vector
import ecureuil as E
import modele as M, squelette as Q, animations as A, fourrure as F, assemblage as G

FPS = 30
BLEND = os.environ.get("ORBMEKA_BLEND_NEKOSHI", os.path.join(os.path.dirname(E.GAME), "Blender", "nekoshi.blend"))
LOIN = 0.11     # part des triangles du corps gardée au loin


def squelette(scene):
    data = bpy.data.armatures.new("Nekoshi_os")
    rig = bpy.data.objects.new("Nekoshi_squelette", data)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name in M.NOMS:
        bone = data.edit_bones.new(name)
        bone.head = Vector(M.TETES[name])
        bone.tail = Vector(M.TETES[name]) + Vector((0.0, 0.0, 0.05))
        bone.align_roll(Vector((0.0, -1.0, 0.0)))
    for name in M.NOMS:
        if M.PARENTS[name]:
            data.edit_bones[name].parent = data.edit_bones[M.PARENTS[name]]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def lier(obj, rig, w):
    """Quatre os au plus par sommet (comme dans le jeu), leurs poids ramenés à 1."""
    keep = np.argsort(-w, axis=1)[:, :4]
    kept = np.zeros_like(w)
    np.put_along_axis(kept, keep, np.take_along_axis(w, keep, axis=1), axis=1)
    kept[kept < 0.004] = 0.0
    kept /= kept.sum(axis=1, keepdims=True)
    for index, name in enumerate(M.NOMS):
        group = obj.vertex_groups.new(name=name)
        column = kept[:, index]
        for v in np.nonzero(column)[0]:
            group.add([int(v)], float(column[v]), "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Squelette", "ARMATURE").object = rig
    return kept


def canaux(rig, pose):
    """Pose → canaux Blender de chaque os (déplacement, rotation, échelle dans l'espace de l'os)."""
    monde = pose.monde()
    made = {}
    for name in M.NOMS:
        rest = rig.data.bones[name].matrix_local
        parent = M.PARENTS[name]
        relative = (monde[parent].inverted_safe() @ monde[name]) if parent else monde[name]
        made[name] = (rest.inverted() @ relative @ rest).decompose()
    return made


def creer_actions(rig):
    rig.animation_data_create()
    actions = {}
    for name, seconds, func in A.ANIMATIONS:
        count = int(round(seconds * FPS))
        frames = [canaux(rig, func(seconds * index / count)) for index in range(count)]
        frames.append(frames[0])
        action = bpy.data.actions.new(name)
        slot = action.slots.new(id_type="OBJECT", name=rig.name)
        bag = action.layers.new("Couche").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
        for bone in M.NOMS:
            turns = []
            for frame in frames:
                turn = frame[bone][1].copy()
                if turns and turn.dot(turns[-1]) < 0.0:
                    turn.negate()
                turns.append(turn)
            for path, size, values in (("location", 3, [f[bone][0] for f in frames]), ("rotation_quaternion", 4, turns),
                                       ("scale", 3, [f[bone][2] for f in frames])):
                for index in range(size):
                    curve = bag.fcurves.new('pose.bones["%s"].%s' % (bone, path), index=index, group_name=bone)
                    curve.keyframe_points.add(len(frames))
                    flat = []
                    for at, value in enumerate(values):
                        flat.extend((float(at), float(value[index])))
                    curve.keyframe_points.foreach_set("co", flat)
                    for point in curve.keyframe_points:
                        point.interpolation = "LINEAR"
                    curve.update()
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        actions[name] = action
    return actions


def jouer(rig, action):
    data = rig.animation_data
    for track in data.nla_tracks:
        track.mute = True
    data.action = action
    if action is not None:
        data.action_slot = action.slots[0]
    else:
        for pb in rig.pose.bones:
            pb.location, pb.rotation_quaternion, pb.scale = (0.0, 0.0, 0.0), (1.0, 0.0, 0.0, 0.0), (1.0, 1.0, 1.0)


def points_poses(obj):
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    got = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", got)
    evaluated.to_mesh_clear()
    return got.reshape(-1, 3)


def verifier(rig, body, points, w):
    """Blender pose-t-il comme le calcul ? Rien ne s'enfonce dans le sol de plus de 4,5 cm (les cuisses, couché)."""
    worst, bas = 0.0, {}
    for name, seconds, func in A.ANIMATIONS:
        jouer(rig, bpy.data.actions[name])
        count = int(round(seconds * FPS))
        for frame in (0, count // 3, 2 * count // 3):
            bpy.context.scene.frame_set(frame)
            got = points_poses(body)
            worst = max(worst, float(np.abs(got - Q.appliquer(points, w, func(seconds * frame / count).monde())).max()))
            bas[name] = min(bas.get(name, 1.0), float(got[:, 2].min()))
    jouer(rig, None)
    print("VERIF poses : écart %.6f m ; plus bas : %s" % (worst, ", ".join("%s %.3f" % b for b in bas.items())))
    if worst > 2e-3 or min(bas.values()) < -0.045:
        raise SystemExit("nekoshi.py : poses fausses ou sous le sol")


def loin(name, rig, pieces, action, frame, scene, corps):
    """Une pose figée, allégée : le corps et la couronne simplifiés, les pièces cachées retirées."""
    jouer(rig, action)
    scene.frame_set(frame)
    made = []
    for obj in pieces:
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        copy = bpy.data.objects.new(name + "_" + obj.name, mesh)
        scene.collection.objects.link(copy)
        copy.vertex_groups.clear()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-9], context="FACES")
        bm.verts.ensure_lookup_table()
        group = copy.vertex_groups.new(name="Allege")
        bm.to_mesh(mesh)
        bm.free()
        # Le corps s'allège, le visage (après « corps ») garde ses points.
        ratio = LOIN if obj.name == "Brioche" else (0.13 if obj.name == "Couronne" else 0.4)
        if obj.name == "Brioche":
            group.add(list(range(min(corps, len(mesh.vertices)))), 1.0, "REPLACE")
        else:
            group.add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
        decimate = copy.modifiers.new("Alleger", "DECIMATE")
        decimate.ratio = ratio
        decimate.vertex_group = "Allege"
        bpy.context.view_layer.objects.active = copy
        bpy.ops.object.modifier_apply(modifier=decimate.name)
        copy.vertex_groups.clear()
        made.append(copy)
    jouer(rig, None)
    for other in scene.objects:
        other.select_set(other in made)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.join()
    made[0].name = made[0].data.name = name
    print("LOIN : %s %d triangles" % (name, sum(len(p.vertices) - 2 for p in made[0].data.polygons)))
    return made[0]


def exporter(path, objects, animated):
    for other in bpy.context.scene.objects:
        other.select_set(other in objects)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_texcoords=animated, export_normals=True, export_tangents=False, export_materials="EXPORT",
                              export_vertex_color="MATERIAL", export_all_vertex_colors=False, export_skins=animated,
                              export_animations=animated, export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True,
                              export_anim_single_armature=True, export_reset_pose_bones=True, export_morph=False,
                              export_cameras=False, export_lights=False, export_extras=False)


def matiere_export():
    """« Poils » dans le fichier : couleur et alpha des sommets (le jeu met sa matière : scripts/animals/animal_fur.gd)."""
    mat = bpy.data.materials.new("Poils")
    tree = E.arbre(mat)
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    colors = tree.nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Couleur"
    tree.links.new(colors.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(colors.outputs["Alpha"], bsdf.inputs["Alpha"])
    return mat


def executer():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    d = G.donnees()
    pieces = G.pieces(scene, d)
    par_nom = {o.name: o for o in pieces}
    body = par_nom["Brioche"]
    rig = squelette(scene)
    kept = {o.name: lier(o, rig, w) for o, w in zip(pieces, G.poids_des_pieces(pieces, d))}
    print("MODELE : %d triangles, %d os (%.0f s)" % (sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in pieces if o.name != "Baton"), len(M.NOMS), time.time() - t0))
    actions = creer_actions(rig)
    verifier(rig, body, d["peau"][0], kept["Brioche"])
    seen = [body, par_nom["Couronne"], par_nom["Coussin"]]
    far = [loin("Assis", rig, seen, actions["assis"], 0, scene, d["corps"]), loin("Court", rig, seen, actions["trot"], 4, scene, d["corps"])]
    out = os.path.join(E.GAME, "assets", "animals")
    F.ecrire(os.path.join(out, "poils.png"), F.image(256))
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    scene.frame_set(0)
    avant = par_nom["Poils"].data.materials[0]
    par_nom["Poils"].data.materials[0] = matiere_export()
    exporter(os.path.join(out, "brioche.glb"), [rig] + pieces, True)
    exporter(os.path.join(out, "brioche_loin.glb"), far, False)
    par_nom["Poils"].data.materials[0] = avant
    for name in ("brioche.glb", "brioche_loin.glb", "poils.png"):
        print("FICHIER %s %d Ko" % (name, os.path.getsize(os.path.join(out, name)) // 1024))
    if os.path.isdir(os.path.dirname(BLEND)):
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    print("TOTAL %.0f s" % (time.time() - t0))


if __name__ == "__main__":
    executer()
