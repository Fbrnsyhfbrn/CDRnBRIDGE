# Troubleshooting

- Missing Git/Cargo: rerun INSTALL.bat with internet access; if winget is unavailable install Git manually. Rustup downloads the stable x64 MSVC toolchain.
- Missing MSVC/SDK: install Desktop development with C++ and Windows SDK using Visual Studio Installer. Ensure the local Corel SDK files are present.
- Engine compile failure: retain Cargo output and the pinned revision from engine/build-engine.ps1.
- Add-on missing: restart CorelDRAW; inspect Window > Dockers and startup.log.
- CDR rejected: inspect logs/bridge-*.log. A TraceDraw warning or successful roundtrip is not proof that Corel accepts the result.
- Empty or inaccurate document: report as a failure, do not overwrite the original.
- Timeout: the engine currently has a five-minute runtime limit per conversion.
- Uninstall manually: close CorelDRAW, identify the installed Programs\Addons\CDRnBRIDGE folder, and remove only that add-on folder after backing it up. Previous deployments are backed up under %LOCALAPPDATA%\CDRnBRIDGE\backup-v*. Do not remove unrelated add-ons or SDK files.

- For installer failures, share the redacted `logs/install-*.log` and relevant native-build.log.
- For opening failures, copy the Docker session log including BEGIN through END. Logs are local and may contain sensitive details.
