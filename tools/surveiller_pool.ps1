# Surveille le « pool non paginé » de Windows pendant le travail de Claude : note tout dans un seul CSV, puis fait un résumé.
#   .\tools\surveiller_pool.ps1                        # 30 minutes, une ligne toutes les 10 secondes
#   .\tools\surveiller_pool.ps1 -Minutes 90
#   .\tools\surveiller_pool.ps1 -Sortie C:\essai.csv   # sinon : .godot\essais\pool\pool_<date>.csv (ignoré par git)
# Lecture seule, sans droits administrateur, un seul processus. Il ne lance rien, sauf le compilateur de Windows une fois
# au départ (Add-Type). Pourquoi : sur ce PC, chaque programme fermé laisse 5,3 Ko dans le pool non paginé
# (et 3,4 Ko dans le pool paginé) jusqu'au redémarrage (mesuré le 25.12.2026 ; sans doute un pilote du PC, pas encore trouvé).
param(
 [ValidateRange(0.2,1440)][double]$Minutes = 30,
 [ValidateRange(2,600)][int]$Pas = 10,
 [string]$Sortie = ''
)
$ErrorActionPreference = 'Stop'
if (-not $Sortie) { $Sortie = Join-Path (Split-Path $PSScriptRoot) ('.godot\essais\pool\pool_{0:yyyyMMdd_HHmmss}.csv' -f (Get-Date)) }
$Sortie = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Sortie)
New-Item -ItemType Directory -Force (Split-Path $Sortie) | Out-Null

Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class PoolWindows {
 [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int quoi, IntPtr zone, int taille, out int lu);
 [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr p, int quoi, IntPtr zone, int taille, IntPtr lu);
 [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint droits, bool herite, int numero);
 [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr p);
 [StructLayout(LayoutKind.Sequential)] struct Infos { public int cb; public UIntPtr a,b,c,Total,Libre,d,e,Pagine,NonPagine,Page; public uint Poignees,Processus,Fils; }
 [DllImport("psapi.dll")] static extern bool GetPerformanceInfo(out Infos i, int taille);
 static IntPtr zone = IntPtr.Zero; static int place = 1 << 19;
 // Pool non paginé (Mo), pool paginé (Mo), mémoire utilisée (%), processus en vie.
 public static double[] Etat() {
  Infos i; GetPerformanceInfo(out i, Marshal.SizeOf(typeof(Infos))); double page = i.Page.ToUInt64() / 1048576.0;
  return new double[] { i.NonPagine.ToUInt64() * page, i.Pagine.ToUInt64() * page, 100.0 * (1 - (double)i.Libre.ToUInt64() / i.Total.ToUInt64()), i.Processus };
 }
 // Par étiquette : octets non paginés, morceaux gardés, morceaux créés depuis l'allumage. « Proc » = un par processus.
 public static Dictionary<string,long[]> Etiquettes() {
  int lu; if (zone == IntPtr.Zero) zone = Marshal.AllocHGlobal(place);
  int s; while ((s = NtQuerySystemInformation(22, zone, place, out lu)) == unchecked((int)0xC0000004)) { place = Math.Max(place * 2, lu + 65536); zone = Marshal.ReAllocHGlobal(zone, (IntPtr)place); }
  var r = new Dictionary<string,long[]>(StringComparer.Ordinal); if (s != 0) return r;
  int n = Marshal.ReadInt32(zone); var nom = new char[4];
  for (int i = 0; i < n; i++) {
   IntPtr p = IntPtr.Add(zone, 8 + 40 * i);
   for (int k = 0; k < 4; k++) { int c = Marshal.ReadByte(p, k) & 0x7f; nom[k] = c < 33 || c == ';' ? '.' : (char)c; }
   long cree = (uint)Marshal.ReadInt32(p, 24), rendu = (uint)Marshal.ReadInt32(p, 28), octets = Marshal.ReadInt64(p, 32);
   string t = new string(nom); long[] v; if (!r.TryGetValue(t, out v)) r[t] = v = new long[3];
   v[0] += octets; v[1] += cree - rendu; v[2] += cree;
  }
  return r;
 }
 class Fiche { public string Nom; public int Parent; public long Debut; }
 static Dictionary<int,Fiche> fiches = new Dictionary<int,Fiche>();
 static Fiche Lire(int numero) {
  Fiche f; if (fiches.TryGetValue(numero, out f)) return f;
  IntPtr p = OpenProcess(0x1000, false, numero); if (p == IntPtr.Zero) return null; // 0x1000 : lire le nom et les dates, rien d'autre
  IntPtr z = Marshal.AllocHGlobal(2048); f = new Fiche();
  try {
   if (NtQueryInformationProcess(p, 27, z, 2048, IntPtr.Zero) == 0) { string c = Marshal.PtrToStringUni(Marshal.ReadIntPtr(z, 8), (ushort)Marshal.ReadInt16(z) / 2); f.Nom = c.Substring(c.LastIndexOf('\\') + 1); }
   if (NtQueryInformationProcess(p, 0, z, 48, IntPtr.Zero) == 0) f.Parent = (int)Marshal.ReadInt64(z, 40);
   if (NtQueryInformationProcess(p, 4, z, 32, IntPtr.Zero) == 0) f.Debut = Marshal.ReadInt64(z);
  } finally { Marshal.FreeHGlobal(z); CloseHandle(p); }
  return fiches[numero] = f;
 }
 // Programmes lancés depuis « debut » et encore gardés par Windows (en vie ou fermés) : nom, et vrai si lancé par Claude.
 public static List<object[]> Lances(DateTime debut, int plusGrand) {
  long t = debut.ToFileTimeUtc(); var r = new List<object[]>(); int vide = 0;
  for (int n = 4; n < plusGrand || vide < 20000; n += 4) {
   Fiche f = Lire(n); if (f == null) { vide++; continue; } vide = 0;
   if (f.Nom == null || f.Debut < t) continue;
   bool claude = false; Fiche g = f;
   for (int k = 0; k < 40 && g != null; k++) { if (string.Equals(g.Nom, "claude.exe", StringComparison.OrdinalIgnoreCase)) { claude = true; break; } Fiche h = g.Parent > 0 ? Lire(g.Parent) : null; if (h == null || h.Debut > g.Debut) break; g = h; }
   r.Add(new object[] { f.Nom, claude });
  }
  return r;
 }
}
'@

