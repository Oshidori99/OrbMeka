# Musiques d'OrbMeka : prompts pour une IA de musique

Issue #318 (musique selon le lieu : pinède, feuillus, eau, nouveaux morceaux de nuit et de grotte), série 0.0.8.

## Comment faire
- **Un prompt = un morceau.** Copier tout le bloc du morceau (le socle commun est déjà dedans).
- Les prompts sont en anglais : les IA de musique les comprennent mieux.
- Générer 2 ou 3 essais, garder le meilleur, le nommer comme indiqué (`pinede.ogg`…) et le donner au chat qui code
  (conversion : tools/sons/convertir_musiques.py).
- **Juridique** : relire les conditions de l'outil (usage dans un jeu vendu permis, pas de droits réclamés) ; noter
  l'outil et la date dans assets/sounds/CREDITS.txt. Ne jamais ajouter « dans le style de » un jeu, un film ou un artiste.
- Si le morceau ressemble trop à une musique connue : le jeter et en refaire un.

## Socle commun (déjà dans chaque prompt)
Le jeu en deux phrases (l'IA ne le connaît pas) : exploration et survie paisibles dans une nature sauvage (forêts,
montagnes, rivières, lacs, grottes) ; on ramasse, on fabrique, on construit. Musique de fond, qui laisse ensuite la place
aux sons de la nature. Puis : calme, acoustique, instrumental, sans voix ni batterie, 2 à 3 minutes, début et fin doux,
comme les morceaux actuels (accueil, jour, nuit, grotte). Les robots ne sont pas cités exprès : l'IA partirait vers des
sons électroniques.

## Les morceaux, par ordre d'importance

### 1. Nuit 2 — `nuit_2.ogg`
```
Background music for OrbMeka, a peaceful 3D exploration and survival game set in a wild, untouched natural world of forests, mountains, rivers, lakes and caves. The player walks freely, gathers sticks, stones and plants, crafts simple tools and builds. The music plays quietly in the background while exploring, then gives way to the sounds of nature: no big intro, no climax. Calm acoustic instrumental, no vocals, no drums, 2 to 3 minutes, soft beginning and soft ending. This track: Night under the stars: slow fingerpicked nylon guitar, soft felt piano, a quiet low string pad, a few distant chimes. Peaceful, a little mysterious, never scary. Slow tempo.
```

### 2. Grotte 2 — `grotte_2.ogg`
```
Background music for OrbMeka, a peaceful 3D exploration and survival game set in a wild, untouched natural world of forests, mountains, rivers, lakes and caves. The player walks freely, gathers sticks, stones and plants, crafts simple tools and builds. The music plays quietly in the background while exploring, then gives way to the sounds of nature: no big intro, no climax. Calm acoustic instrumental, no vocals, no drums, 2 to 3 minutes, soft beginning and soft ending. This track: Inside a quiet underground cave: sparse plucked notes with long natural echo, soft marimba, low warm drone, occasional water-drop-like bell tones. Curious and calm, not dark or frightening. Very slow tempo.
```

### 3. Pinède — `pinede.ogg`
```
Background music for OrbMeka, a peaceful 3D exploration and survival game set in a wild, untouched natural world of forests, mountains, rivers, lakes and caves. The player walks freely, gathers sticks, stones and plants, crafts simple tools and builds. The music plays quietly in the background while exploring, then gives way to the sounds of nature: no big intro, no climax. Calm acoustic instrumental, no vocals, no drums, 2 to 3 minutes, soft beginning and soft ending. This track: Walking through a pine forest at the foot of the mountains: wooden flute, steel-string acoustic guitar, light cello, airy and fresh feeling, cool mountain air. Gentle and open. Moderate slow tempo.
```

### 4. Feuillus — `feuillus.ogg`
```
Background music for OrbMeka, a peaceful 3D exploration and survival game set in a wild, untouched natural world of forests, mountains, rivers, lakes and caves. The player walks freely, gathers sticks, stones and plants, crafts simple tools and builds. The music plays quietly in the background while exploring, then gives way to the sounds of nature: no big intro, no climax. Calm acoustic instrumental, no vocals, no drums, 2 to 3 minutes, soft beginning and soft ending. This track: A sunny broadleaf forest in the plains, light through green leaves: warm acoustic guitar, celesta or music box, soft clarinet, playful but relaxed. Cozy and bright. Moderate tempo.
```

### 5. Eau (rivière et lac) — `eau.ogg`
```
Background music for OrbMeka, a peaceful 3D exploration and survival game set in a wild, untouched natural world of forests, mountains, rivers, lakes and caves. The player walks freely, gathers sticks, stones and plants, crafts simple tools and builds. The music plays quietly in the background while exploring, then gives way to the sounds of nature: no big intro, no climax. Calm acoustic instrumental, no vocals, no drums, 2 to 3 minutes, soft beginning and soft ending. This track: Resting by a river or a lake: flowing harp arpeggios, soft piano, gentle strings, a feeling of moving water and reflections. Serene and smooth. Slow tempo.
```

### Plus tard
- Jour 3 (`jour_3.ogg`) : même socle, « a bright morning in open meadows ».
- Une musique par lieu en version nuit : seulement si on change la priorité (aujourd'hui, la nuit gagne sur les lieux).
