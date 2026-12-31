# EES model workflow

Read this fallback when the selected project has no EES-specific workspace instructions or those instructions do not fully cover the requested operation; use only the missing guidance. When invoking an installed helper, use the `$config` object selected by the router and set `$workspaceRoot` to the task's project root, normally `$config.workspace_root`. For write-only or existing-result review without a helper, use the user-selected project root and skip helper-only sections. Configuration is installation information, not permission to modify other locations.

## Without executable EES

For write-only work or review of existing files, no launcher configuration or EES edition is required. Keep new files under the user-selected project root. Skip catalog, compile-test, and execution steps. Statically inspect supplied source and results for equations, units, constraints, balances, physical feasibility, and the export contract. Clearly state that compilation, execution, result freshness, and result provenance were not verified.

## Find an installed routine

Before recreating a heat-transfer correlation or component model, search the packaged canonical catalog through the selected launcher. Use the capability result produced by `scripts/Resolve-EES-LauncherCapabilities.ps1`. It treats a valid declaration as authoritative and otherwise inspects installed helper parameters without comparing version strings. When `use_compact_catalog` is false, omit `-Detail`, continue safely, and mention the available launcher update once; do not update it automatically.

For a current launcher, begin with:

```powershell
& (Join-Path $config.install_directory 'Search-EES-Library.ps1') `
  -Query 'compressor constant efficiency' -EesPath $config.ees_path -Limit 3 -Detail Compact
```

The compact search record already contains the routine identifier and type, short description, primary syntax, required load directive, installed-metadata match, and deprecation or replacement information; use the selected search record directly. Call compact `Get-EES-Routine.ps1` only when the routine ID was already known without searching. Request `-Detail Full` for one selected routine only when alternate signatures, parameter descriptions, keywords, categories, paths, hashes, or help references are needed. Never load the complete catalog JSON.

The packaged `EES_Tool_Metadata.json` is the sole catalog source and contains calling metadata, not executable libraries. `installed_metadata_match` only reports whether the selected EES installation's own metadata lists the routine; it is discovery evidence, not proof that the routine and its dependencies will compile. When executable EES is available, verify the selected signature, parameter meanings, and units with a small EES compile test before building around it.

The launcher passes `/AI`, making all five EES application libraries available for a controlled run without changing persistent autoload preferences. A returned `required_load_directive` is therefore optional for a controlled run; include it exactly when portability to an ordinary EES session is useful. The only permitted `$Load` directives are `$Load Component Library`, `$Load Mechanical`, `$Load NASA`, and `$Load Incompressible`.

### Procedure output positions

For a procedure invoked with `CALL`, reproduce every comma-delimited input and output position in the selected catalog signature. The colon separates inputs from outputs. An output marked `Required=false` may be left unused, but its position does not disappear: leave that position blank between commas. Do not shorten the output list. For example, given:

```ees
CALL OrificePlate(...:DELTAP,V_dot,Re)
```

request only `DELTAP` with:

```ees
CALL OrificePlate(...:DELTAP,,)
```

or request `DELTAP` and `Re` with:

```ees
CALL OrificePlate(...:DELTAP,,Re)
```

Do not use `CALL OrificePlate(...:DELTAP)`, because EES reads it as a procedure call with too few output positions. This positional-output rule applies to procedures; ordinary EES functions return one value on the left side of an equation and do not use colon-separated output positions.

## Write and solve

1. Identify inputs, unknowns, constraints, and material assumptions. Distinguish user-supplied values from estimates, and ask only for missing information that materially changes the model. Use EES thermophysical-property functions and explicit units where appropriate. Provide a complete, explicit `$UnitSystem` for reproducible models and enable automatic checking with `$CheckUnits AutoOn`. The selected temperature, pressure, energy, mass/molar, and angle settings define the numerical inputs and outputs of built-in thermophysical and trigonometric functions; variable unit annotations enable checking and display but do not generally convert numerical values to that system. Convert property-function inputs explicitly when their numerical units differ, using `Convert` for multiplicative conversions and `ConvertTemp` for absolute temperatures.
2. Write an EES equation `.txt` file under the selected workspace. Include exactly one `{{OUTPUT_FILE}}` placeholder on exactly one `$Export` or `$ExportText` directive. If export syntax is uncertain, consult the installed `examples\heat_exchanger.txt` or `examples\water_heater.txt`; do not load examples otherwise. When the requested model needs an additional file, follow [validated artifacts](artifacts.md) rather than placing a literal path on a file directive.
3. Export only the inputs, states, constraints, performance quantities, and balance residuals needed to audit the answer. Use a new result filename for a material iteration; use `-Force` only for an intentional replacement.
4. Run the installed launcher:

```powershell
$workspaceRoot = $config.workspace_root
& (Join-Path $config.install_directory 'Run-EES.ps1') `
  -WorkspaceRoot $workspaceRoot `
  -ProgramPath (Join-Path $workspaceRoot 'models\model.txt') `
  -OutputPath (Join-Path $workspaceRoot 'results\model-results.txt') `
  -EesPath $config.ees_path `
  -TimeoutSeconds 120
```

