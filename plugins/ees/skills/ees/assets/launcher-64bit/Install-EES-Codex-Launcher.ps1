#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$InstallDirectory,
    [string]$WorkspaceDirectory,
    [string]$EesPath,
    [switch]$SkipTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Resolve-EesInstallation {
    param(
        [string]$RequestedPath,
        [ValidateSet('Any', '32-bit', '64-bit')]
        [string]$RequiredArchitecture = 'Any'
    )

    $candidates = if ($RequestedPath) {
        @($RequestedPath)
    }
    elseif ($RequiredArchitecture -eq '32-bit') {
        @('C:\EES32\ees.exe')
    }
    elseif ($RequiredArchitecture -eq '64-bit') {
        @('C:\EES64\ees64.exe')
    }
    else {
        @('C:\EES64\ees64.exe', 'C:\EES32\ees.exe')
    }

    foreach ($candidate in $candidates) {
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            continue
        }
        $resolved = (Resolve-Path -LiteralPath $candidate).Path
        $leaf = [System.IO.Path]::GetFileName($resolved)
        if ($leaf -notin @('ees64.exe', 'ees.exe')) {
            continue
        }
        $root = Split-Path -Parent $resolved
        $architecture = if ($leaf -eq 'ees64.exe') { '64-bit' } else { '32-bit' }
        if ($RequiredArchitecture -ne 'Any' -and $architecture -ne $RequiredArchitecture) {
            if ($RequestedPath) {
                throw "This package requires $RequiredArchitecture EES, but the requested executable is $architecture EES: $resolved"
            }
            continue
        }
        $userlibName = if ($architecture -eq '64-bit') { 'Userlib64' } else { 'Userlib' }
        $versionInfo = (Get-Item -LiteralPath $resolved).VersionInfo
        return [pscustomobject]@{
            EesPath = $resolved
            Architecture = $architecture
            UserlibPath = Join-Path $root $userlibName
            MetadataPath = Join-Path $root 'EES_Tool_Metadata.json'
            ProfilePath = Join-Path $root $(if ($architecture -eq '64-bit') { 'EES.PRF64' } else { 'EES.PRF' })
            Version = $versionInfo.FileVersion
            CanonicalFileVersion = '{0}.{1}.{2}.{3}' -f $versionInfo.FileMajorPart, $versionInfo.FileMinorPart, $versionInfo.FileBuildPart, $versionInfo.FilePrivatePart
        }
    }

    if ($RequestedPath) {
        throw "EES was not found at the requested path: $RequestedPath"
    }
    if ($RequiredArchitecture -eq '32-bit') {
        throw '32-bit EES was not found at C:\EES32\ees.exe. Install 32-bit EES, or rerun with -EesPath and the complete path to ees.exe.'
    }
    if ($RequiredArchitecture -eq '64-bit') {
        throw '64-bit EES was not found at C:\EES64\ees64.exe. Install 64-bit EES, or rerun with -EesPath and the complete path to ees64.exe.'
    }
    throw 'EES was not found at C:\EES64\ees64.exe or C:\EES32\ees.exe. Install EES, or rerun with -EesPath and its complete path.'
}

