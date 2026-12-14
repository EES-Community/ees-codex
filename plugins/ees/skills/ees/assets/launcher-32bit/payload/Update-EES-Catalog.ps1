#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'config.json'),

    [string]$ManifestPath,

    [switch]$ForceRefresh,

    [switch]$CheckOnly,

    [switch]$Yes
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-JsonAtomically {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][object]$Value
    )

    $directory = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        throw "The configuration directory does not exist: $directory"
    }
    $temporary = Join-Path $directory ('.' + [System.IO.Path]::GetFileName($Path) + '.' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [System.IO.File]::WriteAllText(
            $temporary,
            ($Value | ConvertTo-Json -Depth 8),
            (New-Object System.Text.UTF8Encoding($false))
        )
        [System.IO.File]::Copy($temporary, $Path, $true)
    }
    finally {
        if (Test-Path -LiteralPath $temporary -PathType Leaf) { Remove-Item -LiteralPath $temporary -Force }
    }
}

$resolvedConfigPath = (Resolve-Path -LiteralPath $ConfigPath -ErrorAction Stop).Path
$config = Get-Content -LiteralPath $resolvedConfigPath -Raw | ConvertFrom-Json
$installRoot = [System.IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\', '/')
if (-not ($config.PSObject.Properties.Name -contains 'install_directory')) {
    throw 'The launcher configuration does not contain install_directory.'
}
$configuredInstallRoot = [System.IO.Path]::GetFullPath([string]$config.install_directory).TrimEnd('\', '/')
if (-not $configuredInstallRoot.Equals($installRoot, [StringComparison]::OrdinalIgnoreCase)) {
    throw "The configuration belongs to a different launcher installation: $configuredInstallRoot"
}

$catalogPath = Join-Path $installRoot 'catalog\EES_Tool_Metadata.json'
if (-not (Test-Path -LiteralPath $catalogPath -PathType Leaf)) {
    throw "The installed catalog is missing: $catalogPath"
}
$statusHelper = Join-Path $installRoot 'Get-EES-UpdateStatus.ps1'
if (-not (Test-Path -LiteralPath $statusHelper -PathType Leaf)) {
    throw "The catalog update-status helper is missing: $statusHelper"
}

$statusArguments = @{
    ConfigPath = $resolvedConfigPath
    ForceRefresh = $ForceRefresh
}
if (-not [string]::IsNullOrWhiteSpace($ManifestPath)) { $statusArguments.ManifestPath = $ManifestPath }
$status = & $statusHelper @statusArguments
if (-not $status.checked) {
    throw "Catalog update status is unavailable: $($status.reason)"
}
if ($null -eq $status.catalog -or [string]::IsNullOrWhiteSpace([string]$status.catalog.latest_sha256)) {
    throw 'The trusted update manifest does not publish an EES routine catalog.'
}

if ($CheckOnly -or -not $status.catalog.update_available) {
    return [pscustomobject][ordered]@{
        status = if ($status.catalog.update_available) { 'update-available' } else { 'current' }
        changed = $false
        catalog_path = $catalogPath
        installed_sha256 = $status.catalog.installed_sha256
        latest_sha256 = $status.catalog.latest_sha256
        published_utc = $status.catalog.published_utc
        source_last_write_utc = $status.catalog.source_last_write_utc
        routine_count = $status.catalog.routine_count
    }
}

if (-not $Yes) {
    $answer = Read-Host "A newer EES routine catalog is available (published $($status.catalog.published_utc), $($status.catalog.routine_count) routines). Update it now? [y/N]"
    if ($answer -notmatch '(?i)^y(?:es)?$') {
        return [pscustomobject][ordered]@{
            status = 'declined'
            changed = $false
            catalog_path = $catalogPath
            installed_sha256 = $status.catalog.installed_sha256
            latest_sha256 = $status.catalog.latest_sha256
        }
    }
}

$catalogUri = $null
if (-not [Uri]::TryCreate([string]$status.catalog.url, [UriKind]::Absolute, [ref]$catalogUri) -or
    $catalogUri.Scheme -ne 'https' -or
    $catalogUri.Host -ne 'raw.githubusercontent.com' -or
    -not $catalogUri.AbsolutePath.StartsWith('/EES-Community/ees-codex/', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The catalog download URL is not an approved EES-Community GitHub URL.'
}

$catalogDirectory = Split-Path -Parent $catalogPath
$downloadPath = Join-Path $catalogDirectory ('.EES_Tool_Metadata.' + [Guid]::NewGuid().ToString('N') + '.download')
$backupPath = Join-Path $catalogDirectory 'EES_Tool_Metadata.previous.json'
try {
    Invoke-WebRequest -Uri $catalogUri.AbsoluteUri -UseBasicParsing -TimeoutSec 30 -Headers @{ 'User-Agent' = 'EES-Codex-Catalog-Update' } -OutFile $downloadPath
    $downloadHash = (Get-FileHash -LiteralPath $downloadPath -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($downloadHash -ne [string]$status.catalog.latest_sha256) {
        throw "The downloaded catalog failed SHA-256 verification. Expected $($status.catalog.latest_sha256); received $downloadHash."
    }

    $downloadedCatalog = Get-Content -LiteralPath $downloadPath -Raw | ConvertFrom-Json
    foreach ($requiredCollection in @('Routines', 'Categories', 'RoutineCategories', 'Signatures', 'Parameters', 'Keywords')) {
        if ($downloadedCatalog.PSObject.Properties.Name -notcontains $requiredCollection) {
            throw "The downloaded catalog is missing the required $requiredCollection collection."
        }
    }
    if ([int]$status.catalog.routine_count -gt 0 -and @($downloadedCatalog.Routines).Count -ne [int]$status.catalog.routine_count) {
        throw "The downloaded catalog routine count does not match the trusted manifest."
    }

    if (Test-Path -LiteralPath $backupPath -PathType Leaf) { Remove-Item -LiteralPath $backupPath -Force }
    [System.IO.File]::Replace($downloadPath, $catalogPath, $backupPath, $true)

    $configPaths = New-Object System.Collections.Generic.List[string]
    $configPaths.Add((Join-Path $installRoot 'config.json'))
    if (-not $resolvedConfigPath.Equals((Join-Path $installRoot 'config.json'), [StringComparison]::OrdinalIgnoreCase)) {
        $configPaths.Add($resolvedConfigPath)
    }
    if ($config.PSObject.Properties.Name -contains 'workspace_root') {
        $workspaceConfig = Join-Path ([string]$config.workspace_root) 'launcher-config.json'
        if (Test-Path -LiteralPath $workspaceConfig -PathType Leaf) { $configPaths.Add($workspaceConfig) }
    }
    foreach ($path in @($configPaths | Select-Object -Unique)) {
        try {
            $configToUpdate = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
            $configToUpdate | Add-Member -NotePropertyName catalog_sha256 -NotePropertyValue $downloadHash -Force
            $configToUpdate | Add-Member -NotePropertyName catalog_updated_utc -NotePropertyValue ([DateTimeOffset]::UtcNow.ToString('o')) -Force
            Write-JsonAtomically -Path $path -Value $configToUpdate
        }
        catch {
            Write-Warning "The catalog was updated, but configuration metadata could not be refreshed at $path`: $($_.Exception.Message)"
        }
    }

    [pscustomobject][ordered]@{
        status = 'updated'
        changed = $true
        catalog_path = $catalogPath
        backup_path = $backupPath
        previous_sha256 = $status.catalog.installed_sha256
        installed_sha256 = $downloadHash
        published_utc = $status.catalog.published_utc
        source_last_write_utc = $status.catalog.source_last_write_utc
        routine_count = @($downloadedCatalog.Routines).Count
    }
}
finally {
    if (Test-Path -LiteralPath $downloadPath -PathType Leaf) { Remove-Item -LiteralPath $downloadPath -Force }
}
