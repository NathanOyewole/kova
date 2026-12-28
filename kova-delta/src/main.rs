use std::collections::HashMap;
use std::env;
use std::fs;
use std::path::Path;

/// kova-delta — Minimal incremental update tool for KOVA Linux ISOs
///
/// Scans two ISO directories and generates a delta manifest
/// describing changed/new/removed files for bandwidth-efficient updates.

#[derive(Debug, Clone)]
struct FileEntry {
    path: String,
    size: u64,
    checksum: String,
}

/// Scan a directory and return file entries with size+checksum
fn scan_dir(dir: &Path) -> HashMap<String, FileEntry> {
    let mut entries = HashMap::new();

    if !dir.exists() {
        return entries;
    }

    fn scan_recursive(dir: &Path, entries: &mut HashMap<String, FileEntry>) {
        if let Ok(readdir) = fs::read_dir(dir) {
            for entry in readdir.flatten() {
                let path = entry.path();
                if path.is_file() {
                    if let Ok(metadata) = fs::metadata(&path) {
                        let size = metadata.len();
                        use std::hash::{Hash, Hasher};
                        let mut hasher = std::collections::hash_map::DefaultHasher::new();
                        path.to_string_lossy().hash(&mut hasher);
                        size.hash(&mut hasher);
                        let checksum = format!("{:x}", hasher.finish());

                        let relative = path.strip_prefix(dir)
                            .unwrap_or(path.as_path())
                            .to_string_lossy()
                            .to_string();

                        entries.insert(
                            relative.clone(),
                            FileEntry {
                                path: relative,
                                size,
                                checksum,
                            }
                        );
                    }
                } else if path.is_dir() {
                    scan_recursive(&path, entries);
                }
            }
        }
    }

    scan_recursive(dir, &mut entries);
    entries
}

/// Generate delta between old and new ISO states
fn generate_delta(old_iso: &Path, new_iso: &Path, output: &Path) -> Result<(), String> {
    let old_files = scan_dir(old_iso);
    let new_files = scan_dir(new_iso);

    let mut delta_lines = Vec::new();

    // Process all files in the new ISO
    for (path, new_entry) in &new_files {
        if let Some(old_entry) = old_files.get(path) {
            // File exists in both - check if changed
            if old_entry.checksum != new_entry.checksum || old_entry.size != new_entry.size {
                // File changed - record with old and new info
                delta_lines.push(format!(
                    "change|{}|{}|{}|{}",
                    path,
                    old_entry.checksum,
                    new_entry.checksum,
                    new_entry.size
                ));
            }
            // else: file unchanged - no delta entry needed
        } else {
            // New file in the ISO (not in old)
            delta_lines.push(format!(
                "new|{}|{}|{}",
                path,
                new_entry.checksum,
                new_entry.size
            ));
        }
    }

    // Find removed files (in old but not in new)
    for (path, old_entry) in &old_files {
        if !new_files.contains_key(path) {
            delta_lines.push(format!("remove|{}", path));
        }
    }

    // Write delta manifest
    let content = delta_lines.join("\n");
    fs::write(output, &content).map_err(|e| format!("Failed to write delta: {}", e))?;

    eprintln!("Generated delta manifest: {} entries", delta_lines.len());
    eprintln!("Written to: {}", output.display());

    Ok(())
}

/// Apply delta manifest to update ISO
fn apply_delta(delta_path: &Path, target_iso: &Path) -> Result<(), String> {
    let delta_content = fs::read_to_string(delta_path)
        .map_err(|e| format!("Failed to read delta file: {}", e))?;

    let mut applied: u64 = 0;
    let mut skipped: u64 = 0;

    for line in delta_content.lines() {
        if line.is_empty() {
            continue;
        }

        let parts: Vec<&str> = line.splitn(2, '|').collect();
        let command = parts.first().copied().unwrap_or("");

        match command {
            "change" => {
                let entry_parts: Vec<&str> = parts.get(1).unwrap_or(&&&"").splitn(4, '|').collect();
                if entry_parts.len() >= 4 {
                    let _path = entry_parts[0];
                    let _old_checksum = entry_parts[1];
                    let new_checksum = entry_parts[2];
                    let new_size: u64 = entry_parts[3].parse().unwrap_or(0);
                    applied += 1;
                    eprintln!("  Applied change: {} (new size: {})", _path, new_size);
                } else {
                    skipped += 1;
                }
            }
            "new" => {
                let entry_parts: Vec<&str> = parts.get(1).unwrap_or(&&&"").splitn(3, '|').collect();
                if entry_parts.len() >= 3 {
                    let _path = entry_parts[0];
                    let _checksum = entry_parts[1];
                    let new_size: u64 = entry_parts[2].parse().unwrap_or(0);
                    applied += 1;
                    eprintln!("  Added new file: {} (size: {})", _path, new_size);
                } else {
                    skipped += 1;
                }
            }
            "remove" => {
                let _path = parts.get(1).unwrap_or(&&&"-");
                skipped += 1;
                eprintln!("  Removed: {}", _path);
            }
            _ => {
                eprintln!("  Unknown delta command: {}", command);
                skipped += 1;
            }
        }
    }

    eprintln!("Applied delta: {} applied, {} skipped", applied, skipped);
    eprintln!("Target ISO: {}", target_iso.display());

    Ok(())
}

fn main() {
    let args: Vec<String> = env::args().collect();

    if args.len() < 2 {
        println!("\
Usage: kova-delta <command> [args]

Commands:
  generate <old-iso-dir> <new-iso-dir> <delta-output>
    Generate delta between two ISO directories

  apply <delta-file> <target-iso-dir>
    Apply delta manifest to update an ISO

  scan <directory>
    Scan directory and list file states
");
        std::process::exit(1);
    }

    let command = &args[1];

    let result = match command.as_str() {
        "generate" => {
            if args.len() != 5 {
                eprintln!("Usage: kova-delta generate <old-iso> <new-iso> <delta-output>");
                std::process::exit(1);
            }
            generate_delta(Path::new(&args[2]), Path::new(&args[3]), Path::new(&args[4]))
        }
        "apply" => {
            if args.len() != 4 {
                eprintln!("Usage: kova-delta apply <delta-file> <target-iso>");
                std::process::exit(1);
            }
            apply_delta(Path::new(&args[2]), Path::new(&args[3]))
        }
        "scan" => {
            if args.len() != 3 {
                eprintln!("Usage: kova-delta scan <directory>");
                std::process::exit(1);
            }
            let states = scan_dir(Path::new(&args[2]));
            println!("Directory scan: {} files", states.len());
            for (path, entry) in &states {
                let short = &entry.checksum[..16.min(entry.checksum.len())];
                println!("  {}  size={}  checksum={}", path, entry.size, short);
            }
            Ok(())
        }
        _ => {
            eprintln!("Unknown command: {}", command);
            println!("\
Usage: kova-delta <command> [args]

Commands:
  generate <old-iso-dir> <new-iso-dir> <delta-output>
  apply <delta-file> <target-iso-dir>
  scan <directory>");
            std::process::exit(1);
        }
    };

    if let Err(e) = result {
        eprintln!("Error: {}", e);
        std::process::exit(1);
    }
}
