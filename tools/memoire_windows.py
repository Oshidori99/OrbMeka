# OrbMeka Bureau prend moins de mémoire (#493) : sa fiche pour Windows (le « manifeste », dans OrbMeka-Bureau.exe) demande le « segment heap », la façon récente
# de Windows de ranger la mémoire d'un programme : ce qui est libéré lui est vraiment rendu, au lieu de rester pris. Mesures : docs/mesures/.
#   py -3.13 tools/memoire_windows.py <OrbMeka-Bureau.exe> [--verifier]
# Rien d'autre ne change dans le programme ; un Windows 10 d'avant 2004 ne lit pas cette ligne et fait comme avant.
# --verifier : dit seulement si c'est fait (0) ou non (1). Sans Windows aussi (build.yml tourne sur Linux). Une fiche inconnue (autre version du moteur) : rien n'est écrit, et 1.
import os, struct, sys
from pathlib import Path

MANIFEST = 24
LINE = b'<heapType xmlns="http://schemas.microsoft.com/SMI/2020/WindowsSettings">SegmentHeap</heapType>'
END = b"</windowsSettings>"


def stop(why):
    sys.exit("memoire_windows.py : " + why)


def section(data):
    """(où est écrit l'en-tête de la section des ressources, son adresse, sa place dans le fichier, sa taille dans le fichier)."""
    pe = struct.unpack_from("<I", data, 60)[0]
    if data[:2] != b"MZ" or data[pe:pe + 4] != b"PE\0\0":
        stop("ce n'est pas un programme de Windows.")
    count, extra = struct.unpack_from("<H", data, pe + 6)[0], struct.unpack_from("<H", data, pe + 20)[0]
    for i in range(count):
        head = pe + 24 + extra + 40 * i
        if data[head:head + 8].rstrip(b"\0") == b".rsrc":
            _, address, size, place = struct.unpack_from("<IIII", data, head + 8)
            return head, address, place, size
    stop("pas de ressources dans ce programme.")


def entry(data, base):
    """Où est notée la place de la fiche : genre, nom, langue, puis [adresse, taille]."""
    at = base
    for wanted in (MANIFEST, None, None):
        named, numbered = struct.unpack_from("<HH", data, at + 12)
        lines = [struct.unpack_from("<II", data, at + 16 + 8 * i) for i in range(named + numbered)]
        found = [to for name, to in lines if wanted is None or name == wanted]
        if len(found) != 1:
            stop("sa fiche n'est pas là où on l'attend.")
        at = base + (found[0] & 0x7FFFFFFF)
    return at


def main():
    words = [w for w in sys.argv[1:] if not w.startswith("--")]
    if len(words) != 1:
        stop("il faut l'adresse d'un programme.")
    path = Path(words[0])
    data = bytearray(path.read_bytes())
    head, address, place, size = section(data)
    note = entry(data, place)
    where, length = struct.unpack_from("<II", data, note)
    at = where - address + place
    before = bytes(data[at:at + length])
    if LINE in before:
        print("Déjà fait :", path)
        return
    if "--verifier" in sys.argv:
        stop("pas encore fait : %s" % path)
    if before.count(END) != 1 or b"heapType" in before or not before.rstrip().endswith(b"</assembly>"):
        stop("fiche inconnue (autre version du moteur ?) : rien n'est changé.")
    # Les tabulations de mise en page laissent la place de la ligne en plus ; sinon, les zéros juste après, jamais autre chose.
    after = b"\n".join(line.strip() for line in before.splitlines()).replace(END, LINE + b"\n" + END)
    if at + len(after) > place + size or any(data[at + length:at + len(after)]):
        stop("pas assez de place pour la ligne : rien n'est changé.")
    data[at:at + max(length, len(after))] = after.ljust(length, b" ")
    struct.pack_into("<I", data, note + 4, max(length, len(after)))
    struct.pack_into("<I", data, head + 8, max(struct.unpack_from("<I", data, head + 8)[0], at + len(after) - place))
    # À côté, puis à sa place : jamais un programme à moitié écrit.
    fresh = path.with_name(path.name + ".nouveau")
    fresh.write_bytes(data)
    os.replace(fresh, path)
    print("Fait : %s (fiche de %d à %d octets)" % (path, length, max(length, len(after))))


main()
