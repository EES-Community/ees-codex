#Requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$releaseManifestPath = Join-Path $repositoryRoot 'update\latest.json'
$releaseManifest = Get-Content -LiteralPath $releaseManifestPath -Raw | ConvertFrom-Json
$canonicalCatalog = Join-Path $repositoryRoot 'catalog\EES_Tool_Metadata.json'
$publisher = Join-Path $repositoryRoot 'tools\Publish-EES-Catalog.ps1'
$scratchRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('ees-codex-catalog-update-test-' + [Guid]::NewGuid().ToString('N'))
$resolvedTempRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
$resolvedScratchRoot = [System.IO.Path]::GetFullPath($scratchRoot)
Assert-True ($resolvedScratchRoot.StartsWith($resolvedTempRoot, [StringComparison]::OrdinalIgnoreCase)) 'Refusing to use a catalog-test path outside the system temporary directory.'

try {
    Assert-True (Test-Path -LiteralPath $canonicalCatalog -PathType Leaf) 'The canonical GitHub catalog is missing.'
    Assert-True ((Get-FileHash -LiteralPath $canonicalCatalog -Algorithm SHA256).Hash -eq [string]$releaseManifest.catalog.sha256) 'The canonical GitHub catalog does not match the release manifest.'
    $rawCatalogObject = (& git -C $repositoryRoot hash-object --no-filters -- $canonicalCatalog).Trim()
    Assert-True ($LASTEXITCODE -eq 0) 'Unable to hash the canonical catalog without Git filters.'
    $filteredCatalogObject = (& git -C $repositoryRoot hash-object --path='catalog/EES_Tool_Metadata.json' -- $canonicalCatalog).Trim()
    Assert-True ($LASTEXITCODE -eq 0) 'Unable to hash the canonical catalog with its Git attributes.'
    Assert-True ($rawCatalogObject -eq $filteredCatalogObject) 'Git attributes would change the canonical catalog bytes and invalidate the published SHA-256.'

    $publisherTokens = $null
    $publisherParseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($publisher, [ref]$publisherTokens, [ref]$publisherParseErrors)
    Assert-True (@($publisherParseErrors).Count -eq 0) 'The catalog publisher script does not parse.'

    foreach ($edition in @('launcher-32bit', 'launcher-64bit')) {
        $assetRoot = Join-Path $repositoryRoot "plugins\ees\skills\ees\assets\$edition"
        $installRoot = Join-Path $scratchRoot $edition
        $catalogDirectory = Join-Path $installRoot 'catalog'
        New-Item -ItemType Directory -Path $catalogDirectory -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $assetRoot 'payload\Get-EES-UpdateStatus.ps1') -Destination $installRoot
        Copy-Item -LiteralPath (Join-Path $assetRoot 'payload\Update-EES-Catalog.ps1') -Destination $installRoot
        Copy-Item -LiteralPath $canonicalCatalog -Destination (Join-Path $catalogDirectory 'EES_Tool_Metadata.json')

        $configPath = Join-Path $installRoot 'config.json'
        $config = [ordered]@{
            version = [string]$releaseManifest.launcher_version
            install_directory = $installRoot
            catalog_path = Join-Path $catalogDirectory 'EES_Tool_Metadata.json'
            update_check_enabled = $true
            update_manifest_url = 'https://raw.githubusercontent.com/EES-Community/ees-codex/main/update/latest.json'
            update_url = 'https://github.com/EES-Community/ees-codex'
            update_check_interval_hours = 24
            catalog_update_enabled = $true
        }
        [System.IO.File]::WriteAllText($configPath, ($config | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))

        $updater = Join-Path $installRoot 'Update-EES-Catalog.ps1'
        $current = & $updater -ConfigPath $configPath -ManifestPath $releaseManifestPath -ForceRefresh -CheckOnly
        Assert-True ($current.status -eq 'current' -and -not $current.changed) "$edition did not recognize the current catalog."

        [System.IO.File]::AppendAllText((Join-Path $catalogDirectory 'EES_Tool_Metadata.json'), [Environment]::NewLine, (New-Object System.Text.UTF8Encoding($false)))
        $available = & $updater -ConfigPath $configPath -ManifestPath $releaseManifestPath -ForceRefresh -CheckOnly
        Assert-True ($available.status -eq 'update-available' -and -not $available.changed) "$edition did not detect a different catalog hash."
        Assert-True ([string]$available.latest_sha256 -eq [string]$releaseManifest.catalog.sha256) "$edition reported the wrong latest catalog hash."
    }

    [pscustomobject]@{
        status = 'success'
        editions_tested = 2
        catalog_sha256 = [string]$releaseManifest.catalog.sha256
        publisher_parsed = $true
    }
}
finally {
    if (Test-Path -LiteralPath $resolvedScratchRoot -PathType Container) {
        $verifiedScratch = [System.IO.Path]::GetFullPath($resolvedScratchRoot)
        if ($verifiedScratch.StartsWith($resolvedTempRoot, [StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $verifiedScratch -Recurse -Force
        }
    }
}
