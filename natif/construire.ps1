# Construit natif\sonde_plein_ecran.exe avec MSVC (Visual Studio ou Build Tools, outils C++ x64).
# Le binaire est versionné : le jeu et ses tests le lancent sans compilateur. Relancer ce script après
# toute modification de sonde_plein_ecran.c, puis commiter le .c et le .exe ensemble.
# Code de sortie : 0 = construit, 1 = échec (message sur la sortie d'erreur).
$ErrorActionPreference = 'Stop'
trap { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere)) { throw "vswhere introuvable : installe Visual Studio Build Tools (outils C++ x64)." }
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if ([string]::IsNullOrWhiteSpace($vs)) { throw "Aucun Visual Studio avec les outils C++ x64." }
$vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'

$source = Join-Path $PSScriptRoot 'sonde_plein_ecran.c'
$sortie = Join-Path $PSScriptRoot 'sonde_plein_ecran.exe'
$travail = Join-Path ([IO.Path]::GetTempPath()) ("sonde-plein-ecran-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $travail | Out-Null
try {
  # /MT : runtime C lié dans l'exe (rien à installer chez le joueur). /utf-8 : commentaires accentués.
  # /SUBSYSTEM:WINDOWS : pas de console (sinon Windows en ouvre une cachée, conhost.exe, à chaque lancement par le jeu
  # exporté) ; main() reste le point d'entrée, et les tuyaux du jeu restent son entrée et sa sortie.
  # /TP pour les interfaces COM de UI Automation et la libération automatique de leurs références.
  $commande = "`"$vcvars`" >nul && cl /nologo /TP /utf-8 /O2 /MT /W4 /WX `"$source`" /Fe:`"$sortie`" /Fo:`"$travail\\`" /link user32.lib shell32.lib dwmapi.lib ole32.lib oleaut32.lib shcore.lib /SUBSYSTEM:WINDOWS /ENTRY:mainCRTStartup"
  & cmd.exe /d /c $commande
  if ($LASTEXITCODE -ne 0) { throw "cl a échoué (code $LASTEXITCODE)." }
} finally {
  Remove-Item -LiteralPath $travail -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output "Construit : $sortie"
