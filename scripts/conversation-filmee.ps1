<# Écran de conversation filmé dans le vrai jeu (bureau séparé, son coupé) : tools/ecrans-filmes/conversation.gd sur une carrière préparée par preparer-conversation.cjs. Paramètres : -Sortie, -Tailles (défaut 2560x1440,1280x720), -Choix, -Discuter, -Staff adjoint,medical,preparateur (lot 4), -Courrier temps_jeu|cadre (lot 5 : la Réception, « Le recevoir »), -Groupe consolider|repartir|rebond (lot 6 : réunion du groupe depuis la Réception), -Export. Code 0 si tout passe. #>
[CmdletBinding()]
param(
  [string]$Sortie = '',
  [ValidatePattern('^\s*\d+x\d+(\s*,\s*\d+x\d+)*\s*$')][string]$Tailles = '2560x1440,1280x720',
  [string]$Choix = "0,1,0,0",
  [string]$Discuter = '',
  # Lot 4 : entretien avec le staff (fiche + panneau) ; un ou plusieurs rôles séparés par des virgules.
  [ValidatePattern('^((adjoint|medical|preparateur)(,(adjoint|medical|preparateur))*)?$')][string]$Staff = '',
  # Lot 5 : courrier où le joueur demande à te voir (temps de jeu, ou un cadre après une série), reçu depuis la Réception.
  [ValidateSet('', 'temps_jeu', 'cadre')][string]$Courrier = '',
  # Lot 6 : réunion du groupe après une série (bonne série, série noire, rebond), tenue dans le panneau depuis la Réception.
  [ValidateSet('', 'consolider', 'repartir', 'rebond')][string]$Groupe = '',
  [string]$Export = '',
  [ValidateRange(30, 14400)][int]$DureeMax = 900,
  [int]$Club = 102,
  [int]$Graine = 4242,
  [switch]$GarderCarriere,
  [string]$Godot = '',
  [string]$Node = '',
  [int]$AttenteGodot = 3600,
  [string]$Profil = ''
)
$ErrorActionPreference = 'Stop'
$depot = Split-Path -Parent $PSScriptRoot
$projet = Join-Path $depot 'native\godot'
$outil = Join-Path $depot 'tools\ecrans-filmes\conversation.gd'
$preparer = Join-Path $depot 'tools\ecrans-filmes\preparer-conversation.cjs'
. (Join-Path $PSScriptRoot 'bureau-cache.ps1')

if (-not $Sortie) { $Sortie = Join-Path ([IO.Path]::GetTempPath()) ('ecrans-filmes-' + (Get-Date -Format 'yyyyMMdd-HHmmss')) }
$Sortie = [IO.Path]::GetFullPath($Sortie)
New-Item -ItemType Directory -Force $Sortie | Out-Null
$Tailles = ($Tailles -split ',' | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ }) -join ','
$premiere = ($Tailles -split ',')[0]

$outils = Resolve-OutilsBureauCache -Godot $Godot -Node $Node
$Godot = $outils.Godot; $Node = $outils.Node

