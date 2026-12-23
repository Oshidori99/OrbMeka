# Chantier d'optimisation : lance la mesure de tout le jeu (tools/mesure_tout.gd) et range le résultat dans docs/mesures/.
#   .\tools\mesurer.ps1                              # qualité Équilibré, rendu du PC, carte graphique choisie par Windows
#   .\tools\mesurer.ps1 -Carte 1                     # sur une autre carte graphique (-ListeCartes pour voir les numéros)
#   .\tools\mesurer.ps1 -Rendu web -Qualite performance
#   .\tools\mesurer.ps1 -Etapes trajet,jeu -Nom essai   # quelques étapes seulement, résultat rangé à part
#   .\tools\mesurer.ps1 -Comparer a.txt,b.txt        # deux résultats, ligne à ligne (écarts de 5 % et plus)
#   .\tools\mesurer.ps1 -Sol essai.gdshader -Carte 1 -Nom essai   # le shader du sol du jeu contre un essai (tools/mesure_sol.gd)
#   .\tools\mesurer.ps1 -Animaux C:\ancien\scripts\animals -Nom essai   # le code des animaux du jeu contre un ancien (tools/mesure_animaux.gd)
#   .\tools\mesurer.ps1 -OmbreSousTerre soft -Nom douce   # essai : un autre niveau d'« Ombre sous terre » que celui de la qualité
# Fenêtre hors de l'écran, sans son, sans clavier ni souris. NE PAS JOUER pendant la mesure (elle prend la carte graphique,
# et le jeu ouvert fausserait les nombres) : le lanceur refuse de partir si le jeu tourne, et jamais en même temps que les tests.
param(
 [ValidateSet('ultra','performance','balanced','beauty','magnificent')][string]$Qualite = 'balanced',
 [ValidateSet('pc','web')][string]$Rendu = 'pc',
 # Numéro de la carte graphique (rendu pc seulement) ; -1 : celle que Windows choisit.
 [int]$Carte = -1,
 [switch]$ListeCartes,
 [string]$Resolution = '1920x1080',
 [ValidateRange(10,600)][int]$Images = 60,
 [ValidateRange(0,240)][int]$Limite = 60,
 [string]$Etapes = '',
 [string]$Nom = '',
 [string]$Graine = '3463503054',
 [ValidateRange(1,120)][int]$DelaiMinutes = 45,
 # Mémoire du processus au-delà de laquelle la mesure est arrêtée (le jeu doit rester sous 5,5 Go).
 [int]$MemoireMaxMo = 6500,
 [string[]]$Comparer = @(),
 [ValidateRange(0,100)][double]$Ecart = 5,
 [switch]$MemeSiLeJeuTourne,
 # 0.0.9.49 : fichier .gdshader d'essai comparé au shader du sol du jeu : même image ? plus vite ? (tools/mesure_sol.gd).
 [string]$Sol = '',
 # 0.0.9.51 : dossier d'un ancien scripts\animals comparé à celui du jeu : même comportement ? plus vite ? (tools/mesure_animaux.gd).
 [string]$Animaux = '',
 # Essai : un autre niveau d'« Ombre sous terre » que celui de la qualité (vide : celui de la qualité).
 [ValidateSet('','simple','soft','terrain','soft_shadows')][string]$OmbreSousTerre = '',
 [string]$Godot = 'C:\Users\Dev\Desktop\Godot_v4.7.2-stable_win64.exe'
)
$ErrorActionPreference = 'Stop'
# Sans guillemets, PowerShell remplace la virgule de « trajet,jeu » par une espace : remise ici (0.0.9.42).
$Etapes = ($Etapes -split "[ ,]+") -join ","
$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root 'docs\mesures'

function Read-Mesure([string]$path) {
 if (-not (Test-Path -LiteralPath $path)) { $path = Join-Path $folder $path }
 if (-not (Test-Path -LiteralPath $path)) { throw ('Résultat introuvable : ' + $path) }
 $values = [ordered]@{}
 foreach ($line in [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)) {
  $at = $line.IndexOf(' = ')
  if ($at -gt 0) { $values[$line.Substring(0,$at)] = $line.Substring($at+3) }
 }
 return $values
}

