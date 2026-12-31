#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$ConfigPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-DeclaredModes {
    param(
        [object]$Capabilities,
        [string]$PropertyName
    )

    if ($null -eq $Capabilities -or -not ($Capabilities.PSObject.Properties.Name -contains $PropertyName)) {
        return $null
    }
    $modes = @($Capabilities.$PropertyName)
    if ($modes.Count -eq 0 -or @($modes | Where-Object { $_ -notin @('Compact', 'Full') }).Count -gt 0) {
        return $null
    }
    return @($modes | Select-Object -Unique)
}

function Test-HelperParameters {
    param(
        [string]$HelperPath,
        [string[]]$RequiredParameters
    )

    if (-not (Test-Path -LiteralPath $HelperPath -PathType Leaf)) { return $false }
    try { $command = Get-Command -Name $HelperPath -ErrorAction Stop }
    catch { return $false }
    foreach ($parameterName in $RequiredParameters) {
        if (-not $command.Parameters.ContainsKey($parameterName)) { return $false }
    }
    return $true
}

$resolvedConfigPath = (Resolve-Path -LiteralPath $ConfigPath -ErrorAction Stop).Path
$config = Get-Content -LiteralPath $resolvedConfigPath -Raw | ConvertFrom-Json
if (-not ($config.PSObject.Properties.Name -contains 'install_directory') -or
    [string]::IsNullOrWhiteSpace([string]$config.install_directory)) {
    throw 'Launcher configuration does not contain a usable install_directory.'
}
$installDirectory = [System.IO.Path]::GetFullPath([string]$config.install_directory)
$capabilities = if ($config.PSObject.Properties.Name -contains 'capabilities') { $config.capabilities } else { $null }

$catalogModes = @(Get-DeclaredModes -Capabilities $capabilities -PropertyName 'catalog_detail_modes' | Where-Object { $null -ne $_ })
$catalogSource = 'declared'
if ($catalogModes.Count -eq 0) {
    $catalogSource = 'inspected'
    $searchHelper = Join-Path $installDirectory 'Search-EES-Library.ps1'
    $routineHelper = Join-Path $installDirectory 'Get-EES-Routine.ps1'
    if ((Test-HelperParameters -HelperPath $searchHelper -RequiredParameters @('Query', 'Limit', 'Detail')) -and
        (Test-HelperParameters -HelperPath $routineHelper -RequiredParameters @('RoutineID', 'Detail'))) {
        $catalogModes = @('Compact', 'Full')
    }
    else {
        $catalogSource = 'legacy'
        $catalogModes = @('Full')
    }
}

$resultModes = @(Get-DeclaredModes -Capabilities $capabilities -PropertyName 'result_detail_modes' | Where-Object { $null -ne $_ })
$resultSource = 'declared'
if ($resultModes.Count -eq 0) {
    $resultSource = 'inspected'
    $resultHelper = Join-Path $installDirectory 'Get-EES-Result.ps1'
    if (Test-HelperParameters -HelperPath $resultHelper -RequiredParameters @('Path', 'Variable', 'Pattern', 'Detail')) {
        $resultModes = @('Compact', 'Full')
    }
    else {
        $resultSource = 'legacy'
        $resultModes = @()
    }
}

$catalogCompact = $catalogModes -contains 'Compact'
$resultCompact = $resultModes -contains 'Compact'
$runModes = @()
if ($null -ne $capabilities -and $capabilities.PSObject.Properties.Name -contains 'run_modes') {
    $runModes = @($capabilities.run_modes | Where-Object { $_ -eq 'Solve' } | Select-Object -Unique)
}
$validatedArtifactsCapable = ($null -ne $capabilities -and
    $capabilities.PSObject.Properties.Name -contains 'validated_artifact_manifest' -and
    $capabilities.validated_artifact_manifest -eq $true)
$thermodynamicReferenceCapable = ($null -ne $capabilities -and
    $capabilities.PSObject.Properties.Name -contains 'thermodynamic_reference_directive' -and
    $capabilities.thermodynamic_reference_directive -eq $true)
$updateNotificationsCapable = ($null -ne $capabilities -and
    $capabilities.PSObject.Properties.Name -contains 'update_notifications' -and
    $capabilities.update_notifications -eq $true -and
    (Test-Path -LiteralPath (Join-Path $installDirectory 'Get-EES-UpdateStatus.ps1') -PathType Leaf))
$catalogUpdatesCapable = ($null -ne $capabilities -and
    $capabilities.PSObject.Properties.Name -contains 'catalog_updates' -and
    $capabilities.catalog_updates -eq $true -and
    (Test-Path -LiteralPath (Join-Path $installDirectory 'Update-EES-Catalog.ps1') -PathType Leaf))
