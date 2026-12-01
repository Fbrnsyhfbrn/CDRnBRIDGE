# CDRnBRIDGE 0.7.1 — TraceDraw engine experiment
Independent project. No marker spoofing, DLL patching, Python, or JXL.

## Installation (Windows x64)
Close CorelDRAW. Run INSTALL.bat. Installer checks existing Git and Rust, installs missing Git via winget and Rust via official rustup, refreshes PATH in the current process and verifies the x64 MSVC toolchain. Existing Visual Studio C++ desktop build tools and Windows SDK are required. If winget is unavailable and Git is missing, install Git manually. Rust installation does not change your default existing toolchain or global PATH. Choose installed Corel SDK. Installer fetches a pinned TraceDraw revision and builds the engine locally; Internet and substantial disk space are required. No binary bundled. If build fails, no new add-on is deployed. Existing add-on is backed up on successful deployment.

## Use
Open CorelDRAW, select Open newer CDR in the Docker. It parses the original with TraceDraw, writes an actual target-major CDR via TraceDraw writer, validates that the generated file can be read by TraceDraw, then invokes OpenDocument in current Corel instance. It uses a private temporary directory, deletes it after opening, and never writes to original. Use Save As to a DIFFERENT path. It does not preserve v27 on saving edits from v24. If the parser reports skipped objects, the engine refuses the conversion. Other warnings require confirmation. An empty result is flagged, not declared successful. Log: %LOCALAPPDATA%\CDRnBRIDGE\bridge-v07.log.

## Limitations
Source-only prototype; no Windows, Rust, or Corel build/run test in author environment. Full fidelity and multi-page retention not verified. No transparent Ctrl+O interception or direct SDK object mapper. Temporary CDR is required for this implementation. Some effects/text may change, even if zero objects are reported skipped. File name in tab depends on Corel. Temporary cleanup may fail if Corel locks the file. Do not overwrite original. TraceDraw writer supports 7–27; future versions are not guaranteed. Engine may be built for all selected installed SDKs using cached Cargo build. Third-party source and dependency download is required.

## Upstream
https://github.com/tracedraw/tracedraw/tree/e0b22bb2a0d59390b594473e471eb478549b4cf8
MIT OR Apache-2.0. Installer includes upstream license files in built engine directory. The wrapper uses public open/open_bytes and document_to_cdr_version APIs. No upstream source is bundled. Existing native plugin infrastructure reused from CDRnBRIDGE 0.6.0.