function Copy-TemplateWithoutOverwrite {
    param([string]$Source, [string]$Destination)

    foreach ($directory in Get-ChildItem -LiteralPath $Source -Directory -Recurse) {
        $relative = $directory.FullName.Substring($Source.Length).TrimStart('\')
        $target = Join-Path $Destination $relative
        if (-not (Test-Path -LiteralPath $target -PathType Container)) {
            New-Item -ItemType Directory -Path $target -Force | Out-Null
        }
    }
    foreach ($file in Get-ChildItem -LiteralPath $Source -File -Recurse) {
        $relative = $file.FullName.Substring($Source.Length).TrimStart('\')
        $target = Join-Path $Destination $relative
        if (-not (Test-Path -LiteralPath $target)) {
            Copy-Item -LiteralPath $file.FullName -Destination $target
        }
    }
}

function Read-DirectoryChoice {
    param(
        [string]$Label,
        [string]$DefaultPath
    )

    while ($true) {
        $entered = Read-Host "$Label [$DefaultPath]"
        if ([string]::IsNullOrWhiteSpace($entered)) {
            return $DefaultPath
        }
        $trimmed = [Environment]::ExpandEnvironmentVariables($entered.Trim().Trim('"'))
        if ([System.IO.Path]::IsPathRooted($trimmed)) {
            return $trimmed
        }
        Write-Host 'Please enter a complete path beginning with a drive letter, such as C:\Engineering\EES-Workspace, or press Enter to accept the default.' -ForegroundColor Yellow
    }
}

try {
    $packageRoot = $PSScriptRoot
    $payload = Join-Path $packageRoot 'payload'
    $workspaceTemplate = Join-Path $packageRoot 'workspace-template'
    $versionFile = Join-Path $packageRoot 'VERSION.txt'
    $requiredPayloadFiles = @('Run-EES.ps1', 'EES-ProgramPolicy.ps1', 'EES-MacroPolicy.cs', 'Search-EES-Library.ps1', 'Get-EES-Routine.ps1', 'Get-EES-Result.ps1', 'Get-EES-UpdateStatus.ps1', 'Test-Installation.ps1')
    foreach ($requiredPayloadFile in $requiredPayloadFiles) {
        if (-not (Test-Path -LiteralPath (Join-Path $payload $requiredPayloadFile) -PathType Leaf)) {
            throw "The package payload is incomplete ($requiredPayloadFile is missing). Extract the entire ZIP before running Install.cmd."
        }
    }

    $manifestPath = Join-Path $packageRoot 'manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw 'The package manifest is missing. Extract the entire ZIP before running Install.cmd.'
    }
    $version = if (Test-Path -LiteralPath $versionFile -PathType Leaf) { (Get-Content -LiteralPath $versionFile -Raw).Trim() } else { 'development' }
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ([string]$manifest.version -ne $version -or
        [string]$manifest.coordinated_plugin_version -ne [string]$manifest.version -or
        [int]$manifest.launcher_api_level -lt 4 -or
        @($manifest.capabilities.catalog_detail_modes) -notcontains 'Compact' -or
        @($manifest.capabilities.result_detail_modes) -notcontains 'Compact' -or
        $manifest.capabilities.ees_message_capture -ne $true -or
        @($manifest.capabilities.run_modes) -notcontains 'Solve' -or
        $manifest.capabilities.validated_artifact_manifest -ne $true -or
        @($manifest.capabilities.artifact_input_directives) -notcontains 'Import' -or
        @($manifest.capabilities.artifact_output_directives) -notcontains 'ExportPlot' -or
        $manifest.capabilities.thermodynamic_reference_directive -ne $true -or
        $manifest.capabilities.update_notifications -ne $true -or
        [string]::IsNullOrWhiteSpace([string]$manifest.ees_message_capture_minimum_ees_version) -or
        [string]::IsNullOrWhiteSpace([string]$manifest.ees_message_capture_minimum_file_version)) {
        throw 'The package manifest does not contain a valid coordinated release and launcher capability declaration.'
    }
    $updateManifestUri = [uri][string]$manifest.update.manifest_url
    $updateUri = [uri][string]$manifest.update.update_url
    $updateRepositoryPath = $updateUri.AbsolutePath.TrimEnd('/')
    $updateIntervalHours = [int]$manifest.update.check_interval_hours
    if ($updateManifestUri.Scheme -ne 'https' -or
        $updateManifestUri.Host -ne 'raw.githubusercontent.com' -or
        -not $updateManifestUri.AbsolutePath.StartsWith('/EES-Community/ees-codex/', [StringComparison]::OrdinalIgnoreCase) -or
        $updateUri.Scheme -ne 'https' -or
        $updateUri.Host -ne 'github.com' -or
        ($updateRepositoryPath -ne '/EES-Community/ees-codex' -and
            -not $updateRepositoryPath.StartsWith('/EES-Community/ees-codex/', [StringComparison]::OrdinalIgnoreCase)) -or
        $updateIntervalHours -lt 1 -or $updateIntervalHours -gt 720) {
        throw 'The package manifest does not contain a trusted update-notification configuration.'
    }
    $requiredArchitecture = if ($manifest.PSObject.Properties.Name -contains 'required_ees_architecture') {
        [string]$manifest.required_ees_architecture
    }
    else { 'Any' }
    if ($requiredArchitecture -notin @('Any', '32-bit', '64-bit')) {
        throw "The package manifest contains an unsupported EES architecture: $requiredArchitecture"
    }
    $installFolderName = if ($manifest.PSObject.Properties.Name -contains 'install_folder_name') {
        [string]$manifest.install_folder_name
    }
    else { 'EES-Codex-Launcher' }
    $workspaceFolderName = if ($manifest.PSObject.Properties.Name -contains 'workspace_folder_name') {
        [string]$manifest.workspace_folder_name
    }
    else { 'EES-Codex-Workspace' }
    $workspaceParent = if ($manifest.PSObject.Properties.Name -contains 'workspace_parent') {
        [string]$manifest.workspace_parent
    }
    else { 'Documents' }
    if ($workspaceParent -notin @('Documents', 'UserProfile')) {
        throw "The package manifest contains an unsupported workspace parent: $workspaceParent"
    }
    $defaultInstallDirectory = Join-Path $env:LOCALAPPDATA $installFolderName
    $defaultWorkspaceParent = if ($workspaceParent -eq 'UserProfile') {
        $env:USERPROFILE
    }
    else {
        [Environment]::GetFolderPath('MyDocuments')
    }
    $defaultWorkspaceDirectory = Join-Path $defaultWorkspaceParent $workspaceFolderName
    if (-not $InstallDirectory -or -not $WorkspaceDirectory) {
        Write-Host ''
        Write-Host 'Choose where the launcher and your writable EES workspace should be stored.' -ForegroundColor Cyan
        Write-Host 'Press Enter at either prompt to accept the path shown in brackets.'
    }
    if (-not $InstallDirectory) {
        $InstallDirectory = Read-DirectoryChoice -Label 'Launcher install directory' -DefaultPath $defaultInstallDirectory
    }
    if (-not $WorkspaceDirectory) {
        $WorkspaceDirectory = Read-DirectoryChoice -Label 'Models and results workspace directory' -DefaultPath $defaultWorkspaceDirectory
    }
    $InstallDirectory = [Environment]::ExpandEnvironmentVariables($InstallDirectory.Trim().Trim('"'))
    $WorkspaceDirectory = [Environment]::ExpandEnvironmentVariables($WorkspaceDirectory.Trim().Trim('"'))
    if (-not [System.IO.Path]::IsPathRooted($InstallDirectory)) {
        throw "InstallDirectory must be a complete path beginning with a drive letter: $InstallDirectory"
    }
    if (-not [System.IO.Path]::IsPathRooted($WorkspaceDirectory)) {
        throw "WorkspaceDirectory must be a complete path beginning with a drive letter: $WorkspaceDirectory"
    }

    $installation = Resolve-EesInstallation -RequestedPath $EesPath -RequiredArchitecture $requiredArchitecture
    $eesMessageCaptureEnabled = ([version]$installation.CanonicalFileVersion) -ge ([version][string]$manifest.ees_message_capture_minimum_file_version)
    $resolvedInstall = [System.IO.Path]::GetFullPath($InstallDirectory)
    $resolvedWorkspace = [System.IO.Path]::GetFullPath($WorkspaceDirectory)
    if ($resolvedInstall.Equals($resolvedWorkspace, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'The protected launcher directory and writable workspace must be different directories.'
    }

    New-Item -ItemType Directory -Path $resolvedInstall -Force | Out-Null
    New-Item -ItemType Directory -Path $resolvedWorkspace -Force | Out-Null
    Copy-Item -Path (Join-Path $payload '*') -Destination $resolvedInstall -Recurse -Force
    $obsoleteProfileHelper = Join-Path $resolvedInstall 'Restore-EES-Profile.ps1'
    if (Test-Path -LiteralPath $obsoleteProfileHelper -PathType Leaf) {
        Remove-Item -LiteralPath $obsoleteProfileHelper -Force
    }
    Copy-TemplateWithoutOverwrite -Source $workspaceTemplate -Destination $resolvedWorkspace

    $config = [ordered]@{
        product = 'EES-Codex-Launcher'
        version = $version
        coordinated_plugin_version = [string]$manifest.coordinated_plugin_version
        launcher_api_level = [int]$manifest.launcher_api_level
        capabilities = [ordered]@{
            catalog_detail_modes = @($manifest.capabilities.catalog_detail_modes)
            result_detail_modes = @($manifest.capabilities.result_detail_modes)
            result_selectors = @($manifest.capabilities.result_selectors)
            ees_message_capture = [bool]$manifest.capabilities.ees_message_capture
            run_modes = @($manifest.capabilities.run_modes)
            validated_artifact_manifest = [bool]$manifest.capabilities.validated_artifact_manifest
            artifact_input_directives = @($manifest.capabilities.artifact_input_directives)
            artifact_output_directives = @($manifest.capabilities.artifact_output_directives)
            thermodynamic_reference_directive = [bool]$manifest.capabilities.thermodynamic_reference_directive
            update_notifications = [bool]$manifest.capabilities.update_notifications
            catalog_updates = [bool]$manifest.capabilities.catalog_updates
            inline_macros = [bool]$manifest.capabilities.inline_macros
            inline_macro_policy_version = [int]$manifest.capabilities.inline_macro_policy_version
            inline_macro_commands = @($manifest.capabilities.inline_macro_commands)
            native_document_output = [bool]$manifest.capabilities.native_document_output
            native_diagram_minimum_file_version = [string]$manifest.capabilities.native_diagram_minimum_file_version
        }
        install_directory = $resolvedInstall
        workspace_root = $resolvedWorkspace
        ees_path = $installation.EesPath
        ees_architecture = $installation.Architecture
        required_architecture = $requiredArchitecture
        ees_version = $installation.Version
        ees_file_version = $installation.CanonicalFileVersion
        ees_message_capture_enabled_at_install = $eesMessageCaptureEnabled
        ees_message_capture_minimum_ees_version = [string]$manifest.ees_message_capture_minimum_ees_version
        ees_message_capture_minimum_file_version = [string]$manifest.ees_message_capture_minimum_file_version
        userlib_path = $installation.UserlibPath
        metadata_path = Join-Path $resolvedInstall 'catalog\EES_Tool_Metadata.json'
        installed_metadata_path = $installation.MetadataPath
        profile_path = $installation.ProfilePath
        catalog_path = Join-Path $resolvedInstall 'catalog\EES_Tool_Metadata.json'
        catalog_version = 1
        catalog_sha256 = 'E9E3BF6B693E03CE1FAFAC31E897BE68AD8854B53F8ABF2CCEA58E4B891B9119'
        update_check_enabled = $true
        update_manifest_url = $updateManifestUri.AbsoluteUri
        update_url = $updateUri.AbsoluteUri
        update_check_interval_hours = $updateIntervalHours
        catalog_update_enabled = $true
        installed_utc = [DateTime]::UtcNow.ToString('o')
    }
    $configJson = $config | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText((Join-Path $resolvedInstall 'config.json'), $configJson, (New-Object System.Text.UTF8Encoding($false)))
    [System.IO.File]::WriteAllText((Join-Path $resolvedWorkspace 'launcher-config.json'), $configJson, (New-Object System.Text.UTF8Encoding($false)))
    [System.IO.File]::WriteAllText((Join-Path $resolvedWorkspace '.ees-codex-workspace'), 'EES-Codex-Launcher workspace', (New-Object System.Text.UTF8Encoding($false)))

    Write-Host ''
    Write-Host 'EES Codex Launcher installed successfully.' -ForegroundColor Green
    Write-Host "Launcher:  $resolvedInstall"
    Write-Host "Workspace: $resolvedWorkspace"
    Write-Host "EES:       $($installation.EesPath) ($($installation.Architecture), version $($installation.Version))"
    Write-Host $(if ($eesMessageCaptureEnabled) { 'Messages:  Fresh EES_Msg.txt capture enabled (EES 12.358 or newer)' } else { 'Messages:  EES_Msg.txt capture unavailable; solve/export and window-text fallback remain enabled' })
    Write-Host 'Catalog:   EES_Tool_Metadata.json (schema 1, 816 routines)'
    Write-Host "Updates:   Version/catalog check enabled (at most once every $updateIntervalHours hours; catalog replacement requires confirmation)"

    if (-not $SkipTest) {
        Write-Host ''
        Write-Host 'Running the installation smoke test...'
        $hostExe = if (Test-Path -LiteralPath (Join-Path $PSHOME 'powershell.exe')) {
            Join-Path $PSHOME 'powershell.exe'
        }
        else { Join-Path $PSHOME 'pwsh.exe' }
        $testScript = Join-Path $resolvedInstall 'Test-Installation.ps1'
        $testConfig = Join-Path $resolvedInstall 'config.json'
        $testOutput = & $hostExe -NoProfile -ExecutionPolicy Bypass -File $testScript -ConfigPath $testConfig 2>&1
        $testExitCode = $LASTEXITCODE
        Write-Host ($testOutput -join [Environment]::NewLine)
        if ($testExitCode -ne 0) {
            throw 'The files were installed, but the EES smoke test failed. See the diagnostic output above.'
        }
    }

    Write-Host ''
    Write-Host 'Open this workspace in Codex:' -ForegroundColor Cyan
    Write-Host "  $resolvedWorkspace" -ForegroundColor White
    Write-Host 'In Codex, choose Open folder (or Add project), paste that exact path into the folder picker, and select the folder.'
    Write-Host 'Then continue with START-HERE.md from the extracted package.'
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
