use clap::Parser;
use std::fs;
use std::process::exit;

#[derive(Parser)]
#[command(name = "kova-validate-config")]
#[command(about = "Validate KOVA Linux config files for syntax errors")]
struct Cli {
    #[arg(short, long)]
    config: String,
    #[arg(short, long, default_value = "kova")]
    schema: String,
}

fn count_unescaped_quotes(s: &str) -> usize {
    let mut count = 0u32;
    let mut escaped = false;
    for ch in s.chars() {
        if escaped { escaped = false } else if ch == '\\' { escaped = true } else if ch == '\'' { count += 1 }
    }
    if escaped { count += 1 }
    count as usize
}

fn validate_hyprland(content: &str) -> Result<(), String> {
    let mut has_monitor = false;
    let mut monitor_had_name = false;
    let mut errors = Vec::new();
    for line in content.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') { continue }
        if trimmed == "general {" { continue }
        if trimmed == "}" { continue }
        if trimmed.starts_with("monitor=") {
            has_monitor = true;
            let np = trimmed["monitor=".len()..].trim();
            if np.is_empty() || np.starts_with(',') { errors.push(format!("invalid monitor= line: {}", line)) }
            else { monitor_had_name = true }
            continue
        }
        if trimmed.starts_with("bezier") {
            let parts: Vec<&str> = trimmed["bezier=".len()..].trim().split(',').map(|s| s.trim()).collect();
            if parts.len() != 4 { errors.push(format!("bezier requires 4 values, got {}: {}", parts.len(), line)) }
            else {
                for (i, p) in parts.iter().enumerate() {
                    let f: f64 = p.parse().unwrap_or(-1.0);
                    if f < 0.0 || f > 1.0 { errors.push(format!("bezier value {} must be 0-1: {}", i+1, p)) }
                }
            }
            continue
        }
    }
    if !has_monitor { errors.push("missing required monitor= line in hyprland.conf".to_string()) }
    if !monitor_had_name { errors.push("monitor= line has empty name (causes Lua parse error)".to_string()) }
    if errors.is_empty() { Ok(()) } else { Err(errors.join("\n")) }
}

fn validate_zsh_prompt(content: &str) -> Result<(), String> {
    let mut errors = Vec::new();
    // Detect inline PROMPT command substitution without git_branch()
    if content.contains("PROMPT=") && (content.contains("$(command -v git") || content.contains("$(git ")) && !content.contains("git_branch()") {
        errors.push("detected inline PROMPT command substitution without git_branch() helper. Use git_branch() + setopt PROMPT_SUBST".to_string());
    }
    // Check unbalanced single quotes
    let qcount = count_unescaped_quotes(content);
    if qcount % 2 != 0 {
        errors.push(format!("unbalanced single quotes in PROMPT ({} quotes)", qcount));
    }
    // Check %F{...} brace depth - only count %F{ openings and their matching } closings
    let mut depth: i32 = 0;
    let mut i = 0;
    let bytes = content.as_bytes();
    while i < bytes.len() {
        // Look for %F{ pattern
        if i + 2 < bytes.len() && bytes[i] == b'%' && bytes[i+1] == b'F' && bytes[i+2] == b'{' {
            depth += 1;
            i += 3;
        } else if bytes[i] == b'}' && i > 0 && bytes[i-1] != b'%' {
            // A closing brace that's not part of %F{}
            // Only count it if we have open %F{} to close
            if depth > 0 {
                depth -= 1;
            }
            i += 1;
        } else {
            i += 1;
        }
    }
    // After scanning, depth should not be negative (we already handle that above)
    // But if depth > 0, we have unclosed %F{...} 
    if depth > 0 {
        errors.push(format!("unclosed %F{{...}} sequences: {} open braces remaining", depth));
    }
    if errors.is_empty() { Ok(()) } else { Err(errors.join("\n")) }
}

fn validate_kova(content: &str) -> Result<(), String> {
    let mut errors = Vec::new(); let mut has_timeout = false;
    for line in content.lines() {
        let t = line.trim(); if t.is_empty() || t.starts_with('#') { continue }
        if t == "timeout = 5" || t == "timeout = 10" { has_timeout = true }
        if !t.contains('=') && !t.starts_with('{') { errors.push(format!("invalid format: {}", line)) }
    }
    if !has_timeout { errors.push("missing 'timeout = 5' or 'timeout = 10'".to_string()) }
    if errors.is_empty() { Ok(()) } else { Err(errors.join("\n")) }
}

fn main() {
    let cli = Cli::parse();
    let config = match fs::read_to_string(&cli.config) {
        Ok(c) => c,
        Err(e) => { eprintln!("Error: {}", e); exit(1) }
    };
    let result = match cli.schema.as_str() {
        "hyprland" => validate_hyprland(&config),
        "zsh" => validate_zsh_prompt(&config),
        "kova" => validate_kova(&config),
        _ => Err(format!("unknown schema: {}", cli.schema)),
    };
    match result {
        Ok(()) => { println!("passed ({})", cli.schema); exit(0) }
        Err(e) => { eprintln!("FAILED ({}):", cli.schema); eprintln!("{}", e); exit(1) }
    }
}