# --- Comparer deux résultats ---
if ($Comparer.Count -gt 0) {
 $names = @($Comparer | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
 if ($names.Count -ne 2) { throw 'Comparer : deux fichiers (avant, après).' }
 $before = Read-Mesure $names[0]
 $after = Read-Mesure $names[1]
 foreach ($key in 'version','carte','rendu','qualite','fenetre') { '{0,-10} {1}  →  {2}' -f $key,$before[$key],$after[$key] }
 ''
 $invariant = [System.Globalization.CultureInfo]::InvariantCulture
 $rows = foreach ($key in $before.Keys) {
  if (-not $after.Contains($key)) { continue }
  $a = 0.0; $b = 0.0
  if (-not [double]::TryParse($before[$key],[System.Globalization.NumberStyles]::Float,$invariant,[ref]$a)) { continue }
  if (-not [double]::TryParse($after[$key],[System.Globalization.NumberStyles]::Float,$invariant,[ref]$b)) { continue }
  $gap = $b - $a
  $reference = [math]::Max([math]::Abs($a),[math]::Abs($b))
  if ($reference -lt 0.05 -or [math]::Abs($gap) -lt 0.05) { continue }
  $percent = 100.0 * $gap / $reference
  if ([math]::Abs($percent) -lt $Ecart) { continue }
  [pscustomobject]@{ Mesure=$key; Avant=$a; Apres=$b; Ecart=('{0:+0;-0} %' -f $percent) }
 }
 $rows | Format-Table -AutoSize | Out-String -Width 220
 ('{0} lignes changent de {1} % ou plus.' -f @($rows).Count,$Ecart)
 exit 0
}

if (-not (Test-Path -LiteralPath $Godot)) { throw ('Godot introuvable : ' + $Godot) }

# --- Liste des cartes graphiques (ce que Godot voit) ---
if ($ListeCartes) {
 $listOut = Join-Path $env:TEMP ('orbmeka-cartes-' + [guid]::NewGuid().ToString('N') + '.txt')
 $list = Start-Process -FilePath $Godot -ArgumentList '--path',('"'+$root+'"'),'--verbose','--position','20000,20000','--resolution','320x180','--quit' -WindowStyle Hidden -PassThru -RedirectStandardOutput $listOut -RedirectStandardError ($listOut + '.err')
 if (-not $list.WaitForExit(60000)) { Stop-Process -Id $list.Id -Force -ErrorAction SilentlyContinue }
 Get-Content $listOut -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Devices:|#\d+:|Using .*device|Vulkan|Direct3D|OpenGL API' } | Select-Object -First 20
 Remove-Item -LiteralPath $listOut,($listOut + '.err') -Force -ErrorAction SilentlyContinue
 exit 0
}

# --- Le jeu tourne-t-il ? (l'éditeur ouvert ne gêne pas : son titre finit par « Godot Engine ») ---
$games = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { ($_.ProcessName -like 'OrbMeka*') -or ($_.ProcessName -like 'Godot*' -and $_.MainWindowTitle -and $_.MainWindowTitle -notmatch 'Godot Engine') })
if ($games.Count -gt 0 -and -not $MemeSiLeJeuTourne) {
 'Mesure non lancée : le jeu est ouvert (' + (($games | ForEach-Object { $_.MainWindowTitle }) -join ', ') + '). Ferme-le, ou ajoute -MemeSiLeJeuTourne.'
 exit 1
}

