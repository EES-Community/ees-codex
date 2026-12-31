#Requires -Version 5.1
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
$macro32=Join-Path $root 'plugins\ees\skills\ees\assets\launcher-32bit\payload\EES-MacroPolicy.cs'
$macro64=Join-Path $root 'plugins\ees\skills\ees\assets\launcher-64bit\payload\EES-MacroPolicy.cs'
if((Get-FileHash -LiteralPath $macro32).Hash -ne (Get-FileHash -LiteralPath $macro64).Hash) {throw 'The shared macro validators differ between editions.'}
$count = 0
$cases = @(
    @{ok=$true; body="macro_x=3`nAssign macro_y=2*macro_x"},
    @{ok=$true; body="macro_s$='Run sample // harmless'`nAddDiagramText NAME='title' TEXT=macro_s$ X=.1 Y=.2 FONT=1 COLOR=Red"},
    @{ok=$false; body="macro_s$='a''b'"},
    @{ok=$false; body=("AddDiagramText NAME='title' TEXT='a"+[char]0x2028+"b'")},
    @{ok=$false; body=('macro_x='+('1+'*300)+'1')},
    @{ok=$false; body=('macro_s$='''+('a'*4100)+'''')},
    @{ok=$true; body="Pause 0.1`nDelay 1000"},
    @{ok=$false; body="Pause"},
    @{ok=$false; body="Pause 6`nPause 6"},
    @{ok=$false; body="macro_i=0`nREPEAT`nPause 0.1`nmacro_i=macro_i+1`nUNTIL macro_i>=2"},
    @{ok=$true; body="macro_i=0`nREPEAT`nmacro_y=macro_i*2`nmacro_i=macro_i+1`nUNTIL macro_i>=3"},
    @{ok=$true; body="IF 3>2 THEN`nmacro_y=4`nELSE`nmacro_y=5`nENDIF"},
    @{ok=$true; body="AddDiagramInput NAME='input' VARIABLE=T X=.1 Y=.2 SHOWVARUNITS=true`nAddDiagramOutput NAME='out' VARIABLE=Q LEFT=50 TOP=200`nAddDiagramLine NAME='arrow' X1=.1 Y1=.2 X2=.8 Y2=.2 ARROWTYPE=1`nDeleteDiagramItem NAME='old'"},
    @{ok=$true; body="ShowWindow Diagram Width=800 px Height=600 px`nHideWindow Equations`nVarInfo T Guess=300 Lower=200 Upper=500 Units='K' Display=F1"},
    @{ok=$true; body="NewLookup 'Study' Rows=3 Cols=2`nLookup['Study',1,1]=300`nLookupColInfo 'Study' 1 'T\K' F1`nNewTable 'Sweep' Rows=3 T Q"},
    @{ok=$true; body="NewPlot Name='Curve' Table='Study' X=T Y=Q Rows=1..3 LineStyle=1 Color=Blue`nModifyAxis X Name='Curve' Min=0 Max=3 Linear"},
    @{ok=$true; body="{Run 'bad.exe'}`n// Include 'bad.emf'`nmacro_x=2"},
    @{ok=$false; body="Run 'bad.exe'"}, @{ok=$false; body="Include 'bad.emf'"},
    @{ok=$false; body="CallMacro 'Macro 1'"}, @{ok=$false; body="Excel.FileOpen 'book.xlsx'"},
    @{ok=$false; body="Serial.Open 1"}, @{ok=$false; body="Copy Diagram"},
    @{ok=$false; body="Paste"}, @{ok=$false; body="ClearClipboard"},
    @{ok=$false; body="SetDirectory 'C:\Temp'"}, @{ok=$false; body="DefVarInfo A Units='K'"},
    @{ok=$false; body="Input 'value' x"}, @{ok=$false; body="MessageDialog 'hello'"},
    @{ok=$false; body="Font 24"}, @{ok=$false; body="StopCrit Iterations=10000"},
    @{ok=$false; body="GOTO loop"}, @{ok=$false; body="ONERROR GOTO done"},
    @{ok=$false; body="Save"}, @{ok=$false; body="Save 'C:\outside.ees'"},
    @{ok=$false; body="macro_path$='C:\outside.ees'`nSave macro_path$"},
    @{ok=$false; body="AddDiagramPicture NAME='p' FILENAME='C:\outside.png'"},
    @{ok=$false; body="DeleteDiagramItem /ALL"},
    @{ok=$false; body="UnknownCommand X=1"}, @{ok=$false; body="Run='bad.exe'"},
    @{ok=$false; body="AddDiagramSurprise NAME='x'"},
    @{ok=$false; body="macro_i=0`nRepeat`nmacro_i=macro_i+1`nUntil (macro_i>=3"},
    @{ok=$false; body="macro_i=0`nRepeat`nmacro_j=0`nRepeat`nmacro_j=macro_j+1`nUntil macro_j>=3`nmacro_i=macro_i+1`nUntil macro_i>=3"},
    @{ok=$false; body="macro_x=GetFirstFile$('*.txt')"},
    @{ok=$false; body="macro_x=2; Run 'bad.exe'"},
    @{ok=$false; body="macro_x=2`n`$Include 'bad.emf'"},
    @{ok=$false; body="IF 1>0 THEN Run 'bad.exe'"},
    @{ok=$false; body="IF 1>0 THEN`nIF 2>1 THEN`nENDIF`nENDIF"},
    @{ok=$false; body="REPEAT`nmacro_x=2`nUNTIL macro_x>5"},
    @{ok=$false; body="macro_i=0`nREPEAT`nmacro_i=macro_i+1`nUNTIL macro_i>=1001"},
    @{ok=$false; body="macro_i=0`nREPEAT`nIF 1>0 THEN`nmacro_i=macro_i+1`nENDIF`nUNTIL macro_i>=3"},
    @{ok=$false; body="NewLookup 'C:\bad.lkt' Rows=3 Cols=2"},
    @{ok=$false; body="AddDiagramText NAME='title' TEXT='unterminated"},
    @{ok=$false; body="AddDiagramText NAME='title' TEXT='ok' SURPRISE=1"},
    @{ok=$false; body="AddDiagramText NAME='title' TEXT='ok' X=.1 LEFT=50"},
    @{ok=$false; body="AddDiagramLine NAME='line' X1=.1 Y1=.2"},
    @{ok=$false; body="AddDiagramText NAME='x' TEXT='x' FONT=1.5"},
    @{ok=$false; body="NewTable 'Sweep' Rows=2.5 x y"},
    @{ok=$false; body="LookupColInfo 'Study' 1.5 'T'"},
    @{ok=$false; body="macro_i=0`nREPEAT`nUpdateDiagram`nmacro_i=macro_i+1`nUNTIL macro_i>=2"},
    @{ok=$true; body="UpdateDiagram`nCheck`nResetGuesses`nUpdateGuesses`nLogFileName"},
    @{ok=$true; body="NewPlot Name='Curve' Table='Study' X=T Y=Q Rows=1..3`nModifyPlot Name='Curve' LineStyle=1 Color=Red`nAddPlotText Name='Curve' Text='Temperature' X=.2 Y=.8`nAddPlotLine Name='Curve' X1=.1 Y1=.1 X2=.8 Y2=.8"},
    @{ok=$false; body="ShowWindow ErrorMessages"},
    @{ok=$false; body="LogFileName 'C:\outside.log'"},
    @{ok=$false; body="NewLookup 'Huge' Rows=100000 Cols=2"},
    @{ok=$false; body="NewLookup 'Huge' Rows=10000 Cols=256"},
    @{ok=$false; body="macro_i=0`nREPEAT`nNewLookup 'Repeated' Rows=100 Cols=10`nmacro_i=macro_i+1`nUNTIL macro_i>=10"},
    @{ok=$false; body="IF 1>0 THEN`nmacro_x=2"}
)
foreach ($edition in '32bit','64bit') {
    $payload = Join-Path $root "plugins\ees\skills\ees\assets\launcher-$edition\payload"
    . (Join-Path $payload 'EES-ProgramPolicy.ps1')
    foreach ($case in $cases) {
        $program = '$RunMacroBefore' + "`n" + $case.body + "`n" + '$EndMacro' + "`nx=2`n" + '$Export ''{{OUTPUT_FILE}}'' x'
        $accepted=$true
        try { $null=Assert-EesProgramPolicy -Text $program -PrimaryOutputDeclared $true } catch { $accepted=$false }
        if ($accepted -ne $case.ok) { throw "${edition}: unexpected acceptance=$accepted for $($case.body)" }
        $count++
    }
    foreach ($cmd in @("Save '{{NATIVE}}'", "AddDiagramPicture NAME='p' FILENAME='{{IMAGE}}'")) {
        $p='$RunMacroAfter'+"`n"+$cmd+"`n"+'$EndMacro'+"`nx=2`n"+'$Export ''{{OUTPUT_FILE}}'' x'
        $null=Assert-EesProgramPolicy -Text $p -PrimaryOutputDeclared $true -InputBindingNames @('IMAGE' | Where-Object {$cmd -match 'Picture'}) -OutputBindingNames @('NATIVE' | Where-Object {$cmd -notmatch 'Picture'})
        $count++
    }
    foreach ($body in @("SolveTable /S 'Study' Rows=1..3",'Minimize Q x /Method=Golden /MaxIt=50 /RelTol=1e-4','Uncertainty y x=A0.1')) {
        $rejected=$false;try {$null=[EesMacro09.Parser]::Validate('$RunMacroAfter'+"`n"+$body+"`n"+'$EndMacro')}catch{$rejected=$true};if(-not $rejected){throw "Unverified dispatch accepted: $body"};$count++
    }
    foreach($body in @("Export /H /V /U /N '{{DATA}}' x, y", "ExportText '{{DATA}}' S$[1] S$[2]")) {
        $v=[EesMacro09.Parser]::Validate('$RunMacroAfter'+"`n"+$body+"`n"+'$EndMacro')
        if($v.Uses.Count -ne 1 -or $v.Uses[0].name -ne 'DATA'){throw 'Macro export did not bind its file.'};$count++
    }
    foreach($body in @("Export /A '{{DATA}}' x", "Export 'Clipboard' x", "Export '{{OUTPUT_FILE}}' x", "macro_i=0`nREPEAT`nSave '{{DATA}}'`nmacro_i=macro_i+1`nUNTIL macro_i>=2")) {
        $denied=$false;try{$null=[EesMacro09.Parser]::Validate('$RunMacroBefore'+"`n"+$body+"`n"+'$EndMacro')}catch{$denied=$true}
        if(-not $denied){throw "Unsafe macro file operation accepted: $body"};$count++
    }
    foreach ($header in @("`$RunMacroBefore 'external.emf'",'$RunMacroAfter /A', ('$RunMacroBefore // ok' + "`n" + '$RunMacroAfter'))) {
        $denied=$false;try {$null=[EesMacro09.Parser]::Validate($header+"`n"+'$EndMacro')} catch {$denied=$true}
        if(-not $denied){throw "Accepted malformed/external header: $header"};$count++
    }
    foreach($name in @('NUL','COM1','PRN')) {
        $denied=$false
        try {$null=Assert-EesProgramPolicy -Text ('$Export ''{{OUTPUT_FILE}}'' x'+"`n"+'$Export ''{{'+$name+'}}'' x') -PrimaryOutputDeclared $true -OutputBindingNames @($name)}catch{$denied=$true}
        if(-not $denied){throw "Reserved device binding accepted: $name"};$count++
    }
}
[ordered]@{status='PASS'; checks=$count; editions=@('32bit','64bit')} | ConvertTo-Json
