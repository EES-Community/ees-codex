# Macro command review for 0.9.0-beta

The review covers every command group in the official index, grouped aliases, expanded application/device commands, CallMacro, the unlinked InsertParametricColumn entry, and SaveIntegral/SaveVarInfo documented on the Save page. Unknown commands are prohibited. The restrictions describe the launcher grammar, which is narrower than native EES syntax. Permitted calculation-time values are assignment RHS values, not standalone commands.

The launcher validates source and workspace artifacts; it is not an operating-system sandbox for EES or its installed libraries. `/AI` is not used as a security guarantee. All branches are checked. Only inline Before/After blocks are supported; external and named macros remain prohibited.

**165 names/aliases:** 6 Permitted, 39 Permitted with restrictions, 120 Prohibited.

Document budgets: 128 graphics constructors; 16 tables; 250000 cells per table and 1000000 cells per program. File operations, construction, waits and recompilation/reset commands cannot execute in loops. Loops have at most 1000 iterations and 10000 expanded statements.

| Command | Classification | Boundary / reason |
|---|---|---|
| [AddDiagramInput](https://fchartsoftware.com/ees/eeshelp/hs4520.htm) | Permitted with restrictions | Named main-Diagram objects only; explicit options, no /ALL; literal text/name or statically known strings; raster pictures require one declared input artifact. |
| [AddDiagramLine](https://fchartsoftware.com/ees/eeshelp/hs4550.htm) | Permitted with restrictions | Named main-Diagram objects only; explicit options, no /ALL; literal text/name or statically known strings; raster pictures require one declared input artifact. |
| [AddDiagramOutput](https://fchartsoftware.com/ees/eeshelp/hs4530.htm) | Permitted with restrictions | Named main-Diagram objects only; explicit options, no /ALL; literal text/name or statically known strings; raster pictures require one declared input artifact. |
| [AddDiagramPicture](https://fchartsoftware.com/ees/eeshelp/hs4540.htm) | Permitted with restrictions | Named main-Diagram objects only; explicit options, no /ALL; literal text/name or statically known strings; raster pictures require one declared input artifact. |
| [AddDiagramText](https://fchartsoftware.com/ees/eeshelp/hs4510.htm) | Permitted with restrictions | Named main-Diagram objects only; explicit options, no /ALL; literal text/name or statically known strings; raster pictures require one declared input artifact. |
| [AddPlotLine](https://fchartsoftware.com/ees/eeshelp/hs4003.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [AddPlotText](https://fchartsoftware.com/ees/eeshelp/hs4001.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [AlterValues](https://fchartsoftware.com/ees/eeshelp/hs4005.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Arrays](https://fchartsoftware.com/ees/eeshelp/hs4007.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Assign](https://fchartsoftware.com/ees/eeshelp/hs4010.htm) | Permitted with restrictions | Scalar/indexed numerical expressions or statically known string assignments; reviewed functions only; documented macro keywords cannot be targets. |
| [Beep](https://fchartsoftware.com/ees/eeshelp/hs4015.htm) | Prohibited | Interactive input, dialogs, printing or unsolicited side effects; prohibited. |
| [CalculationTime](https://fchartsoftware.com/ees/eeshelp/hs4396.htm) | Permitted | Zero-argument numeric value on assignment RHS, not a standalone command. |
| [CallMacro](https://fchartsoftware.com/ees/eeshelp/macro_commands.htm) | Prohibited | External/indirect code, library or macro execution; keep exact supported $Load directives instead. |
| [Check](https://fchartsoftware.com/ees/eeshelp/hs4020.htm) | Permitted | No arguments; current document only; prohibited inside loops because recompilation or state reset can invalidate loop assumptions. Recompilation may invalidate macro-assigned values. |
| [CheckBox](https://fchartsoftware.com/ees/eeshelp/hs4025.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [ClearClipboard](https://fchartsoftware.com/ees/eeshelp/hs4373.htm) | Prohibited | Clipboard or unvalidated file access; use existing validated $Import/$Export directives for file operations. |
| [ClearLookupColumn](https://fchartsoftware.com/ees/eeshelp/hs4030.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [CompilationTime](https://fchartsoftware.com/ees/eeshelp/hs4397.htm) | Permitted | Zero-argument numeric value on assignment RHS, not a standalone command. |
| [Copy](https://fchartsoftware.com/ees/eeshelp/hs4035.htm) | Prohibited | Clipboard or unvalidated file access; use existing validated $Import/$Export directives for file operations. |
| [CopyFile](https://fchartsoftware.com/ees/eeshelp/hs4037.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [DefVarInfo](https://fchartsoftware.com/ees/eeshelp/hs4040.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [Delay](https://fchartsoftware.com/ees/eeshelp/hs4045.htm) | Permitted with restrictions | Literal nonnegative timed wait only: Pause in seconds, Delay in microseconds; at most 10 seconds total declared wait per program; outside loops. No interactive pause. |
| [DeleteDiagramItem](https://fchartsoftware.com/ees/eeshelp/hs4047.htm) | Permitted with restrictions | Named main-Diagram objects only; explicit options, no /ALL; literal text/name or statically known strings; raster pictures require one declared input artifact. |
| [DeleteLookup](https://fchartsoftware.com/ees/eeshelp/hs4055.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeleteLookupColumn](https://fchartsoftware.com/ees/eeshelp/hs4372.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeleteLookupRows](https://fchartsoftware.com/ees/eeshelp/hs4365.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeleteParametric](https://fchartsoftware.com/ees/eeshelp/hs4060.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeleteParametricColumn](https://fchartsoftware.com/ees/eeshelp/hs4362.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeleteParametricRows](https://fchartsoftware.com/ees/eeshelp/hs4370.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeleteParametricRuns](https://fchartsoftware.com/ees/eeshelp/hs4370.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DeletePlot](https://fchartsoftware.com/ees/eeshelp/hs4065.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DuplicateLookupTable](https://fchartsoftware.com/ees/eeshelp/hs4074.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DuplicateParametricTable](https://fchartsoftware.com/ees/eeshelp/hs4072.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DuplicatePlot](https://fchartsoftware.com/ees/eeshelp/hs4070.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [DuplicateTable](https://fchartsoftware.com/ees/eeshelp/hs4072.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Else](https://fchartsoftware.com/ees/eeshelp/hs4105.htm) | Permitted with restrictions | One ELSE in an open IF. |
| [EndIf](https://fchartsoftware.com/ees/eeshelp/hs4105.htm) | Permitted with restrictions | Matching open IF. |
| [EqnWindowTab](https://fchartsoftware.com/ees/eeshelp/hs4076.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [EXCEL.Cell](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.Copy](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.FileNew](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.FileOpen](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.FileSaveAs](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.Hide](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.Paste](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.Quit](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.RANGE](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.Sheet](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [EXCEL.Show](https://fchartsoftware.com/ees/eeshelp/hs4075.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [Export](https://fchartsoftware.com/ees/eeshelp/hs4080.htm) | Permitted with restrictions | One declared output artifact; explicit variable list (maximum 128); only /H /V /U /N flags; no append, clipboard, literal paths, implicit ranges or loop execution. The principal result stays on $Export/$ExportText. |
| [ExportText](https://fchartsoftware.com/ees/eeshelp/hs4080.htm) | Permitted with restrictions | One declared output artifact; explicit variable list (maximum 128); only /H /V /U /N flags; no append, clipboard, literal paths, implicit ranges or loop execution. The principal result stays on $Export/$ExportText. |
| [Font](https://fchartsoftware.com/ees/eeshelp/hs4082.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [GetDirectory](https://fchartsoftware.com/ees/eeshelp/hs4085.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [GetFirstFile$](https://fchartsoftware.com/ees/eeshelp/hs4090.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [GetNextFile$](https://fchartsoftware.com/ees/eeshelp/hs4090.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [GOTO](https://fchartsoftware.com/ees/eeshelp/hs4095.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [HideWindow](https://fchartsoftware.com/ees/eeshelp/hs4100.htm) | Permitted with restrictions | Reviewed document windows only; cannot suppress EES diagnostic messages. |
| [If](https://fchartsoftware.com/ees/eeshelp/hs4105.htm) | Permitted with restrictions | Multiline IF condition THEN / optional ELSE / ENDIF. No nested IF or single-line branches. |
| [Import](https://fchartsoftware.com/ees/eeshelp/hs4110.htm) | Prohibited | Clipboard or unvalidated file access; use existing validated $Import/$Export directives for file operations. |
| [ImportText](https://fchartsoftware.com/ees/eeshelp/hs4110.htm) | Prohibited | Clipboard or unvalidated file access; use existing validated $Import/$Export directives for file operations. |
| [Include](https://fchartsoftware.com/ees/eeshelp/hs4111.htm) | Prohibited | External/indirect code, library or macro execution; keep exact supported $Load directives instead. |
| [Input](https://fchartsoftware.com/ees/eeshelp/hs4112.htm) | Prohibited | Interactive input, dialogs, printing or unsolicited side effects; prohibited. |
| [InsertLookupColumn](https://fchartsoftware.com/ees/eeshelp/hs4115.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [InsertLookupRows](https://fchartsoftware.com/ees/eeshelp/hs4115.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [InsertParametricColumn](https://fchartsoftware.com/ees/eeshelp/macro_commands.htm) | Prohibited | Listed without an individual syntax reference; ambiguous command is rejected. |
| [InsertParametricRuns](https://fchartsoftware.com/ees/eeshelp/hs4120.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Label](https://fchartsoftware.com/ees/eeshelp/hs4125.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [LatexPDF](https://fchartsoftware.com/ees/eeshelp/hs4380.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [Load](https://fchartsoftware.com/ees/eeshelp/hs4130.htm) | Prohibited | External/indirect code, library or macro execution; keep exact supported $Load directives instead. |
| [LoadLib](https://fchartsoftware.com/ees/eeshelp/hs4130.htm) | Prohibited | External/indirect code, library or macro execution; keep exact supported $Load directives instead. |
| [Log](https://fchartsoftware.com/ees/eeshelp/hs4135.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [LogFileName](https://fchartsoftware.com/ees/eeshelp/hs4135.htm) | Permitted with restrictions | No arguments: disable implicit macro logging. Filename forms prohibited. Launcher also injects the disabling command. |
| [LogV](https://fchartsoftware.com/ees/eeshelp/hs4135.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [LOOKUP](https://fchartsoftware.com/ees/eeshelp/hs4140.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [Lookup$](https://fchartsoftware.com/ees/eeshelp/hs4140.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [LookupColInfo](https://fchartsoftware.com/ees/eeshelp/hs4145.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [MATLAB.Execute](https://fchartsoftware.com/ees/eeshelp/hs4150.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [MATLAB.GetTable](https://fchartsoftware.com/ees/eeshelp/hs4150.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [MATLAB.GetVariable](https://fchartsoftware.com/ees/eeshelp/hs4150.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [MATLAB.Open](https://fchartsoftware.com/ees/eeshelp/hs4150.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [MATLAB.Quit](https://fchartsoftware.com/ees/eeshelp/hs4150.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [MATLAB.SetVariable](https://fchartsoftware.com/ees/eeshelp/hs4150.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [Maximize](https://fchartsoftware.com/ees/eeshelp/hs4155.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [MaximizeTable](https://fchartsoftware.com/ees/eeshelp/hs4155.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [MessageDialog](https://fchartsoftware.com/ees/eeshelp/hs4160.htm) | Prohibited | Interactive input, dialogs, printing or unsolicited side effects; prohibited. |
| [MessageWindow](https://fchartsoftware.com/ees/eeshelp/hs4161.htm) | Prohibited | Interactive input, dialogs, printing or unsolicited side effects; prohibited. |
| [Minimize](https://fchartsoftware.com/ees/eeshelp/hs4165.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [MinimizeTable](https://fchartsoftware.com/ees/eeshelp/hs4165.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [ModifyAxis](https://fchartsoftware.com/ees/eeshelp/hs4170.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [ModifyPlot](https://fchartsoftware.com/ees/eeshelp/hs4175.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [New](https://fchartsoftware.com/ees/eeshelp/hs4180.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [New3DPlot](https://fchartsoftware.com/ees/eeshelp/hs4196.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [NewContourPlot](https://fchartsoftware.com/ees/eeshelp/hs4185.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [NewLookup](https://fchartsoftware.com/ees/eeshelp/hs4190.htm) | Permitted with restrictions | Literal in-memory names and integer dimensions; at most 16 tables, 250000 cells per table and 1000000 cells per program; construction outside loops. NewTable has at most 1000 rows; NewLookup at most 10000 rows and 256 columns. |
| [NewPlot](https://fchartsoftware.com/ees/eeshelp/hs4195.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [NewTable](https://fchartsoftware.com/ees/eeshelp/hs4200.htm) | Permitted with restrictions | Literal in-memory names and integer dimensions; at most 16 tables, 250000 cells per table and 1000000 cells per program; construction outside loops. NewTable has at most 1000 rows; NewLookup at most 10000 rows and 256 columns. |
| [ONERROR GOTO](https://fchartsoftware.com/ees/eeshelp/hs4205.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [Open](https://fchartsoftware.com/ees/eeshelp/hs4210.htm) | Prohibited | External/indirect code, library or macro execution; keep exact supported $Load directives instead. |
| [OpenLookup](https://fchartsoftware.com/ees/eeshelp/hs4215.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [Overlay3DPlot](https://fchartsoftware.com/ees/eeshelp/hs4221.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [OverlayPlot](https://fchartsoftware.com/ees/eeshelp/hs4220.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Parametric](https://fchartsoftware.com/ees/eeshelp/hs4225.htm) | Permitted with restrictions | Current document only; explicit literal table/plot names and reviewed named options; bounded rows/dimensions. |
| [Paste](https://fchartsoftware.com/ees/eeshelp/hs4230.htm) | Prohibited | Clipboard or unvalidated file access; use existing validated $Import/$Export directives for file operations. |
| [Pause](https://fchartsoftware.com/ees/eeshelp/hs4235.htm) | Permitted with restrictions | Literal nonnegative timed wait only: Pause in seconds, Delay in microseconds; at most 10 seconds total declared wait per program; outside loops. No interactive pause. |
| [Print](https://fchartsoftware.com/ees/eeshelp/hs4240.htm) | Prohibited | Interactive input, dialogs, printing or unsolicited side effects; prohibited. |
| [PrintSetup](https://fchartsoftware.com/ees/eeshelp/hs4245.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [PropPlot](https://fchartsoftware.com/ees/eeshelp/hs4250.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Quit](https://fchartsoftware.com/ees/eeshelp/hs4255.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [RadioButton](https://fchartsoftware.com/ees/eeshelp/hs4260.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Reference](https://fchartsoftware.com/ees/eeshelp/hs4252.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [RenameFile](https://fchartsoftware.com/ees/eeshelp/hs4265.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [RenamePlot](https://fchartsoftware.com/ees/eeshelp/hs4270.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Repeat](https://fchartsoftware.com/ees/eeshelp/hs4275.htm) | Permitted with restrictions | Immediately initialized integer counter; last body statement increments/decrements by one, exactly one counter write; 1..1000 iterations and 10000 expanded statements; no nested loops. |
| [Reset](https://fchartsoftware.com/ees/eeshelp/hs4280.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [ResetGuesses](https://fchartsoftware.com/ees/eeshelp/hs4285.htm) | Permitted | No arguments; current document only; prohibited inside loops because recompilation or state reset can invalidate loop assumptions. Recompilation may invalidate macro-assigned values. |
| [RetrieveParametric](https://fchartsoftware.com/ees/eeshelp/hs4290.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [RetrievePlot](https://fchartsoftware.com/ees/eeshelp/hs4291.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [Run](https://fchartsoftware.com/ees/eeshelp/hs4295.htm) | Prohibited | External/indirect code, library or macro execution; keep exact supported $Load directives instead. |
| [Save](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SaveArrays](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SaveIntegral](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SaveLookup](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SavePlot](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SaveSolution](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SaveTable](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [SaveVarInfo](https://fchartsoftware.com/ees/eeshelp/hs4300.htm) | Permitted with restrictions | Exact single-quoted artifact placeholder; workspace-contained, staged, extension checked; no defaults, variable filenames, append, clipboard or interactive selection. |
| [Serial.Close](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.Open](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.ReadChar](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.ReadNumber](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.ReadString](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.ReadtoLookup](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.WriteChar](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.WriteNumber](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [Serial.WriteString](https://fchartsoftware.com/ees/eeshelp/hs4305.htm) | Prohibited | Serial-port/device communication; prohibited in all forms. |
| [SetDirectory](https://fchartsoftware.com/ees/eeshelp/hs4310.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [ShowWindow](https://fchartsoftware.com/ees/eeshelp/hs4315.htm) | Permitted with restrictions | Reviewed document windows and bounded literal geometry only; no ErrorMessages, WarningMessages or Macro dialogs. |
| [Solve](https://fchartsoftware.com/ees/eeshelp/hs4320.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [SolveTable](https://fchartsoftware.com/ees/eeshelp/hs4320.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [Sort](https://fchartsoftware.com/ees/eeshelp/hs4322.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [Stop](https://fchartsoftware.com/ees/eeshelp/hs4325.htm) | Prohibited | Unbounded/error-hiding control flow, solver ownership, or loss of the validated current program; prohibited. |
| [StopCrit](https://fchartsoftware.com/ees/eeshelp/hs4330.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [StoreParametric](https://fchartsoftware.com/ees/eeshelp/hs4385.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [StorePlot](https://fchartsoftware.com/ees/eeshelp/hs4386.htm) | Prohibited | Unbound filesystem operation or secondary file references; not admitted. Use validated artifacts/directives where supported. |
| [TabStops](https://fchartsoftware.com/ees/eeshelp/hs4335.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [Uncertainty](https://fchartsoftware.com/ees/eeshelp/hs4340.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [UncertaintyTable](https://fchartsoftware.com/ees/eeshelp/hs4340.htm) | Prohibited | Calculation dispatch is not admitted by policy 1. Native EES rejects calculation commands inside After hooks; Before-hook dispatch is not verified. Use the launcher-owned Solve operation; indirect execution remains prohibited. |
| [Units](https://fchartsoftware.com/ees/eeshelp/hs4345.htm) | Prohibited | Default, persistent or solver/reference configuration scope; retain explicit equation directives rather than macro changes. |
| [Until](https://fchartsoftware.com/ees/eeshelp/hs4275.htm) | Permitted with restrictions | Literal >= or <= bound paired with the canonical REPEAT counter. |
| [UpdateDiagram](https://fchartsoftware.com/ees/eeshelp/hs4348.htm) | Permitted | No arguments; current document only; prohibited inside loops because recompilation or state reset can invalidate loop assumptions. Recompilation may invalidate macro-assigned values. |
| [UpdateGuesses](https://fchartsoftware.com/ees/eeshelp/hs4350.htm) | Permitted | No arguments; current document only; prohibited inside loops because recompilation or state reset can invalidate loop assumptions. Recompilation may invalidate macro-assigned values. |
| [UpdatePlot](https://fchartsoftware.com/ees/eeshelp/hs4371.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [VarInfo](https://fchartsoftware.com/ees/eeshelp/hs4355.htm) | Permitted with restrictions | One scalar variable; reviewed Guess, Lower, Upper, Units, AltUnits, Display, Style and Key fields. |
| [VectorPlot](https://fchartsoftware.com/ees/eeshelp/hs4400.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [VectorPlot2D](https://fchartsoftware.com/ees/eeshelp/hs4400.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [VectorPlot3D](https://fchartsoftware.com/ees/eeshelp/hs4400.htm) | Prohibited | Outside the reviewed 0.9 grammar; use an explicitly supported alternative. |
| [WORD.FileNew](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.FileOpen](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.FileSaveAs](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.Hide](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.Insert](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.Paste](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.PasteSpecial](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.Quit](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
| [WORD.Show](https://fchartsoftware.com/ees/eeshelp/hs4360.htm) | Prohibited | Communication with another application or external execution; prohibited in all forms. |
