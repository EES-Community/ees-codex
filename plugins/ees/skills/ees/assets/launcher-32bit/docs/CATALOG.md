# EES tool metadata — 32-bit edition

The package contains an exact release snapshot of the owner-maintained `EES_Tool_Metadata.json`, generated from the authoritative Engineering Tool Dialog database and redistributed with the owner's permission. The catalog helpers always search this packaged JSON. They never merge rows from another catalog or from the configured EES installation.

## Current snapshot

The packaged schema-version 1 file contains 816 routine rows, 353 categories, 1,676 routine-category relationships, 1,586 keywords, 1,186 signatures, and 7,538 parameter rows. Its SHA-256 is `E9E3BF6B693E03CE1FAFAC31E897BE68AD8854B53F8ABF2CCEA58E4B891B9119`.

The helper exposes the same 816 routines as searchable views; the current snapshot has no signature-only routines. Any in-memory relationship normalization performed by the helper does not modify the source file or merge another catalog.

`Get-EES-Catalog-Info.ps1` reports the packaged path, hash, timestamp, schema version, and row counts. A development or specially prepared EES installation may also have `EES_Tool_Metadata.json` beside its executable; a typical customer installation does not. When present, that file is read only to calculate `installed_metadata_match`. It is never a fallback catalog and its contents are never added to search results. That flag is discovery evidence, not proof that every supporting library dependency will compile.

## Catalog updates

The trusted repository update manifest publishes the latest catalog SHA-256, source timestamp, download URL, and routine count. Ordinary launcher and skill update checks compare that SHA-256 with the actual installed catalog and report a difference without changing files. To check or update explicitly:

```powershell
& "$env:LOCALAPPDATA\EES-Codex-Launcher-32bit\Update-EES-Catalog.ps1" -CheckOnly
& "$env:LOCALAPPDATA\EES-Codex-Launcher-32bit\Update-EES-Catalog.ps1"
```

The second command asks for confirmation, downloads only from the approved EES-Community GitHub location, verifies the trusted SHA-256 and JSON schema, and retains the prior file as `EES_Tool_Metadata.previous.json`. It never updates silently during an EES calculation.

## Compact and full output

Use compact output for initial discovery:

```powershell
& "$env:LOCALAPPDATA\EES-Codex-Launcher-32bit\Search-EES-Library.ps1" `
  -Query 'compressor efficiency' -Limit 3 -Detail Compact
& "$env:LOCALAPPDATA\EES-Codex-Launcher-32bit\Get-EES-Routine.ps1" `
  -RoutineID 'Compressor2_CL' -Detail Compact
```

Compact mode returns only the routine identifier and type, short description, primary syntax, required load directive, installed-metadata match, and deprecation or replacement information. Use `-Detail Full` for one selected routine when alternate signatures, parameters, keywords, categories, paths, hashes, or help references are needed. `Full` remains the default so existing calls still receive detailed output.

## Availability and `$Load`

During a controlled 32-bit solve, this launcher passes `/AI` to EES so Component, Heat Transfer, Incompressible, Mechanical Design, and NASA are available for that run. Search and detail results still return `required_load_directive` when an exact symbolic directive makes a model portable to an ordinary EES session. The launcher permits four such directives: Component Library, Mechanical, NASA, and Incompressible.

Always compile-test a candidate routine against the installed 32-bit libraries. The installation test uses `/AI` to exercise routines from all five application libraries without `$Load` directives and verifies that the persistent profile autoload setting is unchanged.

Inspect catalog status with:

```powershell
& "$env:LOCALAPPDATA\EES-Codex-Launcher-32bit\Get-EES-Catalog-Info.ps1"
```
