# Native Diagram workflow

Load only when constructing or maintaining a native EES Diagram. Read [macros](macros.md) and [artifacts](artifacts.md) first. The new Diagram commands were announced in EES 12.379 (file version 12.3.7.9), but a version threshold is not proof of execution. The 0.9.0-beta examples passed construction, native reopening and repeated-input checks in EES Professional 12.390 (32-bit) and 12.381 (64-bit). Separate native fixtures verified named deletion/replacement, retention of an unrelated object and picture retention with the staged image folder withheld in both editions. Repeat these checks for each new application; numerical success alone does not prove its Diagram behavior.

## Layout and variables

The reviewed builders are AddDiagramText, AddDiagramInput, AddDiagramOutput, AddDiagramPicture, AddDiagramLine and named DeleteDiagramItem. Use stable names such as `hx_hot_in`, not display labels or paths. `/ALL` deletion is prohibited. Limit changes to the objects owned by the application; retain unrelated objects and user-edited inputs.

X/Y are normalized to the Diagram window: (0,0) is upper left and (1,1) lower right. LEFT/TOP are pixel alternatives. Lines use complete X1/Y1/X2/Y2 or X1P/Y1P/X2P/Y2P coordinates; do not mix coordinate systems. Establish the window size for a reproducible layout. Fonts use native indices 0..7 (0 default, 1 Arial, 2 Times New Roman, 3 Courier New, 4 Symbol, 5 Century SchoolBk, 6 Bookman Old Style, 7 MS Sans Serif). Use Plain, Bold, Italic or Underline and the reviewed named colors. Font size is in points.

```ees
ShowWindow Diagram Width=900 px Height=600 px
AddDiagramText NAME='hx_title' TEXT='Counterflow heat exchanger' X=.08 Y=.05 FONT=1 SIZE=20 STYLE=Bold COLOR=Blue
AddDiagramInput NAME='hx_hot_in' VARIABLE=T_h_in X=.08 Y=.2 SIZE=12 SHOWVARNAME=true SHOWVARUNITS=true
AddDiagramOutput NAME='hx_duty' VARIABLE=Q_dot X=.6 Y=.65 SIZE=12 SHOWVARNAME=true SHOWVARUNITS=true
AddDiagramLine NAME='hx_hot_arrow' X1=.2 Y1=.4 X2=.8 Y2=.4 LINETYPE=SOLID2 ARROWTYPE=1 ARROWSIZE=4
```

Set numerical units explicitly using `$UnitSystem`, `$VarInfo` or reviewed VarInfo fields. Labels do not convert property-function inputs. Inputs must be initialized deliberately once, then read from the Diagram on repeated calculations; never assign defaults unconditionally during each interactive solve. An equation and a Diagram input must not simultaneously define the same variable.

The example uses EES `$IfNot DiagramWindow` to select defaults and `build_mode=1` when the Diagram is closed, and `build_mode=0` when it is visible. Macro IF statements guard construction and native Save with that mode; the primary export is also conditional. This is a build-once pattern, not an object-existence test. Closing the Diagram changes the condition and can re-enable defaults/build operations. Verify reopening, edited inputs and repeated calculations in the selected edition before distribution; do not assume the condition makes a document independently portable.

## Images, updates and independent verification

AddDiagramPicture requires a declared raster input placeholder. Accepted extensions are BMP, PNG, GIF, TIF/TIFF and JPG/JPEG, with matching file signatures and a 20 MiB input limit. EMF is deliberately excluded from picture imports to avoid confusion with executable EES macro files. Inputs are copied into the private run folder. The development fixtures retained their picture when reopened with that input folder withheld; verify the same property for each new document. This does not remove stale build-time paths from the saved equations or prove every format embeds identically.

Do not assume repeating AddDiagram commands updates an existing named object safely. Before releasing an interactive application, test a first build, a second calculation with an edited input, and a document containing an existing owned object plus an unrelated object. Test explicit named replacement separately; replacement must not reset unrelated user controls.

The verified replacement pattern is explicit `DeleteDiagramItem NAME='owned_item'` followed by AddDiagramText or the appropriate reviewed builder for that same name. Name deletion is limited to application-owned objects. An unrelated text object survived this sequence in both tested editions. Do not generalize that result to unreviewed automatic upsert semantics.

EES opens a newly built Diagram in Development mode on the tested installations. Switch its D/A control to Application mode before editing input values; the drawing toolbar is then hidden. Use the native Solve command (F2) to calculate. Window size, monitor scaling and saved EES layout affect apparent font size; inspect the rendered layout and adjust FONT/SIZE and spacing for the target display. Avoid changing persistent preferences as part of building a document.

Numerical success proves only the model. Independently inspect the native Diagram and confirm text, controls, lines and pictures individually. Record input values and object count before/after repeated calculations. `GetDiagramAttribute('hx_title.left')` is a diagnostic, not a sufficient construction test: defining `hx_title.left` in the equations can make it return that value without proving that an object exists. The development probes returned -9999, infinity or a source-defined value under different arrangements, and the function failed as an assignment RHS in a Before macro. Do not use it alone as a build guard or a rendering assertion.

Save native documents with a bound output, then reopen and recalculate from the visible Diagram. Audit units, balances, changed-input sensitivity and preserved input values. A nonempty `.ees` file is insufficient evidence of Diagram construction. Creating a distributable executable is not exposed by this allowlist; use the native EES distributable workflow separately after the application is verified. External programs and executable output artifacts remain prohibited.
