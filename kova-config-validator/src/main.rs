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
    let mut monitor_had_name = true;
    let mut errors = Vec::new();
    for line in content.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') { continue }
        if trimmed == "general {" { continue }
        if trimmed == "}" { continue }
        if trimmed.starts_with("monitor=") {
            let np = trimmed["monitor=".len()..].trim();
            if np.is_empty() || np.starts_with(',') { errors.push(format!("invalid monitor= line (empty or leading comma): {}", line)); monitor_had_name = false; }
            continue
        }
        if trimmed.starts_with("bezier") {
            let parts: Vec<&str> = trimmed["bezier=".len()..].trim().split(',').map(|s| s.trim()).collect();
            if parts.len() != 5 {
                errors.push(format!("bezier requires name + 4 values (got {} parts): {}", parts.len(), line));
            } else {
                for (i, p) in parts[1..].iter().enumerate() {
                    let f: f64 = p.parse().unwrap_or(-1.0);
                    if f < 0.0 || f > 1.0 { errors.push(format!("bezier value {} must be 0-1: {}", i+1, p)) }
                }
            }
            continue
        }
    }
    if !monitor_had_name { errors.push("monitor= line has empty name (causes Lua parse error)".to_string()) }
    if errors.is_empty() { Ok(()) } else { Err(errors.join("\n")) }
}

fn validate_hyprland_lua(content: &str) -> Result<(), String> {
    let mut errors = Vec::new();
    let mut brace_depth: i32 = 0;
    let mut paren_depth: i32 = 0;
    let mut bracket_depth: i32 = 0;
    let mut in_string: Option<char> = None;
    let mut escaped = false;

    for (idx, line) in content.lines().enumerate() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with("--") {
            continue;
        }
        if trimmed.contains("hl.dsp.window.fullscreen") && trimmed.contains("mode = \"toggle\"") {
            errors.push(format!("invalid fullscreen mode \"toggle\" on line {}", idx + 1));
        }
        let mut chars = line.chars().peekable();
        let mut in_line_comment = false;
        while let Some(ch) = chars.next() {
            if in_line_comment {
                break;
            }
            if let Some(quote) = in_string {
                if escaped {
                    escaped = false;
                } else if ch == '\\' {
                    escaped = true;
                } else if ch == quote {
                    in_string = None;
                }
                continue;
            }
            match ch {
                '-' if chars.peek() == Some(&'-') => {
                    in_line_comment = true;
                }
                '"' | '\'' => in_string = Some(ch),
                '{' => brace_depth += 1,
                '}' => brace_depth -= 1,
                '(' => paren_depth += 1,
                ')' => paren_depth -= 1,
                '[' => bracket_depth += 1,
                ']' => bracket_depth -= 1,
                _ => {}
            }
        }
    }
    if brace_depth != 0 {
        errors.push(format!("unbalanced braces in hyprland.lua (depth {})", brace_depth));
    }
    if paren_depth != 0 {
        errors.push(format!("unbalanced parentheses in hyprland.lua (depth {})", paren_depth));
    }
    if bracket_depth != 0 {
        errors.push(format!("unbalanced brackets in hyprland.lua (depth {})", bracket_depth));
    }
    if !content.contains("hl.monitor(") {
        errors.push("missing hl.monitor(...) definition".to_string());
    }
    if !content.contains("hl.config(") {
        errors.push("missing hl.config(...) block".to_string());
    }
    if !content.contains("hl.bind(") {
        errors.push("missing hl.bind(...) keybinds".to_string());
    }
    if errors.is_empty() { Ok(()) } else { Err(errors.join("\n")) }
}

fn validate_zsh_prompt(content: &str) -> Result<(), String> {
    let mut errors = Vec::new();
    if content.contains("PROMPT=") && (content.contains("$(command -v git") || content.contains("$(git ")) && !content.contains("git_branch()") {
        errors.push("detected inline PROMPT command substitution without git_branch() helper. Use git_branch() + setopt PROMPT_SUBST".to_string());
    }
    let qcount = count_unescaped_quotes(content);
    if qcount % 2 != 0 {
        errors.push(format!("unbalanced single quotes in PROMPT ({} quotes)", qcount));
    }
    let mut depth: i32 = 0;
    let mut i = 0;
    let bytes = content.as_bytes();
    while i < bytes.len() {
        if i + 2 < bytes.len() && bytes[i] == b'%' && bytes[i+1] == b'F' && bytes[i+2] == b'{' {
            depth += 1;
            i += 3;
        } else if bytes[i] == b'}' && i > 0 && bytes[i-1] != b'%' {
            if depth > 0 {
                depth -= 1;
            }
            i += 1;
        } else {
            i += 1;
        }
    }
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
        "hyprland" if cli.config.ends_with(".lua") => validate_hyprland_lua(&config),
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