$mutex = [System.Threading.Mutex]::new($false,'Local\OrbMeka-TestRunner')
$locked = $false
$exitResult = 1
$saved = @{}
$process = $null
$temp = Join-Path $env:TEMP ('orbmeka-mesure-' + [guid]::NewGuid().ToString('N'))
try {
 try { $locked = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $locked = $true }
 if (-not $locked) { throw 'Des tests ou une autre mesure tournent déjà. Rien de lancé.' }
 $os = Get-CimInstance Win32_OperatingSystem
 $memory = 100.0*(1-$os.FreePhysicalMemory/$os.TotalVisibleMemorySize)
 if ($memory -gt 85) { throw ('Mesure non lancée : mémoire du PC déjà à {0:N0} %.' -f $memory) }
 New-Item -ItemType Directory -Force $temp | Out-Null
 New-Item -ItemType Directory -Force $folder | Out-Null
 $result = Join-Path $temp 'resultat.txt'
 $out = Join-Path $temp 'sortie.txt'
 $err = Join-Path $temp 'erreurs.txt'
 $settings = @{ QUALITE=$Qualite; GRAINE=$Graine; IMAGES=[string]$Images; LIMITE=[string]$Limite; ETAPES=$Etapes; SORTIE=$result; OMBRE_SOUS_TERRE=$OmbreSousTerre }
 foreach ($key in $settings.Keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key,'Process'); [Environment]::SetEnvironmentVariable($key,$settings[$key],'Process') }
 $arguments = @('--path',('"'+$root+'"'),'--position','20000,20000','--resolution',$Resolution)
 if ($Rendu -eq 'web') { $arguments += @('--rendering-method','gl_compatibility') }
 elseif ($Carte -ge 0) { $arguments += @('--gpu-index',[string]$Carte) }
 if ($Sol) {
  $settings.VARIANTES = (($Sol -split '[;,]') | ForEach-Object { (Resolve-Path -LiteralPath $_).Path }) -join ';'
  $saved['VARIANTES'] = [Environment]::GetEnvironmentVariable('VARIANTES','Process')
  [Environment]::SetEnvironmentVariable('VARIANTES',$settings.VARIANTES,'Process')
  if (-not $Nom) { $Nom = 'sol' }
  $arguments += @('--script','res://tools/mesure_sol.gd')
 } elseif ($Animaux) {
  $settings.ANCIEN = (Resolve-Path -LiteralPath $Animaux).Path
  $saved['ANCIEN'] = [Environment]::GetEnvironmentVariable('ANCIEN','Process')
  [Environment]::SetEnvironmentVariable('ANCIEN',$settings.ANCIEN,'Process')
  if (-not $Nom) { $Nom = 'animaux' }
  $arguments += @('--script','res://tools/mesure_animaux.gd')
 } else { $arguments += @('--script','res://tools/mesure_tout.gd') }
 $started = Get-Date
 # Pas de fenêtre cachée : la fenêtre du jeu doit vraiment être dessinée (elle est hors de l'écran, --position).
 $process = Start-Process -FilePath $Godot -ArgumentList $arguments -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
 $null = $process.Handle
 $peak = 0L
 $peakPrivate = 0L
 $stopped = ''
 $shown = 0
 while (-not $process.HasExited) {
  Start-Sleep -Milliseconds 500
  $process.Refresh()
  if (-not $process.HasExited) {
   $peak = [math]::Max($peak,$process.WorkingSet64)
   $peakPrivate = [math]::Max($peakPrivate,$process.PrivateMemorySize64)
  }
  # Avancement : les étapes finies, au fil de l'eau.
  $done = @(Select-String -LiteralPath $out -Pattern '^MESURE etape\.' -ErrorAction SilentlyContinue)
  while ($shown -lt $done.Count) { $done[$shown].Line -replace '^MESURE ',''; $shown++ }
  $os = Get-CimInstance Win32_OperatingSystem
  if (((Get-Date)-$started).TotalMinutes -gt $DelaiMinutes) { $stopped = 'trop longue (plus de ' + $DelaiMinutes + ' min)' }
  elseif ($peak -gt $MemoireMaxMo*1MB) { $stopped = 'trop de mémoire (plus de ' + $MemoireMaxMo + ' Mo)' }
  elseif (100.0*(1-$os.FreePhysicalMemory/$os.TotalVisibleMemorySize) -gt 92) { $stopped = 'mémoire du PC au-delà de 92 %' }
  if ($stopped) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue; $process.WaitForExit(); break }
 }
 $seconds = ((Get-Date)-$started).TotalSeconds
 $invariant = [System.Globalization.CultureInfo]::InvariantCulture
 $lines = @()
 if (Test-Path -LiteralPath $result) { $lines = @([System.IO.File]::ReadAllLines($result,[System.Text.Encoding]::UTF8)) }
 # Mesure arrêtée avant la fin : ce que la sortie a déjà dit.
 if ($lines.Count -eq 0 -and (Test-Path -LiteralPath $out)) { $lines = @(Get-Content $out -Encoding UTF8 | Where-Object { $_ -like 'MESURE *' } | ForEach-Object { $_.Substring(7) }) }
 $lines += 'processus.memoire_au_plus_mo = ' + ($peak/1MB).ToString('0.0',$invariant)
 $lines += 'processus.memoire_privee_au_plus_mo = ' + ($peakPrivate/1MB).ToString('0.0',$invariant)
 $lines += 'processus.duree_s = ' + $seconds.ToString('0.0',$invariant)
 if ($stopped) { $lines += 'processus.arret = ' + $stopped }
 $problems = @(Get-Content $err,$out -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ -match 'SCRIPT ERROR|Parser Error|Parse Error' })
 $lines += 'processus.erreurs_de_script = ' + $problems.Count
 # Nom du fichier : version, carte, rendu, qualité (et le nom donné).
 $version = (($lines | Where-Object { $_ -like 'version = *' } | Select-Object -First 1) -replace '^version = ','')
 $card = (($lines | Where-Object { $_ -like 'carte = *' } | Select-Object -First 1) -replace '^carte = ','').ToLowerInvariant()
 $card = (($card -replace '\(tm\)|\(r\)|nvidia|geforce|amd|intel|laptop|gpu|graphics','') -replace '[^a-z0-9]+','-').Trim('-')
 if (-not $version) { $version = 'inconnue' }
 if (-not $card) { $card = 'carte-inconnue' }
 $name = ($version,$card,$Rendu,$Qualite) -join '_'
 # Quelques étapes seulement : jamais à la place du résultat complet (rangé à part, « partiel » si aucun nom n'est donné).
 if ($Etapes -and -not $Nom) { $Nom = 'partiel' }
 if ($Nom) { $name += '_' + ($Nom -replace '[^A-Za-z0-9-]+','-') }
 $final = Join-Path $folder ($name + '.txt')
 [System.IO.File]::WriteAllLines($final,[string[]]$lines,(New-Object System.Text.UTF8Encoding($false)))
 if ($problems.Count -gt 0) { 'ERREURS DE SCRIPT :'; $problems | Select-Object -First 12 }
 $failed = @($lines | Where-Object { $_ -match '\.echec = ' })
 if ($failed.Count -gt 0) { 'ÉTAPES EN ÉCHEC :'; $failed }
 if ($stopped) { 'MESURE ARRÊTÉE : ' + $stopped }
 'Mesure : {0} lignes en {1:N0} s, mémoire au plus {2:N0} Mo. Résultat : {3}' -f $lines.Count,$seconds,($peak/1MB),$final
 if (-not $stopped -and $problems.Count -eq 0 -and $failed.Count -eq 0 -and ($lines -contains 'fini = 1')) { $exitResult = 0 }
} catch {
 Write-Output $_.Exception.Message
} finally {
 if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
 foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key],'Process') }
 if (Test-Path -LiteralPath $temp) {
  # Sortie complète gardée à côté du résultat seulement en cas de problème (fichier ignoré par git).
  if ($exitResult -ne 0 -and (Test-Path -LiteralPath (Join-Path $temp 'erreurs.txt'))) { Copy-Item -LiteralPath (Join-Path $temp 'erreurs.txt') -Destination (Join-Path $folder 'derniere-erreur.log') -Force -ErrorAction SilentlyContinue }
  $resolved = [System.IO.Path]::GetFullPath($temp)
  $temporaryRoot = [System.IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
  if ($resolved.StartsWith($temporaryRoot,[System.StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $resolved -Recurse -Force -ErrorAction SilentlyContinue }
 }
 # 0.0.8.115 (#315) : le monde d'essai de la mesure (res://.godot/essais/mesure-tout, tools/essais.gd), effacé même si
 # Godot s'est arrêté sur une erreur ou a été coupé. Seulement ce dossier, jamais les sauvegardes du joueur.
 foreach ($folderName in 'mesure-tout','mesure-sol','mesure-animaux','animaux-anciens') {
  $trial = Join-Path $root ('.godot\essais\' + $folderName)
  if (Test-Path -LiteralPath $trial) { Remove-Item -LiteralPath $trial -Recurse -Force -ErrorAction SilentlyContinue }
 }
 if ($locked) { $mutex.ReleaseMutex() }
 $mutex.Dispose()
}
exit $exitResult
