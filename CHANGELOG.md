# Changelog

## 0.7.2 — Diagnostics
- Added per-session logs, conversion IDs, stage timings, engine stdout/stderr, HRESULT and document validation details.
- Added Docker log viewer, refresh/copy/open-folder controls and OPEN-LOG.bat.
- Added installer transcript and timestamp/PID to native lifecycle logs.
- Preserved the v0.7.1 TraceDraw conversion engine and pinned revision. Windows regression testing pending.

## 0.7.1 — 2026-12-01
- Automated Git and Rust/Cargo bootstrap for Windows x64 MSVC.
- Preserves the independent TraceDraw engine introduced in 0.7.0.
- First developer-reported successful opening: v27 document on v26 host.
- Full fidelity and broader version compatibility remain unverified.

## 0.7.0
- Replaced marker-patching experiments with TraceDraw reader and version-aware writer.
- Added full-document opening through native VGCore integration and conversion reports.
- Uses a temporary CDR, preserving the original input.
