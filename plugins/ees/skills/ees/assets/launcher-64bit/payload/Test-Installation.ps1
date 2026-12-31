#Requires -Version 5.1
[CmdletBinding()]
param([string]$ConfigPath = (Join-Path $PSScriptRoot 'config.json'))

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-PathWithin {
    param(
        [string]$CandidatePath,
        [string]$RootPath
    )

    $candidate = [System.IO.Path]::GetFullPath($CandidatePath).TrimEnd('\')
    $root = [System.IO.Path]::GetFullPath($RootPath).TrimEnd('\')
    return $candidate.Equals($root, [System.StringComparison]::OrdinalIgnoreCase) -or
        $candidate.StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)
}

try {
    if (-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
        throw "Launcher configuration was not found: $ConfigPath"
    }
    $config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
    if ([string]$config.version -ne [string]$config.coordinated_plugin_version -or
        $config.launcher_api_level -ne 6 -or
        @($config.capabilities.catalog_detail_modes) -notcontains 'Compact' -or
        @($config.capabilities.result_detail_modes) -notcontains 'Compact' -or
        @($config.capabilities.result_selectors) -notcontains 'Pattern' -or
        $config.capabilities.ees_message_capture -ne $true -or
        @($config.capabilities.run_modes).Count -ne 1 -or
        @($config.capabilities.run_modes) -notcontains 'Solve' -or
        $config.capabilities.validated_artifact_manifest -ne $true -or
        @($config.capabilities.artifact_input_directives) -notcontains 'Import' -or
        @($config.capabilities.artifact_output_directives) -notcontains 'ExportPlot' -or
        $config.capabilities.thermodynamic_reference_directive -ne $true -or
        $config.capabilities.catalog_updates -ne $true -or
        [string]$config.ees_message_capture_minimum_ees_version -ne '12.358' -or
        [string]$config.ees_message_capture_minimum_file_version -ne '12.3.5.8') {
        throw 'The launcher configuration does not advertise the expected API level, compact modes, diagnostics, run modes, validated artifacts, and catalog updates.'
    }
    $program = Join-Path $config.workspace_root 'examples\heat_exchanger.txt'
    $resultDirectory = Join-Path $config.workspace_root 'results'
    New-Item -ItemType Directory -Path $resultDirectory -Force | Out-Null
    $output = Join-Path $resultDirectory 'installation_test.txt'
    $launcher = Join-Path $config.install_directory 'Run-EES.ps1'
    $profileAutoloadBitsBefore = if ($config.ees_architecture -eq '64-bit') {
        if (-not (Test-Path -LiteralPath $config.profile_path -PathType Leaf)) {
            throw "The 64-bit EES preference file was not found: $($config.profile_path)"
        }
        $profileBytes = [System.IO.File]::ReadAllBytes($config.profile_path)
        if ($profileBytes.Length -le 0x38) {
            throw "The 64-bit EES preference file is too short to inspect its library-autoload setting: $($config.profile_path)"
        }
        ([int]$profileBytes[0x38] -band 0x1F)
    }
    else { $null }
    $hostExe = if (Test-Path -LiteralPath (Join-Path $PSHOME 'powershell.exe')) {
        Join-Path $PSHOME 'powershell.exe'
    }
    else { Join-Path $PSHOME 'pwsh.exe' }

    $selectedVersionInfo = (Get-Item -LiteralPath $config.ees_path).VersionInfo
    $selectedFileVersion = [version]('{0}.{1}.{2}.{3}' -f $selectedVersionInfo.FileMajorPart, $selectedVersionInfo.FileMinorPart, $selectedVersionInfo.FileBuildPart, $selectedVersionInfo.FilePrivatePart)
    $eesMessageCaptureEnabled = $selectedFileVersion -ge [version]'12.3.5.8'
    $invalidDiagnosticVerified = $false
    $invalidProgram = $null
    $invalidStatus = $null
    $eesMessagePath = $null
    if ($eesMessageCaptureEnabled) {
        $diagnosticTestId = [Guid]::NewGuid().ToString('N')
        $invalidProgram = Join-Path $config.workspace_root "tests\installation_invalid_syntax_$diagnosticTestId.txt"
        $invalidOutput = Join-Path $resultDirectory "installation_invalid_syntax_$diagnosticTestId.txt"
        $eesMessagePath = Join-Path (Split-Path -Parent $config.ees_path) 'EES_Msg.txt'
        [System.IO.File]::WriteAllText(
            $invalidProgram,
            "`$UnitSystem SI K Pa J Mass Radian`r`nx=`r`n`$VarInfo x Units=-`r`n`$Export /H /V /U /N '{{OUTPUT_FILE}}' x`r`n",
            (New-Object System.Text.UTF8Encoding($false))
        )
        $invalidLauncherOutput = & $hostExe -NoProfile -ExecutionPolicy Bypass -File $launcher `
            -WorkspaceRoot $config.workspace_root `
            -ProgramPath $invalidProgram `
            -OutputPath $invalidOutput `
            -EesPath $config.ees_path `
            -TimeoutSeconds 60 `
            -Force 2>&1
        $invalidLauncherExitCode = $LASTEXITCODE
        try {
            $invalidStatus = ($invalidLauncherOutput -join [Environment]::NewLine) | ConvertFrom-Json
        }
        catch {
            throw "The invalid-program launcher result was not valid JSON. $($invalidLauncherOutput -join [Environment]::NewLine)"
        }
        if ($invalidLauncherExitCode -eq 0 -or
            $invalidStatus.status -ne 'error' -or
            -not $invalidStatus.ees_message_supported -or
            -not $invalidStatus.ees_message_present -or
            [string]$invalidStatus.ees_message -notmatch '(?i)syntax error' -or
            [string]::IsNullOrWhiteSpace([string]$invalidStatus.ees_message_snapshot) -or
            -not (Test-Path -LiteralPath $invalidStatus.ees_message_snapshot -PathType Leaf) -or
            (Test-Path -LiteralPath $invalidOutput -PathType Leaf)) {
            throw 'The launcher did not reject the invalid model with a fresh, retained EES_Msg.txt diagnostic.'
        }
        $capturedInvalidMessage = Get-Content -LiteralPath $invalidStatus.ees_message_snapshot -Raw
        if ($capturedInvalidMessage -notmatch '(?i)syntax error') {
            throw 'The retained EES_Msg.txt snapshot does not contain the expected syntax error.'
        }
        $invalidDiagnosticVerified = $true
    }

    $launcherOutput = & $hostExe -NoProfile -ExecutionPolicy Bypass -File $launcher `
        -WorkspaceRoot $config.workspace_root `
        -ProgramPath $program `
        -OutputPath $output `
        -EesPath $config.ees_path `
        -TimeoutSeconds 90 `
        -Force 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "Launcher returned exit code $LASTEXITCODE. $($launcherOutput -join [Environment]::NewLine)"
    }
    $launcherStatus = ($launcherOutput -join [Environment]::NewLine) | ConvertFrom-Json
    if ($launcherStatus.status -ne 'success' -or
        -not ($launcherStatus.PSObject.Properties.Name -contains 'update_check') -or
        $null -eq $launcherStatus.update_check -or
        -not ($launcherStatus.update_check.PSObject.Properties.Name -contains 'update_available') -or
        [bool]$launcherStatus.ees_message_supported -ne $eesMessageCaptureEnabled -or
        $launcherStatus.ees_message_present -or
        -not [string]::IsNullOrWhiteSpace([string]$launcherStatus.ees_message)) {
        throw 'The successful solve reported inconsistent EES message status or inherited a previous diagnostic.'
    }
    if ($eesMessageCaptureEnabled -and (Test-Path -LiteralPath $eesMessagePath -PathType Leaf) -and
        (Get-Item -LiteralPath $eesMessagePath).Length -gt 0) {
        throw 'The fixed EES_Msg.txt file still contains the preceding invalid-program diagnostic after a successful solve.'
    }

    $plotProgram = Join-Path $config.workspace_root 'examples\property_plot.txt'
    $plotManifest = Join-Path $config.workspace_root 'examples\property_plot-artifacts.json'
    $plotResult = Join-Path $resultDirectory 'installation_property_plot.txt'
    $plotOutput = & $hostExe -NoProfile -ExecutionPolicy Bypass -File $launcher `
        -WorkspaceRoot $config.workspace_root `
        -ProgramPath $plotProgram `
        -OutputPath $plotResult `
        -ArtifactManifestPath $plotManifest `
        -EesPath $config.ees_path `
        -TimeoutSeconds 120 `
        -Force 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "The validated property-plot test returned exit code $LASTEXITCODE. $($plotOutput -join [Environment]::NewLine)"
    }
    try { $plotStatus = ($plotOutput -join [Environment]::NewLine) | ConvertFrom-Json }
    catch { throw "The validated property-plot launcher result was not valid JSON. $($plotOutput -join [Environment]::NewLine)" }
    $plotArtifacts = @($plotStatus.output_artifacts | Where-Object {
        $_.name -eq 'PLOT_FILE' -and $_.directive -eq 'EXPORTPLOT'
    })
    $plotInputs = @($plotStatus.input_artifacts | Where-Object {
        $_.name -eq 'INPUT_DATA' -and $_.directive -eq 'IMPORT'
    })
    $plotBytes = if ($plotArtifacts.Count -eq 1 -and (Test-Path -LiteralPath $plotArtifacts[0].path -PathType Leaf)) {
        [System.IO.File]::ReadAllBytes([string]$plotArtifacts[0].path)
    }
    else { @() }
    if ($plotStatus.status -ne 'success' -or
        $plotStatus.mode -ne 'Solve' -or
        $plotStatus.artifact_manifest_path -ne $plotManifest -or
        $plotInputs.Count -ne 1 -or
        -not (Test-Path -LiteralPath $plotInputs[0].path -PathType Leaf) -or
        $plotArtifacts.Count -ne 1 -or
        $plotBytes.Length -lt 1000 -or
        $plotBytes[0] -ne 0xFF -or
        $plotBytes[1] -ne 0xD8 -or
        (Get-Content -LiteralPath $plotResult -Raw) -notmatch '(?m)^h\s+1\.04920120E\+02') {
        throw 'The validated artifact test did not stage the expected input or produce the expected EES result and nonempty property-plot image.'
    }

    if ($eesMessageCaptureEnabled -and -not [string]::IsNullOrWhiteSpace([string]$invalidStatus.run_directory)) {
        if (-not (Test-PathWithin -CandidatePath $invalidStatus.run_directory -RootPath $config.workspace_root)) {
            throw "Refusing to clean an expected-failure run directory outside the workspace: $($invalidStatus.run_directory)"
        }
        Remove-Item -LiteralPath $invalidStatus.run_directory -Recurse -Force
    }
    if ($eesMessageCaptureEnabled -and $invalidProgram) {
        Remove-Item -LiteralPath $invalidProgram -Force
    }
    $resultText = Get-Content -LiteralPath $output -Raw
    if ($resultText -notmatch '(?m)^Q_dot\s+2\.00000000E\+02\s+\[kW\]') {
        throw "EES ran, but the expected Q_dot = 200 kW result was not found in $output"
    }

    $resultHelper = Join-Path $config.install_directory 'Get-EES-Result.ps1'
    $compactResult = & $resultHelper `
        -Path $output `
        -Variable 'Q_dot' `
        -Pattern 'T_*' `
        -Detail Compact | ConvertFrom-Json
    if ($compactResult.status -ne 'success' -or
        $compactResult.result_count -ne 3 -or
        @($compactResult.results | Where-Object {
            $_.variable_name -eq 'Q_dot' -and $_.raw_value -eq '2.00000000E+02' -and $_.units -eq '[kW]'
        }).Count -ne 1) {
        throw 'Compact result extraction did not preserve the expected water-heating output and units.'
    }
    $fullResult = & $resultHelper -Path $output -Detail Full | ConvertFrom-Json
    if ($fullResult.status -ne 'success' -or
        $fullResult.result_count -ne 4 -or
        [string]::IsNullOrWhiteSpace([string]$fullResult.file_sha256)) {
        throw 'Full result extraction did not return all installation-test values and file diagnostics.'
    }
    $missingSelectionRejected = $false
    try {
        & $resultHelper -Path $output -Variable 'not_exported' -Detail Compact | Out-Null
    }
    catch {
        $missingSelectionRejected = $_.Exception.Message -match 'selection_incomplete'
    }
    if (-not $missingSelectionRejected) {
        throw 'Compact result extraction did not reject a missing requested variable.'
    }
    $catalogInfo = & (Join-Path $config.install_directory 'Get-EES-Catalog-Info.ps1') -EesPath $config.ees_path | ConvertFrom-Json
    if ($catalogInfo.catalog_name -ne 'EES_Tool_Metadata.json' -or
        $catalogInfo.catalog_schema_version -ne 1 -or
        $catalogInfo.catalog_sha256 -ne 'E9E3BF6B693E03CE1FAFAC31E897BE68AD8854B53F8ABF2CCEA58E4B891B9119' -or
        $catalogInfo.row_counts.routines -ne 816 -or
        $catalogInfo.searchable_routines -ne 816 -or
        $catalogInfo.signature_only_routines -ne 0 -or
        $catalogInfo.row_counts.signatures -ne 1186 -or
        $catalogInfo.row_counts.parameters -ne 7538) {
        throw 'The current packaged EES_Tool_Metadata.json catalog was not loaded correctly.'
    }
    $catalogSearch = & (Join-Path $config.install_directory 'Search-EES-Library.ps1') -Query 'compressor constant efficiency' -Limit 3 -Detail Compact -EesPath $config.ees_path | ConvertFrom-Json
    $compressor = @($catalogSearch.results | Where-Object { $_.routine_id -eq 'Compressor2_CL' }) | Select-Object -First 1
    if (-not $compressor -or $compressor.required_load_directive -ne '$Load Component Library') {
        throw 'The catalog did not return the expected Compressor2_CL library-load instruction.'
    }
    $expectedCompactFields = @('routine_id', 'routine_type', 'short_description', 'primary_syntax', 'required_load_directive', 'installed_metadata_match', 'deprecated', 'replacement_routine_id')
    $actualCompactFields = @($compressor.PSObject.Properties.Name)
    if (@(Compare-Object -ReferenceObject $expectedCompactFields -DifferenceObject $actualCompactFields).Count -ne 0) {
        throw 'Compact catalog search returned an unexpected field set.'
    }
    $whitespaceQueryRejected = $false
    try {
        & (Join-Path $config.install_directory 'Search-EES-Library.ps1') -Query '   ' -Limit 3 -Detail Compact -EesPath $config.ees_path | Out-Null
    }
    catch { $whitespaceQueryRejected = $true }
    if (-not $whitespaceQueryRejected) {
        throw 'Catalog search accepted a whitespace-only query.'
    }
    $compactRoutineDetail = & (Join-Path $config.install_directory 'Get-EES-Routine.ps1') -RoutineID 'Compressor2_CL' -Detail Compact -EesPath $config.ees_path | ConvertFrom-Json
    $actualCompactRoutineFields = @($compactRoutineDetail.routine.PSObject.Properties.Name)
    if (@(Compare-Object -ReferenceObject $expectedCompactFields -DifferenceObject $actualCompactRoutineFields).Count -ne 0) {
        throw 'Compact routine detail returned an unexpected field set.'
    }
    $routineDetail = & (Join-Path $config.install_directory 'Get-EES-Routine.ps1') -RoutineID 'Compressor2_CL' -Detail Full -EesPath $config.ees_path | ConvertFrom-Json
    if ($routineDetail.catalog_sha256 -ne $catalogInfo.catalog_sha256 -or
        @($routineDetail.routine.signatures).Count -ne 2 -or
        @($routineDetail.routine.signatures[0].parameters).Count -ne 9) {
        throw 'Full routine detail did not return the expected current Compressor2_CL signatures and parameters.'
    }
    $notchDetail = & (Join-Path $config.install_directory 'Get-EES-Routine.ps1') -RoutineID 'Notch_Sensitivity' -Detail Full -EesPath $config.ees_path | ConvertFrom-Json
    if (@($notchDetail.routine.signatures).Count -ne 3 -or
        @($notchDetail.routine.signatures | Where-Object { @($_.parameters).Count -ne 5 }).Count -ne 0) {
        throw 'Shared Notch_Sensitivity parameters were not resolved for all three signatures.'
    }
    $gearDetail = & (Join-Path $config.install_directory 'Get-EES-Routine.ps1') -RoutineID 'gear_Lewis_factor' -Detail Full -EesPath $config.ees_path | ConvertFrom-Json
    if (@($gearDetail.routine.signatures).Count -ne 2 -or
        @($gearDetail.routine.signatures | Where-Object { @($_.parameters).Count -ne 3 }).Count -ne 0) {
        throw 'Shared gear_Lewis_factor parameters were not resolved for both signatures.'
    }
    $impingingDetail = & (Join-Path $config.install_directory 'Get-EES-Routine.ps1') -RoutineID 'Impinging_Jet_SRN_ND' -Detail Full -EesPath $config.ees_path | ConvertFrom-Json
    if (@($impingingDetail.routine.categories | Where-Object { $_.category_id -in @('Imp. Jets Nondimensional Char.', 'Impinging Jets') }).Count -ne 2) {
        throw 'Canonical routine-ID normalization did not preserve both Impinging_Jet_SRN_ND categories.'
    }
    $ammoniaDetail = & (Join-Path $config.install_directory 'Get-EES-Routine.ps1') -RoutineID "FoulingFactor('Ammonia liquid(oil bearing)')" -Detail Full -EesPath $config.ees_path | ConvertFrom-Json
    if ($ammoniaDetail.routine.metadata_record_type -ne 'routine' -or
        @($ammoniaDetail.routine.signatures).Count -ne 1 -or
        @($ammoniaDetail.routine.signatures[0].parameters).Count -ne 1) {
        throw 'The ammonia oil-bearing fouling-factor entry was not preserved as a searchable routine view.'
    }

    $libraryAutoloadResult = $null
    if ($config.ees_architecture -eq '64-bit') {
        $libraryProgram = Join-Path $config.workspace_root 'tests\ai_autoload_all_libraries_smoke.txt'
        $libraryAutoloadResult = Join-Path $resultDirectory 'ai_library_autoload_test.txt'
        $libraryOutput = & $hostExe -NoProfile -ExecutionPolicy Bypass -File $launcher `
            -WorkspaceRoot $config.workspace_root `
            -ProgramPath $libraryProgram `
            -OutputPath $libraryAutoloadResult `
            -EesPath $config.ees_path `
            -TimeoutSeconds 90 `
            -Force 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "The /AI all-library test returned exit code $LASTEXITCODE. $($libraryOutput -join [Environment]::NewLine)"
        }
        $libraryText = Get-Content -LiteralPath $libraryAutoloadResult -Raw
        $expectedPatterns = @(
            '(?m)^W_dot\s+7\.44977990E\+00',
            '(?m)^A_section\s+2\.00000000E-02',
            '(?m)^cp_NASA\s+3\.06801442E\+01',
            '(?m)^k_mercury\s+9\.18886755E\+00',
            '(?m)^f_blackbody\s+9\.13832954E-01'
        )
        foreach ($pattern in $expectedPatterns) {
            if ($libraryText -notmatch $pattern) {
                throw "The /AI all-library test did not produce an expected result matching: $pattern"
            }
        }

        $profileBytesAfter = [System.IO.File]::ReadAllBytes($config.profile_path)
        $profileAutoloadBitsAfter = ([int]$profileBytesAfter[0x38] -band 0x1F)
        if ($profileAutoloadBitsAfter -ne $profileAutoloadBitsBefore) {
            throw 'The /AI launch unexpectedly changed the persistent EES.PRF64 library-autoload bits.'
        }
        $profileRoot = Split-Path -Parent $config.profile_path
        if ((Test-Path -LiteralPath (Join-Path $profileRoot 'EES.PRF64.ees-codex-backup')) -or
            (Test-Path -LiteralPath (Join-Path $profileRoot 'EES.PRF64.ees-codex-backup.json'))) {
            throw 'An obsolete EES profile backup or recovery record exists after the installation tests.'
        }
    }

    $successJson = [ordered]@{
        status = 'success'
        message = if ($eesMessageCaptureEnabled) { 'The launcher verified solving, a validated native property-plot artifact, a fresh EES_Msg.txt compile error followed by a clean solve, and /AI autoload without changing the persistent autoload setting.' } else { 'The launcher verified solving, a validated native property-plot artifact, catalog helpers, and /AI autoload. EES_Msg.txt capture was skipped because it requires EES 12.358 or newer.' }
        ees_path = $config.ees_path
        workspace_root = $config.workspace_root
        result_path = $output
        launcher_version = $config.version
        coordinated_plugin_version = $config.coordinated_plugin_version
        launcher_api_level = $config.launcher_api_level
        ees_message_capture_capability = $true
        validated_artifact_manifest_capability = $true
        validated_property_plot = $plotArtifacts[0].path
        ees_message_capture_enabled = $eesMessageCaptureEnabled
        invalid_diagnostic_verified = $invalidDiagnosticVerified
        compact_result_extraction = $true
        catalog_name = $catalogInfo.catalog_name
        catalog_schema_version = $catalogInfo.catalog_schema_version
        catalog_sha256 = $catalogInfo.catalog_sha256
        catalog_routines = $catalogInfo.row_counts.routines
        searchable_routines = $catalogInfo.searchable_routines
        library_autoload_result = $libraryAutoloadResult
        profile_autoload_bits_unchanged = if ($config.ees_architecture -eq '64-bit') { $true } else { $null }
    } | ConvertTo-Json
    [Console]::Out.WriteLine($successJson)
    [Console]::Out.Flush()
    return
}
catch {
    $errorJson = [ordered]@{ status = 'error'; message = $_.Exception.Message } | ConvertTo-Json
    throw $errorJson
}
