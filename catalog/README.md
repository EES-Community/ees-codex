# EES routine catalog

`EES_Tool_Metadata.json` is the GitHub-hosted catalog consumed by EES Codex Launcher update checks. It is generated outside this repository from the authoritative Engineering Tool Dialog database. A typical EES installation does not contain this file.

The trusted catalog record is published in [`update/latest.json`](../update/latest.json). Launchers compare the manifest SHA-256 with their actual installed catalog. They do not silently replace it: `Update-EES-Catalog.ps1` asks for confirmation, verifies the approved GitHub URL, SHA-256, required JSON collections and routine count, then retains the previous catalog as a backup.

## Publishing a regenerated catalog

From a clean checkout of `main` on the EES development computer:

```powershell
& .\tools\Publish-EES-Catalog.ps1 -Commit -Push
```

By default the script reads:

```text
C:\EES_Dev - Work\Userlib\EES_System\EES_Tool_Metadata.json
```

It validates the source, updates this canonical copy and both bundled launcher copies, refreshes hashes, counts, documentation and the trusted update manifest, runs the update and coordinated release tests, commits the exact repository changes, and pushes `main`. Use `-Commit` without `-Push` when repository policy requires a pull request.

The launchers download the canonical file from:

```text
https://raw.githubusercontent.com/EES-Community/ees-codex/main/catalog/EES_Tool_Metadata.json
```
