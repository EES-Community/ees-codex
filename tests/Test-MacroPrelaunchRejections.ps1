#Requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ConfigPath)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$config=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
if($config.install_directory -notmatch 'macro-release-staging-0\.9\.0') {throw 'Use an isolated development installation.'}
$w=[string]$config.workspace_root
$runner=Join-Path $config.install_directory 'Run-EES.ps1'
$id=[Guid]::NewGuid().ToString('N')
$bodies=@("Run 'never.exe'", "CallMacro 'Macro 1'", "Save 'C:\outside.ees'", "AddDiagramPicture NAME='x' FILENAME='C:\outside.png'", 'DeleteDiagramItem /ALL', 'AddDiagramSurprise NAME=''x''', "NewLookup 'outside.lkt' Rows=2 Cols=2", "SolveTable /S 'Sweep' Rows=1..3", 'Uncertainty y x=A0.1', 'macro_x=2; Run ''never.exe''')
$oldDisable=$env:EES_CODEX_DISABLE_UPDATE_CHECK
try {
 $env:EES_CODEX_DISABLE_UPDATE_CHECK='1'
 for($i=0;$i -lt $bodies.Count;$i++) {
  $source=Join-Path $w "models\denied-$id-$i.txt"
  [IO.File]::WriteAllText($source,('$RunMacroBefore'+"`n"+$bodies[$i]+"`n"+'$EndMacro'+"`nx=2`n"+'$Export ''{{OUTPUT_FILE}}'' x'))
  # A nonexistent executable is an independent backstop: this test cannot launch EES even if policy regresses.
  $raw=& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $runner -WorkspaceRoot $w -ProgramPath $source -OutputPath (Join-Path $w "results\denied-$id-$i.txt") -EesPath (Join-Path $w 'never-present-ees.exe')
  $status=$raw|ConvertFrom-Json
  if($status.status -ne 'error' -or $null -ne $status.run_directory -or $status.message -notmatch 'Inline macro policy') {throw "Not rejected by policy before staging/launch: $($bodies[$i]); $($status.message)"}
 }
 $image=Join-Path $w "models\invalid-$id.png";[IO.File]::WriteAllText($image,'not a raster picture')
 $manifest=Join-Path $w "models\invalid-$id.json"
 @{version=1;inputs=@(@{name='IMAGE';path=$image});outputs=@()}|ConvertTo-Json -Depth 4|Set-Content -LiteralPath $manifest -Encoding UTF8
 $source=Join-Path $w "models\invalid-picture-$id.txt"
 [IO.File]::WriteAllText($source,('$RunMacroBefore'+"`n"+'AddDiagramPicture NAME=''p'' FILENAME=''{{IMAGE}}'''+"`n"+'$EndMacro'+"`nx=2`n"+'$Export ''{{OUTPUT_FILE}}'' x'))
 $raw=& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $runner -WorkspaceRoot $w -ProgramPath $source -OutputPath (Join-Path $w "results\invalid-picture-$id.txt") -ArtifactManifestPath $manifest -EesPath (Join-Path $w 'never-present-ees.exe')
 $status=$raw|ConvertFrom-Json
 if($status.status -ne 'error' -or $null -ne $status.run_directory -or $status.message -notmatch 'signature does not match') {throw "Invalid picture was not rejected before staging/launch: $($status.message)"}
 [ordered]@{status='PASS';checks=($bodies.Count+1);native_process_launches=0;config=$ConfigPath}|ConvertTo-Json
} finally { $env:EES_CODEX_DISABLE_UPDATE_CHECK=$oldDisable }