For another user-selected project, set `$workspaceRoot` to that project's absolute path before the command; the workspace, program, and output arguments must all use it. Keep the model and result beneath that root. Do not change the installed launcher's global configuration merely to work in another project.

5. Read the launcher status before the result. The launcher capability means it implements message capture, while the per-run `ees_message_supported` field says whether the selected EES version can provide it. With EES 12.358 or newer, inspect `ees_message_present`; a true value requires review of `ees_message` and the retained `ees_message_snapshot` even when the export succeeded. The launcher resets the fixed EES-installation `EES_Msg.txt` under its run lock and snapshots only the fresh file. Older EES versions remain supported but use the existing export/window-text path. Do not use an independently read fixed file as run provenance. EES 12.367 (file version 12.3.6.7) or newer is verified to write automatic unit-inconsistency warnings to the fresh message. Such a warning is a targeted review item, not a launcher failure: use the equations identified by EES to correct a real error or document why a retained warning is acceptable. On an earlier or unknown EES version, absence of a unit-warning message is inconclusive. Keep execution status, EES unit-check status, and engineering assessment distinct. When `capabilities.result_detail_modes` declares Compact support, use `Get-EES-Result.ps1` to request the principal outputs, constraints, and residuals needed for the current decision:

```powershell
& (Join-Path $config.install_directory 'Get-EES-Result.ps1') `
  -Path (Join-Path $workspaceRoot 'results\model-results.txt') `
  -Variable 'COP_system','Qdot_L','Wdot_c' `
  -Pattern '*_resid' `
  -Detail Compact
```

Use this helper only when the capability result has `use_compact_results` set to true; otherwise read the raw result and mention the available launcher update once. Compact extraction is read-only and returns exact raw numeric text and bracketed units. Treat a missing variable, unmatched pattern, duplicate name, malformed line, or unsupported value as an explicit parsing failure. Read `-Detail Full` or the raw export for a comprehensive audit or to diagnose such a failure.

6. On EES 12.367 or newer, use the automatic unit-warning result as the primary dimensional check rather than re-deriving every equation. When `$CheckUnits AutoOn` is active and the fresh message contains no unit warning, continue with a focused audit of property-function input units, exported units, conservation balances, physical feasibility, requested constraints, and sensitivity to important assumptions. When it reports a unit warning, disposition each reported equation before describing the unit review as complete. On an earlier or unknown EES version, retain the fuller manual unit audit because no message does not establish a clean check. Revise and rerun when needed. A successful process or nonempty export alone does not establish correctness.

### Angle-valued library arguments

Some EES library routines interpret angular arguments from the active angle setting rather than converting from the argument variable's `[deg]` or `[rad]` annotation. Explicitly include `Degree` or `Radian` in `$UnitSystem` whenever a selected routine accepts an angle. Preserve a complete angle setting when transcribing a help example; treat a missing or malformed setting as a documentation issue rather than silently omitting it.

Do not test degree/radian equivalence by calling both forms under one global angle setting. Use separate runs with physically equivalent inputs, then compare their exported results. For example:

```ees
{ Degree run }
$UnitSystem SI C kPa kJ Mass Degree
theta=6 [deg]
K=K_Gradual_Expansion2(3,theta)
```

```ees
{ Radian run }
$UnitSystem SI C kPa kJ Mass Radian
theta=6*pi/180 [rad]
K=K_Gradual_Expansion2(3,theta)
```

Export the angle and the affected result in each run so the interpretation is auditable.

Do not add `$Python`, `$Include`, external/named macros, arbitrary paths, `$DefaultDirectory`, `$LaTeXPDF`, interactive `$Input`, or other actions rejected by the launcher. Validated imports and additional outputs are available only through the capability-gated artifact-manifest workflow. If the requested model requires another unsupported action, explain the limitation instead of weakening the launcher.

Controlled inline macros require the explicit capability and the [macro policy](macros.md). Diagram applications additionally require the [Diagram workflow](diagram-workflow.md). A principal export occurs before After macros; inspect their artifacts and native object state separately. Unknown commands and all indirect execution remain rejected.
