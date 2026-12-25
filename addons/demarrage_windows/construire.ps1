# Refait orbmeka_demarrage.dll à partir de orbmeka_demarrage.c (Visual Studio avec les outils C++). Fichiers de travail : .godot/, effacés à la fin.
$ErrorActionPreference = "Stop"
$where = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$studio = & $where -latest -prerelease -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $studio) { throw "Visual Studio avec les outils C++ : introuvable." }
$work = Join-Path $PSScriptRoot "..\..\.godot\demarrage_windows"
New-Item -ItemType Directory -Force $work | Out-Null
$lines = @(
	"@echo off",
	"set `"PATH=%PATH%;$(Split-Path $where)`"",
	"call `"$studio\VC\Auxiliary\Build\vcvars64.bat`" >nul || exit /b 1",
	"cd /d `"$work`" || exit /b 1",
	"rc /nologo /fo version.res `"$PSScriptRoot\orbmeka_demarrage.rc`" || exit /b 1",
	"cl /nologo /W4 /WX /O1 /GS- /utf-8 /c /Fo:demarrage.obj `"$PSScriptRoot\orbmeka_demarrage.c`" || exit /b 1",
	"link /nologo /DLL /NOENTRY /NODEFAULTLIB /Brepro /OUT:`"$PSScriptRoot\orbmeka_demarrage.dll`" /IMPLIB:demarrage.lib demarrage.obj version.res kernel32.lib || exit /b 1"
)
$batch = Join-Path $work "construire.bat"
[IO.File]::WriteAllLines($batch, $lines, [Text.Encoding]::Default)
& cmd.exe /c $batch
$code = $LASTEXITCODE
Remove-Item -Recurse -Force $work
if ($code -ne 0) { throw "La DLL n'a pas été construite (code $code)." }
Get-Item "$PSScriptRoot\orbmeka_demarrage.dll" | Select-Object Name, Length
