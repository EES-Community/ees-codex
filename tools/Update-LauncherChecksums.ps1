#Requires -Version 5.1
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
foreach($edition in '32bit','64bit') {
    $asset=Join-Path $root "plugins\ees\skills\ees\assets\launcher-$edition"
    $lines=@(Get-ChildItem -LiteralPath $asset -File -Recurse | Where-Object Name -ne 'SHA256SUMS.txt' | Sort-Object FullName | ForEach-Object {
        $relative=$_.FullName.Substring($asset.Length+1).Replace([char]92,[char]47)
        '{0}  {1}' -f (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant(),$relative
    })
    [IO.File]::WriteAllText((Join-Path $asset 'SHA256SUMS.txt'),(($lines -join "`n")+"`n"),(New-Object Text.UTF8Encoding($false)))
    Write-Output "$edition`: $($lines.Count) packaged file hashes"
}
