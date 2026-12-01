# CDRnBRIDGE

**Open newer CorelDRAW documents in older CorelDRAW installations.**

[![Release](https://img.shields.io/badge/release-v0.7.2-blue)](#release-status) ![Platform](https://img.shields.io/badge/platform-Windows%20x64-0078D4) ![Status](https://img.shields.io/badge/status-experimental-orange)

CDRnBRIDGE is an independent CorelDRAW add-on powered by the [TraceDraw](https://github.com/tracedraw/tracedraw) CDR reader and writer. It reconstructs a compatible CDR document and opens it in a new document tab in the running CorelDRAW instance, rather than merely changing version markers or displaying a flattened preview.

## Release status

**First successful field test: CorelDRAW v26 opened a v27 CDR using CDRnBRIDGE v0.7.1.** Reported by the project developer on December 1, 2026. This is a preliminary result, not a guarantee of complete fidelity or compatibility with every document.

| Host | Source CDR | Result |
|---|---|---|
| v26 | v27 | Opened (developer-reported) |
| v24 | v25–v27 | Not verified with the current TraceDraw engine |
| Other hosts | Other versions | Community testing needed |

See [compatibility testing](docs/COMPATIBILITY.md).

## Features

- Session diagnostics in the Docker: refresh, copy, and open log folder.
- UTC timestamps, operation IDs, host version, engine output, exit code, native HRESULT, page/shape counts and cleanup status.
- Installer transcript and separate native startup/build logs.

- Integrated CorelDRAW Docker with a single **Open newer CDR** action.
- Independent Rust CDR decoding and version-aware writing via TraceDraw.
- Automatic target version selection from the running CorelDRAW executable (writer range: 7–27).
- Full-document opening, designed to retain pages, layers and editable objects where supported by the parser and writer.
- No Python, JXL dependency, Corel DLL patching or version-marker spoofing.
- Original source file is read-only during conversion; temporary output is cleaned up on a best-effort basis.
- Local source build with automatic Git/Rust/Cargo setup and SDK discovery.

## Installation

### Requirements

- Windows x64 and a locally installed CorelDRAW with `VGCoreAuto.tlb` and `Corel.Interop.VGCore.dll`.
- Visual Studio C++ Build Tools with Desktop development with C++ and Windows SDK.
- .NET Framework 4.x C# compiler and WPF assemblies.
- Internet access and sufficient disk space for TraceDraw and Rust builds.
- Administrator approval for add-on deployment. Git and Rust are bootstrapped if missing; if winget is unavailable, Git may require manual installation.

### Steps

1. Download and extract the source archive from the repository or Releases page.
2. Close all CorelDRAW instances.
3. Run `INSTALL.bat` and select an eligible SDK, or select `A` to attempt all eligible installations.
4. Review the installer output and approve deployment when prompted.
5. Restart CorelDRAW and open **Window → Dockers → CDRnBRIDGE** if it is not already visible.

The installer downloads a pinned TraceDraw revision and compiles the engine locally. This release does not contain a precompiled Windows binary.

## Usage

1. In the CDRnBRIDGE Docker, click **Open newer CDR**.
2. Select the original `.cdr` file and review any conversion warnings.
3. Verify the opened document, including page count, page sizes, text, colors, layers and objects.
4. Use **Save As** to a new destination. Never overwrite an important original with an unverified result.

## Architecture

```mermaid
flowchart TD
    A[Original CDR - read only] --> B[TraceDraw Rust reader]
    B --> C[Document model and parse report]
    C --> D[Version-aware CDR writer]
    D --> E[Private temporary CDR]
    E --> F[VGCore OpenDocument]
    F --> G[CorelDRAW document tab]
```

The C# Docker launches the Rust engine as a separate process. The C++ CPG host invokes the installed VGCore SDK to open the generated document in the current instance. The engine refuses conversion when the reader reports skipped objects and checks whether the written document can be read back by TraceDraw. Other warnings require user confirmation. This is not a complete fidelity check.

## Limitations

- Experimental: opening a document does not establish that every object or effect is preserved.
- Multipage and editable-object retention need further field tests.
- Temporary CDR output is required; cleanup can fail if the file is locked.
- Native File → Open / Ctrl+O interception and fully in-memory object reconstruction are not implemented.
- Saving edits in the original newer CDR format is not guaranteed.
- Future CDR versions are not guaranteed; upstream currently writes versions 7–27.
- Keep backups. The wrapper and generated documents should be tested before production use.

## Diagnostics and logging

Open the Docker and use **Refresh log**, **Copy session log**, or **Open log folder**. `OPEN-LOG.bat` also opens the diagnostics folder. No network upload or telemetry is implemented.

| Log | Location relative to `%LOCALAPPDATA%\CDRnBRIDGE` |
|---|---|
| Runtime session | `logs/bridge-*.log` |
| Installer transcript | `logs/install-*.log` |
| Native lifecycle and COM errors | `startup.log` |
| Native compiler output | `addon-build-*/native-build.log` |

Each conversion has a unique operation ID. An `OPENED` event indicates that Corel returned a document with pages and top-level objects; it does not certify visual fidelity. `UNVERIFIED`, `ERROR`, and `CLEANUP_FAILED` identify conditions requiring review. The viewer refreshes at stage boundaries, not continuously during Rust decoding. Logs are retained locally until manually removed; review paths, fonts, client names and exception messages before sharing. Installer transcripts may not capture all output from elevated deployment or external programs. See [troubleshooting](docs/TROUBLESHOOTING.md).

The v26 host / v27 source opening was reported on v0.7.1; v0.7.2 changes diagnostics and still requires Windows regression testing.

## Development and credits

CDRnBRIDGE is a separate project from JXL Novorius. Its plugin integration follows the same general native-host/Docker architecture.

The independent CDR implementation comes from [TraceDraw](https://github.com/tracedraw/tracedraw), pinned to [`e0b22bb`](https://github.com/tracedraw/tracedraw/tree/e0b22bb2a0d59390b594473e471eb478549b4cf8). TraceDraw is MIT OR Apache-2.0 licensed; its source is downloaded at build time, not bundled here. Upstream license files accompany the normally built engine. See [NOTICE](NOTICE) and [third-party attribution](docs/THIRD-PARTY.md).

CorelDRAW is a third-party product. CDRnBRIDGE is not affiliated with or endorsed by Corel. The project wrapper's distribution license has not yet been selected by its owner; see [LICENSING.md](LICENSING.md).

Contributions and reproducible compatibility reports are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md).
