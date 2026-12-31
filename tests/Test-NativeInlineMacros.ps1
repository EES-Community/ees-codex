#Requires -Version 5.1
[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][string]$ConfigPath,
 [switch]$AllowDesktopInteraction,
 [ValidateSet('All','flow','native','lookup-plot','post-export','diagram-api')][string]$CaseName='All'
)
if(-not $AllowDesktopInteraction){throw "Live EES tests may activate windows. Explicitly opt in with -AllowDesktopInteraction when the desktop is available. This test does not send mouse or keyboard input."}
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$config=Get-Content -LiteralPath $ConfigPath -Raw|ConvertFrom-Json
if($config.install_directory -notmatch 'macro-release-staging-0\.9\.0') {throw 'Use only the isolated 0.9 staging installation for this development test.'}
$w=[string]$config.workspace_root
$run=Join-Path $config.install_directory 'Run-EES.ps1'
$id=Get-Date -Format 'yyyyMMddHHmmss'
$results=New-Object 'System.Collections.Generic.List[object]'
$export='$Export /H /V /U /N ''{{OUTPUT_FILE}}'' y'
$cases=@(
 @{name='flow';text=@'
$RunMacroBefore
macro_sum=0
macro_i=0
REPEAT
macro_sum=macro_sum+macro_i
macro_i=macro_i+1
UNTIL macro_i>=4
IF macro_sum=6 THEN
macro_answer=12
ELSE
macro_answer=0
ENDIF
$EndMacro
y=macro_answer
'@; expected=12; outputs=@()},
 @{name='native';text=@'
y=6
$RunMacroAfter
Save '{{NATIVE}}'
$EndMacro
'@; expected=6; outputs=@('NATIVE')},
 @{name='lookup-plot';text=@'
$RunMacroBefore
NewLookup 'Study' Rows=3 Cols=2
LookupColInfo 'Study' 1 'T\K' F1
LookupColInfo 'Study' 2 'Q\kW' F1
Lookup['Study',1,1]=1
Lookup['Study',1,2]=2
Lookup['Study',2,1]=2
Lookup['Study',2,2]=4
Lookup['Study',3,1]=3
Lookup['Study',3,2]=6
$EndMacro
y=6
$RunMacroAfter
NewPlot Name='Curve' Table='Study' X=T Y=Q Rows=1..3 LineStyle=1 Color=Blue
SaveLookup 'Study' '{{TABLE}}'
SavePlot 'Curve' '{{PLOT}}'
$EndMacro
'@;expected=6;outputs=@('TABLE','PLOT')},
 @{name='post-export';text=@'
x=3
y=2*x
S$='inline export'
$RunMacroBefore
VarInfo x Guess=3 Lower=0 Upper=10 Units='-' Display=F2
$EndMacro
$RunMacroAfter
Export /H /V /U /N '{{AFTER}}' y
ExportText '{{TEXT}}' S$
SaveVarInfo '{{VARS}}'
Pause 0.01
Delay 1000
$EndMacro
'@;expected=6;outputs=@('AFTER','TEXT','VARS')},
 @{name='diagram-api';text=@'
$IfNot DiagramWindow
T=300 [K]
build_mode=1
$Else
build_mode=0
$EndIf
$RunMacroBefore
IF build_mode=1 THEN
AddDiagramText NAME='unrelated' TEXT='KEEP UNRELATED' LEFT=60 TOP=20 SIZE=32 FONT=1 STYLE=Plain COLOR=Blue
AddDiagramText NAME='probe_title' TEXT='Controlled Diagram probe' LEFT=60 TOP=60 SIZE=16 FONT=1 COLOR=Blue
AddDiagramInput NAME='probe_input' VARIABLE=T LEFT=60 TOP=120 SIZE=12 SHOWVARUNITS=true
AddDiagramOutput NAME='probe_output' VARIABLE=y LEFT=60 TOP=180 SIZE=12
AddDiagramLine NAME='probe_line' X1P=60 Y1P=230 X2P=400 Y2P=230 ARROWTYPE=1
AddDiagramPicture NAME='probe_picture' FILENAME='{{IMAGE}}' LEFT=60 TOP=280 SCALE=100
AddDiagramText NAME='owned' TEXT='OLD OWNED: DELETE' LEFT=60 TOP=350 SIZE=32 FONT=1 STYLE=Plain COLOR=Red
DeleteDiagramItem NAME='owned'
AddDiagramText NAME='owned' TEXT='NEW REPLACEMENT' LEFT=400 TOP=350 SIZE=32 FONT=1 STYLE=Plain COLOR=Green
AddDiagramText NAME='scratch' TEXT='DELETE_ME' LEFT=60 TOP=420 SIZE=32 FONT=1 STYLE=Plain COLOR=Red
DeleteDiagramItem NAME='scratch'
ENDIF
$EndMacro
y=6
$RunMacroAfter
IF build_mode=1 THEN
ShowWindow Diagram Width=900 px Height=600 px
Save '{{NATIVE}}'
ENDIF
$EndMacro
'@;expected=6;outputs=@('NATIVE')}
)
if($CaseName -ne 'All'){$cases=@($cases|Where-Object {$_.name -eq $CaseName})}
foreach($case in $cases) {
 $name="native-$id-$($case.name)";$program=Join-Path $w "models\$name.txt";$output=Join-Path $w "results\$name.txt"
 [IO.File]::WriteAllText($program,('$UnitSystem SI K kPa kJ mass'+"`r`n"+$case.text+"`r`n"+$export+"`r`n"))
 $runArguments=@{WorkspaceRoot=$w;ProgramPath=$program;OutputPath=$output;EesPath=$config.ees_path;TimeoutSeconds=45;KeepRunFiles=$true}
 if($case.outputs.Count) {
  $bindings=@(foreach($binding in $case.outputs){$ext=switch($binding){NATIVE{if($config.ees_architecture -eq '64-bit'){'.ees64'}else{'.ees'}} PLOT{'.jpg'} VARS{'.var'} default{'.txt'}};@{name=$binding;path="results/$name-$binding$ext"}})
  $inputs=@();if($case.name -eq 'diagram-api'){$inputs=@(@{name='IMAGE';path='examples/hx_marker.png'})}
  $manifest=Join-Path $w "models\$name.json";@{version=1;inputs=$inputs;outputs=$bindings}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $manifest -Encoding UTF8;$runArguments.ArtifactManifestPath=$manifest
 }
 $raw=& $run @runArguments;$status=$raw|ConvertFrom-Json;$actual=$null;$pass=$status.status -eq 'success' -and -not $status.ees_message_present
 if(Test-Path -LiteralPath $output){$m=[regex]::Match([IO.File]::ReadAllText($output),'(?m)^y\s+([-+0-9.E]+)');if($m.Success){$actual=[double]::Parse($m.Groups[1].Value,[Globalization.CultureInfo]::InvariantCulture);$pass=$pass -and [math]::Abs($actual-$case.expected) -lt 1e-6}else{$pass=$false}}
 $review=$pass -and $case.name -eq 'diagram-api'
 $record=[ordered]@{name=$case.name;status=if($review){'REVIEW'}elseif($pass){'PASS'}else{'FAIL'};expected=$case.expected;actual=$actual;launcher=$status;note=if($review){'Commands executed and native file produced; independent rendering and input-preservation verification is required.'}else{$null}}
 $results.Add([pscustomobject]$record)
 $status|ConvertTo-Json -Depth 10|Set-Content -LiteralPath (Join-Path $w "results\$name-status.json") -Encoding UTF8
 Write-Host "$($record.status) $($case.name) actual=$actual expected=$($case.expected)"
}
$summary=[ordered]@{edition=$config.ees_architecture;ees=$config.ees_path;results=@($results|ForEach-Object{$_})}
$summary|ConvertTo-Json -Depth 12|Set-Content -LiteralPath (Join-Path $w "results\native-macro-summary-$id.json") -Encoding UTF8
$summary|ConvertTo-Json -Depth 12
if(@($results|Where-Object {$_.status -eq 'FAIL'}).Count){throw 'A native macro regression failed; inspect the retained summary.'}
