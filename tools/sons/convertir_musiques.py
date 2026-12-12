# OrbMeka 0.0.8.71 : convertit les musiques téléchargées (CC0, voir assets/sounds/CREDITS.txt) en OGG Vorbis stéréo,
# au même niveau sonore, légères (environ 80 kbit/s : 4 Mo au plus pour les quatre).
# Usage : py -I tools/sons/convertir_musiques.py <dossier des téléchargements> <dossier de sortie> [qualité] [noms]
# 0.0.8.112 : [noms] (ex. « pinede » ou « pinede,eau ») ne refait que ces morceaux (les sources d'avant ne sont plus
# forcément là). Les morceaux faits par l'auteur sont dans « ..\sources a implementer » (nom du fichier ci-dessous).
# Sources, chacune dans son dossier : mus_accueil/a_small_fire_will_do.wav, mus_jour/meadow_thoughts.ogg,
# mus_nuit/x/Forest Whisper.wav, mus_grotte/lonely_echoes_loop.flac, mus_deepai/audio.mp3. Modules : numpy, scipy, soundfile.
import os
import sys
from math import gcd

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

SOURCE, OUT = sys.argv[1], sys.argv[2]
QUALITY = float(sys.argv[3]) if len(sys.argv) > 3 else 0.7
ONLY = sys.argv[4].split(",") if len(sys.argv) > 4 else []
RATE = 44100
LEVEL = 0.075
os.makedirs(OUT, exist_ok=True)
# nom dans le jeu → (fichier, boucle : sans fondu ; sinon fondu à la fin, en secondes)
TRACKS = {
    "accueil": ("mus_accueil/a_small_fire_will_do.wav", True, 0.0),
    "jour": ("mus_jour/meadow_thoughts.ogg", False, 2.5),
    "nuit": ("mus_nuit/x/Forest Whisper.wav", False, 2.5),
    "grotte": ("mus_grotte/lonely_echoes_loop.flac", False, 2.5),
    # 0.0.8.73 : deuxième morceau du jour, fourni par l'auteur du jeu (généré avec DeepAI).
    "jour_2": ("mus_deepai/audio.mp3", False, 2.5),
    # 0.0.9.5.1 (#318) : musiques de la pinède et des feuillus, deuxième morceau de la grotte, générés par DeepAI.
    "pinede": ("pinede.mp3", False, 2.5),
    "feuillus": ("feuillus.mp3", False, 2.5),
    "grotte_2": ("grotte.mp3", False, 2.5),
    # 0.0.8.113 : deuxième morceau de la nuit, fourni par l'auteur du jeu (DeepAI).
    "nuit_2": ("nuit 2.mp3", False, 2.5),
}
total = 0
for name, (path, loop, fade_out) in TRACKS.items():
    if ONLY and name not in ONLY:
        continue
    data, rate = sf.read(os.path.join(SOURCE, path), always_2d=True)
    if data.shape[1] == 1:
        data = np.repeat(data, 2, axis=1)
    if rate != RATE:
        g = gcd(RATE, rate)
        data = resample_poly(data, RATE // g, rate // g, axis=0)
    # Même niveau pour toutes, sans dépasser 0,9.
    data = data * (LEVEL / np.sqrt(np.mean(data ** 2)))
    peak = np.abs(data).max()
    if peak > 0.9:
        data = data * (0.9 / peak)
    if not loop:
        rise = int(RATE * 0.05)
        fall = int(RATE * fade_out)
        data[:rise] *= np.linspace(0.0, 1.0, rise)[:, None]
        data[-fall:] *= np.linspace(1.0, 0.0, fall)[:, None]
    out = os.path.join(OUT, name + ".ogg")
    # Écrit par petits bouts : d'un seul coup, l'encodeur OGG plante sur un long morceau.
    with sf.SoundFile(out, "w", RATE, 2, format="OGG", subtype="VORBIS", compression_level=QUALITY) as handle:
        block = RATE // 2
        for start in range(0, len(data), block):
            handle.write(data[start:start + block].astype(np.float32))
    size = os.path.getsize(out)
    total += size
    seconds = len(data) / RATE
    print("%-8s %6.1f s  %7d octets  %3.0f kbit/s  crête %.2f" % (name, seconds, size, size * 8 / seconds / 1000, np.abs(data).max()))
print("TOTAL %d octets" % total)
