#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$SourcePath = 'C:\EES_Dev - Work\Userlib\EES_System\EES_Tool_Metadata.json',

    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),

    [switch]$SkipTests,

    [switch]$Commit,

    [switch]$Push
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

if ($Push -and -not $Commit) { throw '-Push requires -Commit.' }

function Write-Utf8Json {
    param([string]$Path, [object]$Value, [int]$Depth = 10)
    $directory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
    }
    $json = ($Value | ConvertTo-Json -Depth $Depth).Replace("`r`n", "`n")
    [System.IO.File]::WriteAllText($Path, ($json + "`n"), (New-Object System.Text.UTF8Encoding($false)))
}

function Set-TextReplacement {
    param(
        [string]$Path,
        [string]$Pattern,
        [string]$Replacement
    )
    $text = Get-Content -LiteralPath $Path -Raw
    if (-not [regex]::IsMatch($text, $Pattern)) { throw "Expected text was not found in $Path using pattern: $Pattern" }
    $updated = [regex]::Replace($text, $Pattern, $Replacement)
    if ($updated -cne $text) {
        [System.IO.File]::WriteAllText($Path, $updated, (New-Object System.Text.UTF8Encoding($false)))
    }
}

function Update-PackageHashes {
    param([string]$AssetRoot)
    $hashManifest = Join-Path $AssetRoot 'SHA256SUMS.txt'
    $lines = @(Get-ChildItem -LiteralPath $AssetRoot -File -Recurse | Where-Object {
        $_.FullName -ne $hashManifest
    } | Sort-Object FullName | ForEach-Object {
        $relative = $_.FullName.Substring($AssetRoot.Length + 1).Replace('\', '/')
        $hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        "$hash  $relative"
    })
    [System.IO.File]::WriteAllText(
        $hashManifest,
        (($lines -join "`n") + "`n"),
        (New-Object System.Text.UTF8Encoding($false))
    )
}

$resolvedRepository = (Resolve-Path -LiteralPath $RepositoryRoot -ErrorAction Stop).Path
$resolvedSource = (Resolve-Path -LiteralPath $SourcePath -ErrorAction Stop).Path
if (-not (Test-Path -LiteralPath (Join-Path $resolvedRepository '.git'))) {
    throw "RepositoryRoot is not an EES Codex Git checkout: $resolvedRepository"
}
if ($Commit) {
    $initialStatus = @(& git -C $resolvedRepository status --porcelain)
    if ($LASTEXITCODE -ne 0) { throw 'Unable to read Git status.' }
    if ($initialStatus.Count -gt 0) { throw 'The Git worktree must be clean before using -Commit.' }
    if ($Push) {
        $currentBranch = (& git -C $resolvedRepository branch --show-current).Trim()
        if ($LASTEXITCODE -ne 0 -or $currentBranch -ne 'main') {
            throw '-Push publishes the catalog used by launchers and therefore requires the checked-out branch to be main.'
        }
    }
}

$sourceCatalog = Get-Content -LiteralPath $resolvedSource -Raw | ConvertFrom-Json
foreach ($requiredCollection in @('Routines', 'Categories', 'RoutineCategories', 'Signatures', 'Parameters', 'Keywords')) {
    if ($sourceCatalog.PSObject.Properties.Name -notcontains $requiredCollection) {
        throw "The source catalog is missing the required $requiredCollection collection."
    }
}
$sourceItem = Get-Item -LiteralPath $resolvedSource
$sourceHash = (Get-FileHash -LiteralPath $resolvedSource -Algorithm SHA256).Hash.ToUpperInvariant()
$sourceLastWriteUtc = $sourceItem.LastWriteTimeUtc.ToString('o')
$publishedUtc = [DateTimeOffset]::UtcNow.ToString('o')
$rowCounts = [ordered]@{
    routines = @($sourceCatalog.Routines).Count
    categories = @($sourceCatalog.Categories).Count
    routine_categories = @($sourceCatalog.RoutineCategories).Count
    signatures = @($sourceCatalog.Signatures).Count
    parameters = @($sourceCatalog.Parameters).Count
    keywords = @($sourceCatalog.Keywords).Count
}
$routineIds = @($sourceCatalog.Routines | ForEach-Object { [string]$_.RoutineID } | Sort-Object -Unique)
$signatureRoutineIds = @($sourceCatalog.Signatures | ForEach-Object { [string]$_.RoutineID } | Sort-Object -Unique)
$signatureOnlyCount = @(Compare-Object -ReferenceObject $routineIds -DifferenceObject $signatureRoutineIds | Where-Object SideIndicator -eq '=>').Count
$searchableRoutineCount = $rowCounts.routines + $signatureOnlyCount

$canonicalCatalog = Join-Path $resolvedRepository 'catalog\EES_Tool_Metadata.json'
$canonicalDirectory = Split-Path -Parent $canonicalCatalog
if (-not (Test-Path -LiteralPath $canonicalDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $canonicalDirectory -Force | Out-Null
}
[System.IO.File]::Copy($resolvedSource, $canonicalCatalog, $true)

$editions = @('launcher-32bit', 'launcher-64bit')
foreach ($edition in $editions) {
    $assetRoot = Join-Path $resolvedRepository "plugins\ees\skills\ees\assets\$edition"
    $payloadCatalog = Join-Path $assetRoot 'payload\catalog\EES_Tool_Metadata.json'
    [System.IO.File]::Copy($resolvedSource, $payloadCatalog, $true)

    $manifestPath = Join-Path $assetRoot 'manifest.json'
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    $manifest.catalog.routine_count = $rowCounts.routines
    $manifest.catalog.source_sha256 = $sourceHash
    Write-Utf8Json -Path $manifestPath -Value $manifest

    $installerPath = Join-Path $assetRoot 'Install-EES-Codex-Launcher.ps1'
    Set-TextReplacement -Path $installerPath -Pattern "catalog_sha256\s*=\s*'[0-9A-Fa-f]{64}'" -Replacement "catalog_sha256 = '$sourceHash'"
    Set-TextReplacement -Path $installerPath -Pattern "Write-Host 'Catalog:\s+EES_Tool_Metadata\.json \(schema 1, [0-9,]+ routines\)'" -Replacement "Write-Host 'Catalog:   EES_Tool_Metadata.json (schema 1, $($rowCounts.routines) routines)'"

    $installationTest = Join-Path $assetRoot 'payload\Test-Installation.ps1'
    Set-TextReplacement -Path $installationTest -Pattern "catalogInfo\.catalog_sha256 -ne '[0-9A-Fa-f]{64}'" -Replacement "catalogInfo.catalog_sha256 -ne '$sourceHash'"
    Set-TextReplacement -Path $installationTest -Pattern 'catalogInfo\.row_counts\.routines -ne [0-9]+' -Replacement "catalogInfo.row_counts.routines -ne $($rowCounts.routines)"
    Set-TextReplacement -Path $installationTest -Pattern 'catalogInfo\.searchable_routines -ne [0-9]+' -Replacement "catalogInfo.searchable_routines -ne $searchableRoutineCount"
    Set-TextReplacement -Path $installationTest -Pattern 'catalogInfo\.signature_only_routines -ne [0-9]+' -Replacement "catalogInfo.signature_only_routines -ne $signatureOnlyCount"
    Set-TextReplacement -Path $installationTest -Pattern 'catalogInfo\.row_counts\.signatures -ne [0-9]+' -Replacement "catalogInfo.row_counts.signatures -ne $($rowCounts.signatures)"
    Set-TextReplacement -Path $installationTest -Pattern 'catalogInfo\.row_counts\.parameters -ne [0-9]+' -Replacement "catalogInfo.row_counts.parameters -ne $($rowCounts.parameters)"

    $catalogDoc = Join-Path $assetRoot 'docs\CATALOG.md'
    $snapshotSentence = "The packaged schema-version 1 file contains $($rowCounts.routines) routine rows, $($rowCounts.categories) categories, $($rowCounts.routine_categories.ToString('N0')) routine-category relationships, $($rowCounts.keywords.ToString('N0')) keywords, $($rowCounts.signatures.ToString('N0')) signatures, and $($rowCounts.parameters.ToString('N0')) parameter rows. Its SHA-256 is ``$sourceHash``."
    Set-TextReplacement -Path $catalogDoc -Pattern 'The packaged schema-version 1 file contains[^\r\n]+' -Replacement $snapshotSentence
    $searchableSentence = if ($signatureOnlyCount -gt 0) {
        "The helper exposes $searchableRoutineCount searchable routine views. It derives $signatureOnlyCount clearly marked ``signature_only`` view(s) from signature rows that do not yet have corresponding ``Routines`` rows. These in-memory relationship repairs do not modify the source file or merge another catalog."
    }
    else {
        "The helper exposes the same $searchableRoutineCount routines as searchable views; the current snapshot has no signature-only routines. Any in-memory relationship normalization performed by the helper does not modify the source file or merge another catalog."
    }
    Set-TextReplacement -Path $catalogDoc -Pattern 'The helper exposes[^\r\n]+' -Replacement $searchableSentence
}

$releaseManifestPath = Join-Path $resolvedRepository 'update\latest.json'
$releaseManifest = Get-Content -LiteralPath $releaseManifestPath -Raw | ConvertFrom-Json
$catalogRelease = [pscustomobject][ordered]@{
    schema_version = 1
    sha256 = $sourceHash
    url = 'https://raw.githubusercontent.com/EES-Community/ees-codex/main/catalog/EES_Tool_Metadata.json'
    published_utc = $publishedUtc
    source_last_write_utc = $sourceLastWriteUtc
    routine_count = $rowCounts.routines
}
$releaseManifest | Add-Member -NotePropertyName catalog -NotePropertyValue $catalogRelease -Force
Write-Utf8Json -Path $releaseManifestPath -Value $releaseManifest

$upstreamPath = Join-Path $resolvedRepository 'UPSTREAM.json'
$upstream = Get-Content -LiteralPath $upstreamPath -Raw | ConvertFrom-Json
$upstream.catalog_metadata.source_last_write_utc = $sourceLastWriteUtc
$upstream.catalog_metadata.source_size_bytes = $sourceItem.Length
$upstream.catalog_metadata.source_sha256 = $sourceHash
$upstream.catalog_metadata.schema_version = [int]$sourceCatalog.version
$upstream.catalog_metadata.row_counts = [pscustomobject]$rowCounts
Write-Utf8Json -Path $upstreamPath -Value $upstream

foreach ($edition in $editions) {
    $assetRoot = Join-Path $resolvedRepository "plugins\ees\skills\ees\assets\$edition"
    Update-PackageHashes -AssetRoot $assetRoot
}

if (-not $SkipTests) {
    & (Join-Path $resolvedRepository 'tests\Test-UpdateNotifications.ps1') | Out-Host
    if (-not $?) { throw 'Update notification tests failed.' }
    & (Join-Path $resolvedRepository 'tests\Test-CoordinatedRelease.ps1') | Out-Host
    if (-not $?) { throw 'Coordinated release tests failed.' }
}

if ($Commit) {
    & git -C $resolvedRepository add --all
    if ($LASTEXITCODE -ne 0) { throw 'git add failed.' }
    & git -C $resolvedRepository commit -m "Update EES routine catalog ($($sourceHash.Substring(0,12)))"
    if ($LASTEXITCODE -ne 0) { throw 'git commit failed.' }
    if ($Push) {
        & git -C $resolvedRepository push origin main
        if ($LASTEXITCODE -ne 0) { throw 'git push failed.' }
    }
}

[pscustomobject][ordered]@{
    status = 'success'
    source_path = $resolvedSource
    repository_root = $resolvedRepository
    sha256 = $sourceHash
    source_last_write_utc = $sourceLastWriteUtc
    published_utc = $publishedUtc
    row_counts = [pscustomobject]$rowCounts
    committed = [bool]$Commit
    pushed = [bool]$Push
}