$runCapabilitySource = 'declared'
$inlineMacrosCapable = ($null -ne $capabilities -and
    $capabilities.PSObject.Properties.Name -contains 'inline_macros' -and
    $capabilities.inline_macros -is [bool] -and
    $capabilities.inline_macros -eq $true -and
    $capabilities.PSObject.Properties.Name -contains 'inline_macro_policy_version' -and
    [string]$capabilities.inline_macro_policy_version -eq '1' -and
    (Test-Path -LiteralPath (Join-Path $installDirectory 'EES-MacroPolicy.cs') -PathType Leaf))
$nativeDocumentCapable = ($inlineMacrosCapable -and
    $capabilities.PSObject.Properties.Name -contains 'native_document_output' -and
    $capabilities.native_document_output -is [bool] -and
    $capabilities.native_document_output -eq $true)
if ($runModes.Count -eq 0 -or -not $validatedArtifactsCapable) {
    $runHelper = Join-Path $installDirectory 'Run-EES.ps1'
    $policyHelper = Join-Path $installDirectory 'EES-ProgramPolicy.ps1'
    if (Test-HelperParameters -HelperPath $runHelper -RequiredParameters @('ProgramPath', 'OutputPath', 'ArtifactManifestPath')) {
        if ($runModes.Count -eq 0) { $runModes = @('Solve') }
        if (Test-Path -LiteralPath $policyHelper -PathType Leaf) { $validatedArtifactsCapable = $true }
        $runCapabilitySource = 'inspected'
    }
    else { $runCapabilitySource = 'legacy' }
}
$eesMessageCaptureCapable = $false
$eesMessageDetectionSource = 'legacy'
if ($null -ne $capabilities -and
    $capabilities.PSObject.Properties.Name -contains 'ees_message_capture' -and
    $capabilities.ees_message_capture -eq $true) {
    $eesMessageCaptureCapable = $true
    $eesMessageDetectionSource = 'declared'
}
$eesMessageCaptureEnabled = $false
$eesMessageMinimumFileVersion = [version]'12.3.5.8'
if ($config.PSObject.Properties.Name -contains 'ees_message_capture_minimum_file_version') {
    try { $eesMessageMinimumFileVersion = [version][string]$config.ees_message_capture_minimum_file_version }
    catch { $eesMessageMinimumFileVersion = [version]'12.3.5.8' }
}
if ($eesMessageCaptureCapable -and
    $config.PSObject.Properties.Name -contains 'ees_path' -and
    -not [string]::IsNullOrWhiteSpace([string]$config.ees_path) -and
    (Test-Path -LiteralPath ([string]$config.ees_path) -PathType Leaf)) {
    $selectedVersionInfo = (Get-Item -LiteralPath ([string]$config.ees_path)).VersionInfo
    $selectedFileVersion = [version]('{0}.{1}.{2}.{3}' -f $selectedVersionInfo.FileMajorPart, $selectedVersionInfo.FileMinorPart, $selectedVersionInfo.FileBuildPart, $selectedVersionInfo.FilePrivatePart)
    $eesMessageCaptureEnabled = $selectedFileVersion -ge $eesMessageMinimumFileVersion
}
elseif ($eesMessageCaptureCapable -and $config.PSObject.Properties.Name -contains 'ees_message_capture_enabled_at_install') {
    $eesMessageCaptureEnabled = $config.ees_message_capture_enabled_at_install -eq $true
}
[ordered]@{
    launcher_version = if ($config.PSObject.Properties.Name -contains 'version') { [string]$config.version } else { $null }
    launcher_api_level = if ($config.PSObject.Properties.Name -contains 'launcher_api_level') { $config.launcher_api_level } else { $null }
    catalog_detail_modes = @($catalogModes)
    result_detail_modes = @($resultModes)
    catalog_detection_source = $catalogSource
    result_detection_source = $resultSource
    run_detection_source = $runCapabilitySource
    ees_message_detection_source = $eesMessageDetectionSource
    use_compact_catalog = $catalogCompact
    use_compact_results = $resultCompact
    run_modes = @($runModes)
    validated_artifact_manifest_capable = $validatedArtifactsCapable
    inline_macros_capable = $inlineMacrosCapable
    inline_macro_policy_version = if ($inlineMacrosCapable) { 1 } else { $null }
    native_document_output_capable = $nativeDocumentCapable
    thermodynamic_reference_directive_capable = $thermodynamicReferenceCapable
    update_notifications_capable = $updateNotificationsCapable
    catalog_updates_capable = $catalogUpdatesCapable
    ees_message_capture_capable = $eesMessageCaptureCapable
    use_ees_message_capture = $eesMessageCaptureEnabled
    use_legacy_catalog_fallback = -not $catalogCompact
    use_raw_result_fallback = -not $resultCompact
    update_recommended = -not ($catalogCompact -and $resultCompact -and $eesMessageCaptureCapable -and
        ($runModes -contains 'Solve') -and $validatedArtifactsCapable -and $thermodynamicReferenceCapable -and
        $updateNotificationsCapable -and $catalogUpdatesCapable -and $inlineMacrosCapable)
} | ConvertTo-Json -Depth 5 -Compress
