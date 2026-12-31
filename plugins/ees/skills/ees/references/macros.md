# Controlled inline macros

Load this reference only for inline automation, macro-based plots/tables, or native document output. First run the capability resolver for the selected configuration. Require `inline_macros_capable=true`, policy version 1, and the command in `capabilities.inline_macro_commands`. Older launchers remain usable for ordinary equation models; never bypass their macro prohibition or infer support from the EES version.

Only one stand-alone `$RunMacroBefore` and one `$RunMacroAfter` block are allowed. Each ends with `$EndMacro`. Named macros, external `.emf` files, `/A`, nested blocks, Include, CallMacro, Run, application/serial/clipboard communication, interactive input and persistent preference commands remain prohibited. The [complete command classification](macro-command-classification.md) is loaded only when a command-specific restriction is needed.

Each statement occupies its own line. Keywords are case insensitive. Single-quoted strings preserve comment characters. Doubled quote escapes, Unicode line separators and control characters are rejected until their native semantics are verified. EES brace comments, double-quoted comments and `//` comments are removed before validation. Multiline strings, nested brace comments, semicolon-separated statements, unknown options and malformed control structures are rejected. Do not hide prohibited statements in an inactive branch: every branch is validated.

## Assignments and control flow

Use simple numerical expressions and literal strings. Only reviewed mathematical functions are admitted; arbitrary function calls and dynamic filenames are rejected. Macro assignments execute sequentially. They are not simultaneous EES equations, and a value must exist before use. Use a `macro_` prefix for helper variables. Main-model variables assigned in a Before macro must not also be defined by an equation.

```ees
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
$Export /H /V /U /N '{{OUTPUT_FILE}}' y
```

Loops require the immediately preceding integer initialization, an unconditional final `counter=counter+1` or `counter=counter-1`, and a literal `>=` or `<=` bound. Exactly one counter write is allowed. There are no nested loops, GOTO or error-catching jumps. Limits are 1000 iterations and 10000 expanded statements. Multiline IF/ELSE/ENDIF is supported, with no nested IF or single-line branches. Files, document-object construction, waits and recompilation/reset commands must remain outside loops. These restrictions keep validation explicit; a launcher timeout still bounds native execution.

## Document commands

`Check`, `UpdateDiagram`, `ResetGuesses` and `UpdateGuesses` take no arguments. Recompilation can invalidate macro-assigned values and can rerun hooks; avoid unnecessary Check/UpdateDiagram calls. They are not substitutes for solving or proof that Diagram objects exist. `CalculationTime` and `CompilationTime` are values on an assignment RHS. `Pause` accepts literal seconds and `Delay` literal microseconds, with a total declared wait budget of 10 seconds per program. Interactive pause is prohibited.

`ShowWindow`/`HideWindow` support current-document windows, including Diagram, Equations, Solution, Arrays, Lookup, Parametric, Plot and Residuals. ShowWindow geometry accepts bounded literals with optional `px`, `in` or `cm`. ErrorMessages, WarningMessages and Macro targets are rejected. `VarInfo` supports a scalar variable followed by Guess, Lower, Upper, Units, AltUnits, Display, Style and Key fields. It does not change global defaults.

Reviewed table/plot forms include NewLookup, NewTable, Lookup/Lookup$/Parametric cell assignment, LookupColInfo, NewPlot, ModifyPlot, ModifyAxis, AddPlotText and AddPlotLine. Use literal in-memory names containing letters, digits, spaces, `_` or `-`; a table name cannot be a path. Provide explicit bounded Rows. For example:

```ees
NewLookup 'Study' Rows=3 Cols=2
LookupColInfo 'Study' 1 'T\K' F1
LookupColInfo 'Study' 2 'Q\kW' F1
Lookup['Study',1,1]=300
NewPlot Name='Curve' Table='Study' X=T Y=Q Rows=1..3 Color=Blue
```

Populate every plotted cell. Both editions passed the isolated lookup/plot tests. NewLookup requires integer rows (1..10000) and columns (1..256); NewTable allows 1..1000 integer rows. Document budgets are 16 tables, 250000 cells per table, 1000000 cells total and 128 graphics constructors. Names and display text cannot contain artifact placeholders.

Calculation dispatch (`Solve`, `SolveTable`, Maximize/Minimize and their table forms, Uncertainty/UncertaintyTable) is prohibited by policy 1. Both tested EES editions explicitly rejected Solve, Minimize, Uncertainty and SolveTable inside After hooks. Before-hook experiments did not establish a reliable supported workflow. The launcher owns the numerical Solve operation. Table creation, editing and plotting are supported; do not substitute an indirect macro or an external file to run the deferred operations.

## Bound files

Follow [artifacts](artifacts.md). A file argument must be exactly one single-quoted declared placeholder. Never pass a literal path, string variable, concatenated filename, clipboard selector or `?`. Save, SavePlot, SaveLookup, SaveTable, SaveArrays, SaveIntegral, SaveSolution and SaveVarInfo use validated output bindings. Macro Export/ExportText also use output bindings and explicit variable lists; only unique /H /V /U /N flags are admitted. ExportText requires string variables. AddDiagramPicture uses a validated raster input. Append flags and default filenames are prohibited. Save requires `.ees` or `.ees64`; use the selected edition's native extension. Require `native_document_output_capable=true`. Windows device names, alternate data streams and reparse-point paths are rejected.

```ees
$RunMacroAfter
Save '{{NATIVE_DOCUMENT}}'
$EndMacro
```

The principal `{{OUTPUT_FILE}}` stays on exactly one `$Export`/`$ExportText`. EES exports it before After runs. Audit an After-generated table/plot/solution from its own artifact. Inspect fresh EES diagnostics even if every requested file was produced.

The runner anchors the process working directory and native macro trace inside its private run directory. User-supplied LogFileName may only be blank to disable logging. Explicit log paths and Log/LogV are not admitted. EES and its installed libraries are trusted native software: this validator is not an operating-system sandbox, and `/AI` is not a substitute for the allowlist.