# Profil jetable isolé par chantier (nom du dossier du dépôt/worktree) : jamais la sauvegarde de l'utilisateur,
# jamais le profil d'un autre chantier. -Profil impose un autre dossier parent.
if (-not $Profil) { $Profil = if (Test-Path 'E:\Cadrage-Debordement\temp\profils') { Join-Path 'E:\Cadrage-Debordement\temp\profils' ('captures-' + (Split-Path -Leaf $depot)) } else { [IO.Path]::GetTempPath() } }
$travail = Join-Path $Profil ('ecrans-filmes-profil-' + [guid]::NewGuid().ToString('N').Substring(0, 12))
$donnees = Join-Path $travail 'PrototypeGodot'
New-Item -ItemType Directory -Force $donnees | Out-Null
$place = $null
$anciens = @{ CD_GODOT_DATA_DIR = $env:CD_GODOT_DATA_DIR; CD_NODE_EXECUTABLE = $env:CD_NODE_EXECUTABLE; CD_GODOT_SELF_TEST = $env:CD_GODOT_SELF_TEST; CD_GODOT_IMMERSIVE_SELF_TEST = $env:CD_GODOT_IMMERSIVE_SELF_TEST }
try {
  if ($Export) {
    $Export = [IO.Path]::GetFullPath($Export)
    if (-not (Test-Path $Export)) { throw "Carrière introuvable : $Export" }
  } else {
    $Export = Join-Path $travail 'carriere.json'
    Write-Host 'Préparation de la carrière Monde de test (environ une minute)…'
    $prep = @($preparer, $Export, '--club', $Club, '--graine', $Graine)
    if ($Courrier) { $prep += @('--courrier', $Courrier) }
    if ($Groupe) { $prep += @('--groupe', $Groupe) }
    & $Node @prep
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Export)) { throw 'Préparation de la carrière impossible.' }
  }
  if ($GarderCarriere) { Copy-Item $Export (Join-Path $Sortie 'carriere.json') -Force }

  # Une des 8 places Godot partagées (verrou commun à tous les chantiers) : plusieurs captures peuvent tourner en parallèle.
  $place = Enter-PlaceGodot -Libelle ('ecrans-filmes ' + (Split-Path -Leaf $depot)) -AttenteGodot $AttenteGodot

  $env:CD_GODOT_DATA_DIR = $donnees
  $env:CD_NODE_EXECUTABLE = $Node
  $env:CD_GODOT_SELF_TEST = $null
  $env:CD_GODOT_IMMERSIVE_SELF_TEST = $null
  $q = { param($v) ConvertTo-ArgumentCite $v }
  $arguments = @('--path', (& $q $projet), '--rendering-driver', 'opengl3', '--audio-driver', 'Dummy', '--windowed', '--resolution', $premiere,
    '--log-file', (& $q (Join-Path $Sortie 'godot.log')), '--script', (& $q $outil), '--',
    '--sortie', (& $q $Sortie), '--export', (& $q $Export), '--tailles', $Tailles, '--choix', $Choix)
  if ($Discuter) { $arguments += @('--discuter', $Discuter) }
  if ($Staff) { $arguments += @('--staff', $Staff) }
  if ($Courrier) { $arguments += @('--courrier', $Courrier) }
  if ($Groupe) { $arguments += @('--groupe', '1') }

  # Démarrage, import et coup d'envoi en plus de -DureeMax (les captures s'arrêtent seules à -DureeMax).
  $bilan = Invoke-GodotSurBureauCache -Godot $Godot -Arguments $arguments -Sortie $Sortie -Prefixe 'EcransFilmes' -LimiteSecondes ($DureeMax + 600)
  $code = $bilan.code_sortie; $volS = $bilan.premier_plan_godot; $visibles = $bilan.fenetres_visibles_sur_le_bureau_utilisateur; $arret = $bilan.arret_force

  $journal = Join-Path $Sortie 'godot.log'
  $fin = if (Test-Path $journal) { Select-String -Path $journal -Pattern 'CONVERSATION_FILMEE_FIN verifs=(\d+) echecs=(\d+)' | Select-Object -Last 1 } else { $null }
  $reussis = 0; $echecs = 1
  if ($fin) { $reussis = [int]$fin.Matches[0].Groups[1].Value; $echecs = [int]$fin.Matches[0].Groups[2].Value; Write-Host ("Conversation filmée : {0} vérifications, {1} échecs ; premier plan pris : {2} fois ; fenêtres visibles : {3}." -f $reussis, $echecs, $volS, $visibles) } else { Write-Warning "Aucun bilan : voir $journal" }
  Write-Host "Dossier : $Sortie"
  if ($code -ne 0 -or $reussis -eq 0 -or $echecs -gt 0 -or $volS -gt 0 -or $visibles -gt 0 -or $arret) { exit 1 }
  exit 0
} finally {
  Exit-PlaceGodot $place
  foreach ($nom in $anciens.Keys) { Set-Item -Path "env:$nom" -Value $anciens[$nom] -ErrorAction SilentlyContinue; if ($null -eq $anciens[$nom]) { Remove-Item "env:$nom" -ErrorAction SilentlyContinue } }
  Remove-Item -Recurse -Force $travail -ErrorAction SilentlyContinue
}
