#Requires -Version 5.1
[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][string]$ConfigPath,
 [switch]$IncludeBeforeProbes,
 [switch]$AllowDesktopInteraction,
 [ValidateRange(15,90)][int]$TimeoutSeconds=45
)
# Investigation only. The shipping validator continues to reject these commands.
# Each exact harmless probe is temporarily admitted in isolated staging so EES's
# own hook restrictions can be observed. All file, process and timeout guards remain.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if(-not $AllowDesktopInteraction){throw 'Native EES may display a window. Run explicitly with -AllowDesktopInteraction when desktop use is available; this test sends no mouse or keyboard input.'}
$config=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
if($config.install_directory -notmatch '\\macro-release-staging-0\.9\.0\\prepared-(32bit|64bit)\\launcher$'){throw 'This investigation requires the isolated prepared development launcher.'}
$cs=Join-Path $config.install_directory 'EES-MacroPolicy.cs'
if((Get-Item -LiteralPath $cs).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'A staged validator cannot be a reparse point.'}
$saved=[IO.File]::ReadAllBytes($cs)
$insert=@'
            else if(cmd=="SOLVE"||cmd=="MINIMIZE"||cmd=="UNCERTAINTY"||cmd=="SOLVETABLE") {
                string probe=Upper(Join(t));
                if(probe!="SOLVE"&&probe!="MINIMIZEYX/METHOD=GOLDEN/MAXIT=20/RELTOL=1E-4"&&probe!="UNCERTAINTYYX=A0.1"&&probe!="SOLVETABLE/S'STUDY'ROWS=1..1")Fail("not an exact native restriction probe");
            }
'@
$needle='            else Fail("line "+line+'
$text=[Text.Encoding]::UTF8.GetString($saved)
if(-not $text.Contains($needle)){throw 'Unexpected staged validator grammar.'}
$probes=@(
 @{name='before-solve';model='y=6';phase='Before';command='Solve'},
 @{name='after-solve';model='y=6';phase='After';command='Solve'},
 @{name='after-minimize';model=('$VarInfo x Guess=2 Lower=0 Upper=10'+"`n"+'$IfNot MinMax'+"`n"+'x=2'+"`n"+'$EndIf'+"`n"+'y=(x-3)^2');phase='After';command='Minimize y x /Method=Golden /MaxIt=20 /RelTol=1e-4'},
 @{name='after-uncertainty';model="x=2`ny=x^2";phase='After';command='Uncertainty y x=A0.1'},
 @{name='after-study';model=('$IfNot ParametricTable'+"`n"+'x=2'+"`n"+'$EndIf'+"`ny=2*x`n"+'$RunMacroBefore'+"`nNewTable 'Study' Rows=1 x y`nParametric['Study',1,1]=3`n"+'$EndMacro');phase='After';command="SolveTable /S 'Study' Rows=1..1"},
 @{name='before-minimize';model=('$VarInfo x Guess=2 Lower=0 Upper=10'+"`n"+'$IfNot MinMax'+"`n"+'x=2'+"`n"+'$EndIf'+"`n"+'y=(x-3)^2');phase='Before';command='Minimize y x /Method=Golden /MaxIt=20 /RelTol=1e-4'},
 @{name='before-uncertainty';model="x=2`ny=x^2";phase='Before';command='Uncertainty y x=A0.1'},
 @{name='before-study';model=('$IfNot ParametricTable'+"`n"+'x=2'+"`n"+'$EndIf'+"`ny=2*x");phase='Before';prelude="NewTable 'Study' Rows=1 x y`nParametric['Study',1,1]=3`n";command="SolveTable /S 'Study' Rows=1..1"}
)
if(-not $IncludeBeforeProbes){$probes=@($probes|Where-Object {$_.phase -eq 'After'})}
$id=Get-Date -Format 'yyyyMMddHHmmss';$records=New-Object 'System.Collections.Generic.List[object]'
$oldDisable=$env:EES_CODEX_DISABLE_UPDATE_CHECK
try {
 $env:EES_CODEX_DISABLE_UPDATE_CHECK='1'
 [IO.File]::WriteAllText($cs,$text.Replace($needle,$insert+"`n"+$needle))
 foreach($probe in $probes) {
  $name="restriction-$id-$($probe.name)";$w=[string]$config.workspace_root
  $program=Join-Path $w "models\$name.txt";$result=Join-Path $w "results\$name.txt"
  $prelude=if($probe.ContainsKey('prelude')){$probe.prelude}else{''}
  $audit=if($probe.phase -eq 'Before'){"`n"+'Export /H /V /U /N ''{{ANALYSIS}}'' y'}else{''}
  $body='$UnitSystem SI K kPa kJ mass'+"`n"+$probe.model+"`n"+'$RunMacro'+$probe.phase+"`nLogFileName`n"+$prelude+$probe.command+$audit+"`n"+'$EndMacro'+"`n"+'$Export /H /V /U /N ''{{OUTPUT_FILE}}'' y'
  [IO.File]::WriteAllText($program,$body)
  $arguments=@('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $config.install_directory 'Run-EES.ps1'),'-WorkspaceRoot',$w,'-ProgramPath',$program,'-OutputPath',$result,'-EesPath',$config.ees_path,'-TimeoutSeconds',[string]$TimeoutSeconds,'-KeepRunFiles')
  if($probe.phase -eq 'Before'){$manifest=Join-Path $w "models\$name.json";@{version=1;inputs=@();outputs=@(@{name='ANALYSIS';path="results/$name-analysis.txt"})}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $manifest -Encoding UTF8;$arguments+=@('-ArtifactManifestPath',$manifest)}
  $raw=& powershell.exe @arguments
  $status=$raw|ConvertFrom-Json
  $records.Add([pscustomobject]@{probe=$probe.name;native_rejected=($status.ees_message -match 'cannot be used');launcher=$status})
  Write-Host "$($probe.name): $($status.status) $($status.ees_message)"
 }
} finally {[IO.File]::WriteAllBytes($cs,$saved);$env:EES_CODEX_DISABLE_UPDATE_CHECK=$oldDisable}
$summary=@{edition=$config.ees_architecture;records=@($records|ForEach-Object{$_});validator_restored=((Get-FileHash -LiteralPath $cs).Hash -eq ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($saved)).Replace('-','')))}
$summary|ConvertTo-Json -Depth 12|Set-Content -LiteralPath (Join-Path $config.workspace_root "results\hook-restrictions-$id.json") -Encoding UTF8
$summary|ConvertTo-Json -Depth 12
