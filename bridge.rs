// Uses TraceDraw's independent CDR reader and version-aware writer.
use std::{env, fs, io::Write, path::PathBuf, process::ExitCode};
fn run() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<_> = env::args_os().collect();
    if args.len() != 4 { return Err("usage: cdrnbridge-engine INPUT OUTPUT TARGET_MAJOR".into()); }
    let input = PathBuf::from(&args[1]);
    let output = PathBuf::from(&args[2]);
    let version: u16 = args[3].to_str().ok_or("invalid version")?.parse()?;
    if !(7..=27).contains(&version) { return Err("writer supports versions 7 through 27".into()); }
    if output.exists() { return Err("output already exists; refusing overwrite".into()); }
    let (doc, report) = tracedraw_cdr::open(&input)?;
    eprintln!("Reader skipped objects: {}", report.skipped_objects);
    for warning in &report.warnings { eprintln!("Reader warning: {}", warning); }
    if report.skipped_objects > 0 { return Err("reader skipped objects; refusing incomplete conversion".into()); }
    let bytes = tracedraw_cdr::write::document_to_cdr_version(&doc, version);
    let (_, check) = tracedraw_cdr::open_bytes(&bytes, "Verification")?;
    if check.skipped_objects > 0 { return Err("writer output lost readable objects".into()); }
    for warning in &check.warnings { eprintln!("Roundtrip warning: {}", warning); }
    let mut file = fs::OpenOptions::new().write(true).create_new(true).open(&output)?;
    if let Err(e) = file.write_all(&bytes).and_then(|_| file.sync_all()) { drop(file); let _ = fs::remove_file(&output); return Err(e.into()); }
    println!("Written version {} ({} bytes). Reader roundtrip completed; fidelity not guaranteed.", version, bytes.len());
    Ok(())
}
fn main() -> ExitCode { match run() { Ok(()) => ExitCode::SUCCESS, Err(e) => { eprintln!("ERROR: {e}"); ExitCode::FAILURE } } }
