# OrbMeka 0.0.8.69 : découpe les sons téléchargés (CC0) en clips courts, mono, 32 kHz, OGG Vorbis.
# Usage : py -I tools/sons/decouper_sons.py <dossier des téléchargements> <dossier de sortie>
# Ensuite, chaque fichier va dans son thème : assets/sounds/effets/<thème>/ (liste : FOLDERS de scripts/sounds/game_sounds.gd).
# Sources (toutes en CC0, voir assets/sounds/CREDITS.txt), chacune dans son dossier : kenney/x (Impact Sounds),
# oga_fantozzi/x (Fantozzi's Footsteps, fichiers .flac), bsb_<numéro>/<numéro>.ogg (BigSoundBank).
# Modules : numpy, scipy, soundfile.
import os
import sys
from math import gcd

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

SOURCE, OUT = sys.argv[1], sys.argv[2]
# 0.0.8.86 : un 3e argument (ex. « armes ») ne refait que ce lot (les autres sources ne sont pas nécessaires).
ONLY = sys.argv[3] if len(sys.argv) > 3 else ""
SECTION = ""
RATE = 32000


def skipped():
    return ONLY != "" and SECTION != ONLY
os.makedirs(OUT, exist_ok=True)


def load(path):
    if skipped():
        return np.zeros(RATE, dtype=np.float64)
    data, rate = sf.read(os.path.join(SOURCE, path), always_2d=True)
    mono = data.mean(axis=1)
    if rate != RATE:
        g = gcd(RATE, rate)
        mono = resample_poly(mono, RATE // g, rate // g)
    return mono.astype(np.float64)


def envelope(mono, seconds):
    win = max(1, int(RATE * seconds))
    return np.sqrt(np.convolve(mono ** 2, np.ones(win) / win, mode="same"))


def fade(clip, start=0.003, end=0.03):
    clip = clip.copy()
    a = min(len(clip) // 2, int(RATE * start))
    b = min(len(clip) // 2, int(RATE * end))
    if a > 0:
        clip[:a] *= np.linspace(0.0, 1.0, a)
    if b > 0:
        clip[-b:] *= np.linspace(1.0, 0.0, b)
    return clip


def level(clip, target):
    """Met le passage le plus fort (0,1 s) au niveau voulu, sans dépasser 0,95."""
    env = envelope(clip, min(0.1, len(clip) / RATE))
    loud = env.max()
    if loud <= 0:
        return clip
    clip = clip * (target / loud)
    peak = np.abs(clip).max()
    if peak > 0.95:
        clip = clip * (0.95 / peak)
    return clip


def trim(mono, limit, quiet=0.008):
    """Le son sans le silence du début ni la queue trop faible, « limit » secondes au plus."""
    env = envelope(mono, 0.008)
    high = env.max()
    loud = np.flatnonzero(env > high * quiet)
    if len(loud) == 0:
        return mono
    first = max(0, loud[0] - int(RATE * 0.004))
    last = min(len(mono), loud[-1] + int(RATE * 0.02))
    return mono[first:min(last, first + int(RATE * limit))]


def events(mono, count, before, after, apart, skip_loudest=0, low_part=0.04):
    """Les « count » événements les plus nets d'une longue prise : autour des sommets du volume, écartés d'au moins
    « apart » secondes ; chacun de « before » s avant son sommet à « after » s après (moins si le son retombe avant)."""
    smooth = envelope(mono, 0.04)
    order = np.argsort(smooth)[::-1]
    gap = int(RATE * apart)
    peaks = []
    taken = np.zeros(len(mono), dtype=bool)
    for index in order:
        if smooth[index] < smooth.max() * 0.2:
            break
        if taken[index]:
            continue
        peaks.append(index)
        taken[max(0, index - gap):index + gap] = True
        if len(peaks) >= count + skip_loudest + 6:
            break
    peaks = sorted(peaks, key=lambda i: -smooth[i])[skip_loudest:skip_loudest + count]
    peaks.sort()
    fine = envelope(mono, 0.008)
    clips = []
    for peak in peaks:
        low = fine[peak] * low_part
        start = peak
        floor = max(0, peak - int(RATE * before))
        while start > floor and fine[start] > low:
            start -= 1
        start = max(floor, start - int(RATE * 0.004))
        end = peak
        ceiling = min(len(mono), peak + int(RATE * after))
        quiet_run = 0
        while end < ceiling:
            quiet_run = quiet_run + 1 if fine[end] < low else 0
            if quiet_run > int(RATE * 0.08):
                break
            end += 1
        clips.append((start / RATE, mono[start:end]))
    return clips


made = []


def save(name, index, clip, target, fade_out=0.03):
    if skipped():
        return
    clip = level(fade(clip, 0.003, fade_out), target)
    path = os.path.join(OUT, "%s_%d.ogg" % (name, index))
    sf.write(path, clip.astype(np.float32), RATE, format="OGG", subtype="VORBIS")
    made.append((name, index, len(clip) / RATE, os.path.getsize(path)))


def whole(name, paths, limit, target, fade_out=0.03):
    for index, path in enumerate(paths, 1):
        save(name, index, trim(load(path), limit), target, fade_out)


def cut(name, path, count, before, after, apart, target, fade_out=0.04, skip_loudest=0, first_index=1, low_part=0.04):
    if skipped():
        return count
    clips = events(load(path), count, before, after, apart, skip_loudest, low_part)
    for index, (at, clip) in enumerate(clips, first_index):
        print("   %s_%d : pris à %.2f s de %s" % (name, index, at, path))
        save(name, index, clip, target, fade_out)
    return len(clips)


K = "kenney/x/"
F = "oga_fantozzi/x/"
STEP, HIT, DIG, PUT = 0.14, 0.26, 0.2, 0.18
# Pas
whole("pas_herbe", [K + "footstep_grass_%03d.ogg" % i for i in range(5)], 0.45, STEP, 0.08)
whole("pas_neige", [K + "footstep_snow_%03d.ogg" % i for i in range(5)], 0.4, STEP, 0.06)
whole("pas_terre", [K + "footstep_carpet_%03d.ogg" % i for i in range(5)], 0.3, STEP, 0.04)
whole("pas_pierre", [F + "Fantozzi-Stone%s.flac" % s for s in ("L1", "R1", "L2", "R2", "L3", "R3")], 0.35, STEP, 0.05)
whole("pas_sable", [F + "Fantozzi-Sand%s.flac" % s for s in ("L1", "R1", "L2", "R2", "L3", "R3")], 0.42, STEP, 0.06)
cut("pas_gravier", "bsb_0510/0510.ogg", 5, 0.08, 0.3, 0.45, STEP, 0.06)
cut("pas_aiguilles", "bsb_1301/1301.ogg", 5, 0.06, 0.3, 0.6, STEP, 0.06, skip_loudest=2)
cut("pas_eau", "bsb_0690/0690.ogg", 5, 0.08, 0.42, 0.9, STEP, 0.12, skip_loudest=3, low_part=0.02)
# Atterrir, plouf
for index, number in enumerate(("1839", "1840", "1837"), 1):
    cut("atterrir", "bsb_%s/%s.ogg" % (number, number), 1, 0.05, 0.4, 0.5, HIT, 0.08, first_index=index)
cut("plouf", "bsb_1519/1519.ogg", 1, 0.05, 1.1, 1.0, HIT, 0.3, low_part=0.008)
# Terrain
cut("creuser_terre", "bsb_1305/1305.ogg", 5, 0.15, 0.55, 1.2, DIG, 0.12, skip_loudest=2, low_part=0.01)
cut("casser_pierre", "bsb_1022/1022.ogg", 5, 0.03, 0.42, 0.6, DIG, 0.1, skip_loudest=1)
whole("poser_terre", [K + "impactSoft_medium_%03d.ogg" % i for i in range(5)], 0.2, PUT, 0.03)
whole("poser_pierre", [K + "impactGeneric_light_%03d.ogg" % i for i in range(5)], 0.2, PUT, 0.03)
# Coups
cut("coup_hache", "bsb_0536/0536.ogg", 5, 0.03, 0.38, 0.8, HIT, 0.08)
count = cut("casser_bois", "bsb_1299/1299.ogg", 4, 0.02, 0.28, 0.3, HIT, 0.06)
cut("casser_bois", "bsb_1300/1300.ogg", 1, 0.02, 0.4, 0.5, HIT, 0.08, first_index=count + 1)
whole("coup_pioche", [K + "impactMining_%03d.ogg" % i for i in range(5)], 0.55, HIT, 0.15)
whole("frapper_pierre", [K + "footstep_concrete_%03d.ogg" % i for i in range(5)], 0.12, PUT, 0.02)


# --- 0.0.8.70 : arbres, feu, eau ---
def loop(name, path, start, seconds, target, blend=0.6):
    """Une boucle sans couture : « seconds » secondes prises à « start », dont la fin se fond dans le début."""
    if skipped():
        return
    mono = load(path)
    first = int(RATE * start)
    length = int(RATE * seconds)
    mix = int(RATE * blend)
    part = mono[first:first + length + mix]
    if len(part) < length + mix:
        raise SystemExit("prise trop courte pour la boucle " + name)
    out = part[:length].copy()
    rise = np.sqrt(np.linspace(0.0, 1.0, mix))
    out[:mix] = out[:mix] * rise + part[length:length + mix] * rise[::-1]
    env = np.sqrt(np.mean(out ** 2))
    out = out * (target / env)
    peak = np.abs(out).max()
    if peak > 0.95:
        out = out * (0.95 / peak)
    path_out = os.path.join(OUT, name + ".ogg")
    sf.write(path_out, out.astype(np.float32), RATE, format="OGG", subtype="VORBIS", compression_level=0.75)
    made.append((name, 0, seconds, os.path.getsize(path_out)))


cut("arbre_craque", "oga_creak/tree_creak.ogg", 3, 0.35, 0.9, 1.6, DIG, 0.25, low_part=0.01)
cut("arbre_tombe", "oga_treefall/chop-tree-fall.ogg", 1, 0.2, 1.4, 1.0, HIT, 0.4, low_part=0.006)
whole("tronc_tombe", [K + "impactWood_heavy_%03d.ogg" % i for i in range(5)], 0.35, HIT, 0.08)
whole("branche_tombe", [K + "impactWood_light_%03d.ogg" % i for i in range(5)], 0.3, PUT, 0.06)
count = cut("feuilles", "bsb_1814/1814.ogg", 3, 0.2, 0.5, 0.8, STEP, 0.2, low_part=0.02)
cut("feuilles", "bsb_1815/1815.ogg", 2, 0.2, 0.5, 1.5, STEP, 0.2, first_index=count + 1, low_part=0.02)
cut("feu_allume", "bsb_1340/1340.ogg", 1, 0.12, 1.0, 1.0, DIG, 0.4, low_part=0.01)
whole("feu_eteint", ["bsb_1694/1694.ogg", "bsb_1695/1695.ogg"], 1.1, DIG, 0.3)
whole("feu_nourrir", [K + "impactWood_medium_%03d.ogg" % i for i in range(3)], 0.35, PUT, 0.08)
loop("feu_boucle", "bsb_2857/2857.ogg", 6.0, 8.0, 0.11)
loop("torche_boucle", "bsb_3322/3322.ogg", 5.0, 5.0, 0.09)
loop("eau_riviere", "bsb_3138/3138.ogg", 12.0, 8.0, 0.1)
loop("eau_lac", "bsb_0192/0192.ogg", 3.0, 7.0, 0.08, 0.8)

# --- 0.0.8.72 : inventaire et carnet (« RPG sounds », Kenney, CC0 : kenney_rpg/x) ---
R = "kenney_rpg/x/"
UI = 0.12
whole("inventaire_ouvrir", [R + "cloth1.ogg", R + "cloth2.ogg"], 0.6, UI, 0.12)
whole("inventaire_fermer", [R + "cloth3.ogg", R + "cloth4.ogg"], 0.6, UI, 0.12)
whole("objet_prendre", [R + "handleSmallLeather.ogg", R + "handleSmallLeather2.ogg", R + "beltHandle1.ogg"], 0.35, UI, 0.08)
whole("objet_poser", [R + "bookPlace1.ogg", R + "bookPlace2.ogg", R + "bookPlace3.ogg", R + "dropLeather.ogg"], 0.3, UI, 0.06)
whole("objet_jeter", [R + "clothBelt.ogg", R + "clothBelt2.ogg"], 0.45, UI, 0.1)
whole("carnet_ouvrir", [R + "bookOpen.ogg"], 0.7, UI, 0.12)
whole("carnet_fermer", [R + "bookClose.ogg"], 0.5, UI, 0.08)
whole("carnet_page", [R + "bookFlip1.ogg", R + "bookFlip2.ogg", R + "bookFlip3.ogg"], 0.5, UI, 0.1)

# --- 0.0.8.76 : les gestes (manger, fabriquer) ; BigSoundBank (CC0) et Impact Sounds (Kenney, CC0) ---
GESTE = 0.16
count = cut("croquer", "bsb_1113/1113.ogg", 1, 0.02, 0.25, 0.5, GESTE, 0.06)
cut("croquer", "bsb_3081/3081.ogg", 2, 0.02, 0.25, 0.3, GESTE, 0.06, first_index=count + 1)
cut("casser_coque", "bsb_0050/0050.ogg", 3, 0.02, 0.3, 1.0, 0.2, 0.08)
cut("ecorcer", "bsb_1601/1601.ogg", 4, 0.1, 0.4, 0.8, 0.13, 0.1, low_part=0.02)
whole("serrer_lien", ["bsb_3420/3420.ogg", "bsb_3421/3421.ogg", "bsb_1818/1818.ogg"], 0.6, 0.12, 0.1)
whole("tresser", ["bsb_1811/1811.ogg", "bsb_1812/1812.ogg", "bsb_1813/1813.ogg"], 0.5, 0.1, 0.12)
count = cut("fendre", "bsb_1488/1488.ogg", 4, 0.01, 0.2, 0.3, 0.2, 0.05)
whole_start = count + 1
save("fendre", whole_start, trim(load("bsb_1588/1588.ogg"), 0.3), 0.2, 0.05)
whole("assembler", [K + "impactWood_medium_003.ogg", K + "impactWood_medium_004.ogg"] + [K + "impactPlank_medium_%03d.ogg" % i for i in range(3)], 0.3, PUT, 0.06)

# --- 0.0.8.77 : nage, sous l'eau, grottes ; BigSoundBank et OpenGameArt (« 40 CC0 water / splash / slime SFX »,
# rubberduck : oga_eau40/x ; « Bubble Sound Effects », BMacZero : oga_bulles), tous en CC0 ---
W = "oga_eau40/x/"
whole("nage", [W + "splash_%02d.ogg" % i for i in (6, 9, 10, 14, 15)], 0.6, 0.13, 0.1)
whole("plonger", ["bsb_3427/3427.ogg", "bsb_3428/3428.ogg"], 0.9, 0.16, 0.2)
count = cut("emerger", "bsb_1529/1529.ogg", 1, 0.02, 0.6, 1.0, 0.14, 0.15, low_part=0.01)
cut("emerger", "bsb_1530/1530.ogg", 1, 0.02, 0.6, 1.0, 0.14, 0.15, first_index=count + 1, low_part=0.01)
whole("sortir_eau", [W + "splash_03.ogg", W + "splash_13.ogg"], 1.0, 0.1, 0.25)
whole("bulles", ["oga_bulles/bubbles-single%d.wav" % i for i in (1, 2, 3)] + [W + "bubble_%02d.ogg" % i for i in (1, 2, 3)], 0.8, 0.12, 0.12)
count = cut("goutte", "bsb_1384/1384.ogg", 4, 0.01, 0.35, 0.6, 0.14, 0.12, low_part=0.02)
cut("goutte", "bsb_1385/1385.ogg", 2, 0.01, 0.35, 0.6, 0.14, 0.12, first_index=count + 1, low_part=0.02)
loop("sous_eau", "bsb_3430/3430.ogg", 10.0, 8.0, 0.1)
loop("grotte", "bsb_2135/2135.ogg", 10.0, 10.0, 0.08, 0.8)

# 0.0.8.80 (#282, #284) : feuillage des arbres (le traverser, tomber dedans) et récolte (tirer les tiges, arracher, liane).
cut("feuillage", "bsb_1816/1816.ogg", 5, 0.08, 0.55, 1.2, 0.13, 0.15, low_part=0.02)
count = cut("chute_feuillage", "bsb_1843/1843.ogg", 2, 0.05, 0.85, 1.5, 0.2, 0.3, low_part=0.02)
cut("chute_feuillage", "bsb_1844/1844.ogg", 1, 0.05, 0.85, 1.5, 0.2, 0.3, first_index=count + 1, low_part=0.02)
cut("tirer_tiges", "bsb_0855/0855.ogg", 5, 0.04, 0.3, 0.6, 0.12, 0.08, low_part=0.02)
cut("arracher", "bsb_0986/0986.ogg", 5, 0.02, 0.25, 0.6, 0.15, 0.06, skip_loudest=2)
cut("arracher_liane", "bsb_0990/0990.ogg", 2, 0.03, 0.7, 1.5, 0.15, 0.2)

# --- 0.0.8.86 (l'utilisateur : sons des armes « pas si bien ») : enregistrements BigSoundBank (CC0) au lieu des sons
# fabriqués : souffle d'un long bâton et d'un gros bambou (n° 1797, 1798), épieu lancé (n° 573), pointe qui se plante
# (n° 548, flèche dans une cible de paille), bois sec qui claque, pour la pierre (n° 1489). ---
SECTION = "armes"
whole("souffle_arme", ["bsb_1797/1797.ogg", "bsb_1798/1798.ogg"], 0.5, 0.16, 0.12)
cut("lancer", "bsb_0573/0573.ogg", 3, 0.25, 0.45, 1.2, 0.16, 0.15, low_part=0.02)
cut("epieu_plante", "bsb_0548/0548.ogg", 4, 0.02, 0.3, 0.5, 0.2, 0.08)
cut("epieu_pierre", "bsb_1489/1489.ogg", 4, 0.005, 0.18, 0.3, 0.18, 0.05)

# --- 0.0.8.89 (#291, #292) : se faire mal, doux et sans cri (un sac de toile jeté au sol, n° 576), l'ortie qui pique (un
# petit bout de velcro, n° 629), le manche d'un outil qui casse (brindilles cassées, n° 1300 et 1299, coupées plus longues que casser_bois),
# le filet d'un sac qui se déchire (tissu déchiré, n° 13). ---
SECTION = "vie"
cut("mal", "bsb_0576/0576.ogg", 4, 0.02, 0.35, 0.6, 0.18, 0.08)
cut("piqure", "bsb_0629/0629.ogg", 4, 0.02, 0.16, 0.8, 0.1, 0.05)
count = cut("outil_casse", "bsb_1300/1300.ogg", 1, 0.02, 0.35, 0.15, 0.2, 0.08)
cut("outil_casse", "bsb_1299/1299.ogg", 2, 0.03, 0.5, 0.3, 0.2, 0.12, first_index=count + 1)
cut("sac_casse", "bsb_0013/0013.ogg", 3, 0.05, 0.7, 1.0, 0.16, 0.15, low_part=0.02)

# --- 0.0.9.4 (demande de l'utilisateur) : un écureuil qui grignote (un vrai rat qui grignote des céréales, n° 185) et son
# petit cri content (un poussin qui piaille, n° 672 : piaillements courts, un peu plus aigus et adoucis). ---
SECTION = "ecureuils"
cut("grignoter", "bsb_0185/0185.ogg", 4, 0.03, 0.4, 0.9, 0.12, 0.1, low_part=0.02)


def soft_chirp(clip, factor=1.12, cutoff=5500.0):
    """Un peu plus aigu (joué plus vite) et adouci (les aigus durs retirés au-dessus de « cutoff » Hz)."""
    from scipy.signal import butter, sosfiltfilt
    shorter = resample_poly(clip, 100, int(round(100 * factor)))
    sos = butter(4, cutoff, btype="low", fs=RATE, output="sos")
    return sosfiltfilt(sos, shorter)


if not skipped():
    for index, (at, clip) in enumerate(events(load("bsb_0672/0672.ogg"), 4, 0.01, 0.22, 0.5, low_part=0.05), 1):
        print("   ecureuil_content_%d : pris à %.2f s de bsb_0672/0672.ogg" % (index, at))
        save("ecureuil_content", index, soft_chirp(clip), 0.09, 0.06)

# --- 0.0.9.7 (#249 « Nature vivante ») : enregistrements BigSoundBank (CC0) : chants d'oiseaux (rouge-gorge n° 1670,
# merle n° 3486, fauvette à tête noire n° 3466), chouette hulotte (n° 1763, 1764), rossignol
# (n° 3086, 3088), grillons la nuit en boucle (n° 3185), grillon des champs le jour (n° 1020), envol (n° 2891), et le
# cri du rat démon (un lérot, n° 1073). ---
SECTION = "nature"


def part(name, index, path, start, seconds, target, fade_out=0.3):
    """Un passage choisi à la main (« start » secondes, « seconds » de long)."""
    if skipped():
        return
    mono = load(path)
    save(name, index, mono[int(RATE * start):int(RATE * (start + seconds))], target, fade_out)


whole("oiseau_chant", ["bsb_1670/1670.ogg", "bsb_3486/3486.ogg", "bsb_3466/3466.ogg"], 6.0, 0.1, 0.4)
part("oiseau_chant", 4, "bsb_3486/3486.ogg", 0.2, 1.3, 0.1)
part("chouette", 1, "bsb_1763/1763.ogg", 0.1, 1.1, 0.12, 0.35)
part("chouette", 2, "bsb_1763/1763.ogg", 5.0, 1.8, 0.12, 0.5)
part("chouette", 3, "bsb_1764/1764.ogg", 0.1, 1.0, 0.12, 0.35)
part("chouette", 4, "bsb_1764/1764.ogg", 5.4, 1.3, 0.12, 0.5)
whole("rossignol", ["bsb_3086/3086.ogg", "bsb_3088/3088.ogg"], 7.5, 0.1, 0.4)
loop("grillons_nuit", "bsb_3185/3185.ogg", 0.5, 10.0, 0.08, 0.8)
for index, start in enumerate((11.85, 16.9, 20.0, 28.13), 1):
    part("grillon", index, "bsb_1020/1020.ogg", start, 1.25, 0.08, 0.2)
cut("oiseau_envol", "bsb_2891/2891.ogg", 1, 0.05, 1.0, 1.0, 0.14, 0.2)
cut("rat_cri", "bsb_1073/1073.ogg", 3, 0.05, 0.8, 2.0, 0.14, 0.15)
cut("rat_couine", "bsb_1073/1073.ogg", 3, 0.05, 0.6, 2.0, 0.12, 0.15, skip_loudest=3)

# --- 0.0.9.8 (#60 « Brioche ») : enregistrements BigSoundBank (CC0) : son ronron (un chat de 8 mois, n° 436), en boucle
# sans couture, et ses grognements quand il se fâche (n° 1887 et 1885 : pas de vrai feulement de chat en CC0 trouvé). ---
SECTION = "brioche"
loop("brioche_ronron", "bsb_0436/0436.ogg", 0.5, 6.0, 0.06, 0.6)
part("brioche_feule", 1, "bsb_1887/1887.ogg", 0.2, 2.2, 0.2, 0.3)
part("brioche_feule", 2, "bsb_1887/1887.ogg", 2.9, 1.5, 0.2, 0.3)
save("brioche_feule", 3, trim(load("bsb_1885/1885.ogg"), 1.8), 0.2, 0.15)

# --- 0.0.9.26 (#376, #382, demandes de l'utilisateur) : enregistrements Freesound (CC0, téléchargés par l'utilisateur,
# chacun dans fs_<numéro>/<numéro>.<ext>) : le pic qui tambourine (n° 847353 de kvgarlic, n° 867542 de zachrau), son cri
# (grand pic, n° 855982 de TheKingOfGeeks360), une fine ficelle qu'on noue (n° 288932 de toefur). Les oiseaux du fond
# (aigus) et le grondement (graves) des prises du tambour sont retirés. ---
SECTION = "pic_ficelle"


def band(clip, low, high):
    from scipy.signal import butter, sosfiltfilt
    return sosfiltfilt(butter(4, [low, high], btype="band", fs=RATE, output="sos"), clip)


def drum(index, path, start, seconds, target=0.12):
    """Une rafale de tambour choisie à la main, sans les oiseaux du fond."""
    if skipped():
        return
    mono = load(path)
    save("pic_tambour", index, band(mono[int(RATE * start):int(RATE * (start + seconds))], 150.0, 5000.0), target, 0.25)


drum(1, "fs_847353/847353.wav", 33.1, 1.6)
drum(2, "fs_847353/847353.wav", 263.3, 2.1)
drum(3, "fs_867542/867542.wav", 1.42, 1.3)
part("pic_cri", 1, "fs_855982/855982.wav", 0.6, 1.75, 0.1, 0.25)
part("pic_cri", 2, "fs_855982/855982.wav", 0.6, 0.85, 0.1, 0.12)
part("pic_cri", 3, "fs_855982/855982.wav", 1.45, 0.9, 0.1, 0.15)
cut("ficelle", "fs_288932/288932.aiff", 3, 0.12, 0.8, 2.0, 0.14, 0.12, low_part=0.02)

# --- 0.1.2.2 (#293) : boutons des menus, tirés de deux clips déjà dans le jeu. Usage de ce lot :
# py -I tools/sons/decouper_sons.py assets/sounds/effets <dossier de sortie> menus ---
SECTION = "menus"


def tock(name, path, speed, limit, target, fade_out):
    """Un seul choc très court ; speed : plus vite (plus aigu) ou plus lentement (plus grave)."""
    if skipped():
        return
    from fractions import Fraction
    ratio = Fraction(speed).limit_denominator(100)
    mono = resample_poly(trim(load(path), 1.0), ratio.denominator, ratio.numerator)
    env = envelope(mono, 0.002)
    start = int(np.flatnonzero(env > env.max() * 0.15)[0])
    save(name, 1, mono[max(0, start - int(RATE * 0.002)):][:int(RATE * limit)], target, fade_out)


tock("menu_survol", "bois/branche_tombe_5.ogg", 1.8, 0.05, 0.035, 0.03)
tock("menu_clic", "bois/fendre_5.ogg", 1.0, 0.09, 0.07, 0.05)
tock("menu_retour", "bois/fendre_5.ogg", 0.7, 0.13, 0.06, 0.07)

total = 0
last = ""
for name, index, seconds, size in made:
    total += size
    print("%-16s %d  %.2f s  %5d octets" % (name, index, seconds, size))
print("TOTAL %d fichiers, %d octets" % (len(made), total))