$inv = [Globalization.CultureInfo]::InvariantCulture
function Format-Nombre([double]$x) { $x.ToString('0.0', $inv) }
'heure;pool_non_pagine_mo;pool_pagine_mo;memoire_pct;processus;programmes_lances;fermes_jamais_liberes;etiquette_1;etiquette_2;etiquette_3;etiquette_4;etiquette_5' | Out-File $Sortie -Encoding utf8
$depart = Get-Date; $fin = $depart.AddMinutes($Minutes); $lignes = New-Object Collections.Generic.List[object]; $premieres = $null
"Surveillance jusqu'à $($fin.ToString('HH:mm:ss')) : $Sortie"
while ($true) {
 $maintenant = Get-Date; $e = [PoolWindows]::Etat(); $t = [PoolWindows]::Etiquettes()
 $proc = if ($t.ContainsKey('Proc')) { $t['Proc'] } else { @(0,0,0) }
 if (-not $premieres) { $premieres = $t; $crees = $proc[2] }
 $grosses = @($t.GetEnumerator() | Sort-Object { $_.Value[0] } -Descending | Select-Object -First 5 | ForEach-Object { "$($_.Key)=$(Format-Nombre ($_.Value[0] / 1MB))" })
 $l = [pscustomobject]@{ Heure = $maintenant; Pool = $e[0]; Pagine = $e[1]; Memoire = $e[2]; Processus = [int]$e[3]; Lances = $proc[2] - $crees; Fermes = [Math]::Max(0, $proc[1] - $e[3]) }
 $lignes.Add($l)
 (@($maintenant.ToString('yyyy-MM-dd HH:mm:ss'), (Format-Nombre $l.Pool), (Format-Nombre $l.Pagine), (Format-Nombre $l.Memoire), $l.Processus, $l.Lances, $l.Fermes) + $grosses) -join ';' | Out-File $Sortie -Append -Encoding utf8
 $reste = ($fin - (Get-Date)).TotalMilliseconds; if ($reste -le 0) { break }
 Start-Sleep -Milliseconds ([int][Math]::Min($reste, [Math]::Max(200, $Pas * 1000 - ((Get-Date) - $maintenant).TotalMilliseconds)))
}

# Résumé
$a = $lignes[0]; $z = $lignes[$lignes.Count - 1]
"`nPool non paginé : $(Format-Nombre $a.Pool) Mo au début, $(Format-Nombre $z.Pool) Mo à la fin ($(($z.Pool - $a.Pool).ToString('+0.0;-0.0;0', $inv)) Mo en $(Format-Nombre ($z.Heure - $a.Heure).TotalMinutes) min)."
"Pool paginé : $(Format-Nombre $a.Pagine) puis $(Format-Nombre $z.Pagine) Mo. Mémoire utilisée : $(Format-Nombre $a.Memoire) puis $(Format-Nombre $z.Memoire) %."
"Programmes lancés : $($z.Lances). Fermés mais jamais libérés : $($a.Fermes) au début, $($z.Fermes) à la fin, soit $(Format-Nombre (($z.Fermes - $a.Fermes) * 5473 / 1MB)) Mo laissés pour de bon."
"`nPlus gros sauts entre deux lignes (souvent passagers ; ce que laissent les programmes fermés, lui, reste) :"
$sauts = for ($i = 1; $i -lt $lignes.Count; $i++) { [pscustomobject]@{ H = $lignes[$i].Heure; Mo = $lignes[$i].Pool - $lignes[$i-1].Pool; N = $lignes[$i].Lances - $lignes[$i-1].Lances } }
$sauts | Sort-Object Mo -Descending | Select-Object -First 5 | Where-Object { $_.Mo -gt 0.05 } | ForEach-Object { "  $($_.H.ToString('HH:mm:ss'))  +$(Format-Nombre $_.Mo) Mo, $($_.N) programmes lancés" }
"`nÉtiquettes qui ont le plus monté :"
$t.GetEnumerator() | ForEach-Object { $av = if ($premieres.ContainsKey($_.Key)) { $premieres[$_.Key][0] } else { 0 }; [pscustomobject]@{ Nom = $_.Key; Mo = ($_.Value[0] - $av) / 1MB } } |
 Sort-Object Mo -Descending | Select-Object -First 6 | Where-Object { $_.Mo -gt 0.05 } | ForEach-Object { "  $($_.Nom)  +$(Format-Nombre $_.Mo) Mo" }
$plusGrand = (Get-Process | Measure-Object Id -Maximum).Maximum
$lances = [PoolWindows]::Lances($depart, $plusGrand); $claude = @($lances | Where-Object { $_[1] })
"`nQui les a lancés (programmes encore lisibles : $($lances.Count) sur $($z.Lances)) : Claude $($claude.Count), le reste du PC $($lances.Count - $claude.Count)."
$claude | Group-Object { $_[0] } | Sort-Object Count -Descending | Select-Object -First 8 | ForEach-Object { "  $($_.Count)  $($_.Name)" }
