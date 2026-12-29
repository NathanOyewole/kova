use std::env;
use std::fs;

fn detect_vm() -> bool {
    // Check /proc/1/environ for virtualization hints.
    if let Ok(content) = fs::read_to_string("/proc/1/environ") {
        let value = content.to_lowercase();
        if value.contains("vmware") || value.contains("virtualbox")
            || value.contains("qemu") || value.contains("kvm")
        {
            return true;
        }
    }

    // Check DMI/SMBIOS tables. Different hypervisors populate different IDs.
    for path in [
        "/sys/class/dmi/id/product_name",
        "/sys/class/dmi/id/sys_vendor",
        "/sys/class/dmi/id/board_vendor",
        "/sys/class/dmi/id/vendor",
    ] {
        if let Ok(dmi) = fs::read_to_string(path) {
            let dmi_lower = dmi.to_lowercase();
            if dmi_lower.contains("virtual")
                || dmi_lower.contains("vmware")
                || dmi_lower.contains("virtualbox")
                || dmi_lower.contains("innotek")
                || dmi_lower.contains("qemu")
                || dmi_lower.contains("kvm")
                || dmi_lower.contains("bochs")
                || dmi_lower.contains("xen")
                || dmi_lower.contains("parallels")
                || dmi_lower.contains("hyper-v")
            {
                return true;
            }
        }
    }

    false
}

fn detect_gpu() -> String {
    // Check for GPU information
    let mut gpu_info = String::new();
    
    // Check /proc/cpuinfo for GPU mentions
    if let Ok(content) = fs::read_to_string("/proc/cpuinfo") {
        for line in content.lines() {
            if line.to_lowercase().contains("model name") || line.to_lowercase().contains("gpu") {
                gpu_info.push_str(line);
                gpu_info.push('\n');
            }
        }
    }
    
    // Check lspci if available
    if gpu_info.is_empty() {
        if let Ok(output) = std::process::Command::new("lspci")
            .output() 
        {
            gpu_info = String::from_utf8_lossy(&output.stdout).to_string();
        }
    }
    
    gpu_info
}

fn detect_ram_mb() -> u64 {
    // Read total memory from /proc/meminfo
    if let Ok(content) = fs::read_to_string("/proc/meminfo") {
        for line in content.lines() {
            if line.to_lowercase().starts_with("memtotal:") {
                if let Some((_, value)) = line.split_once(':') {
                    if let Some((num_str, _)) = value.trim().split_once(' ') {
                        if let Ok(kb) = num_str.trim().parse::<u64>() {
                            return kb / 1024; // Convert KB to MB
                        }
                    }
                }
            }
        }
    }
    512 // Default fallback
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let output_format = if args.len() > 1 { &args[1] } else { "env" };
    
    let is_vm = detect_vm();
    let gpu = detect_gpu();
    let ram_mb = detect_ram_mb();
    
    match output_format {
        "env" => {
            // Output environment variables for session startup
            println!("KOVA_SCAN_VM={}", if is_vm { 1 } else { 0 });
            println!("KOVA_SCAN_GPU={}", gpu);
            println!("KOVA_SCAN_RAM_MB={}", ram_mb);
            
            // Auto-apply VirtualBox software rendering defaults
            if is_vm {
                println!("# VirtualBox detected - enabling safe software rendering");
                println!("export LIBGL_ALWAYS_SOFTWARE=1");
                println!("export WLR_RENDERER_ALLOW_SOFTWARE=1");
                println!("export WLR_NO_HARDWARE_CURSORS=1");
                println!("export KOVA_ECO_MODE=1");
            }
        },
        "json" => {
            // Output JSON format for programmatic use
            let gpu_clean = gpu.lines().next().unwrap_or("").to_string();
            println!(
                "{{\"vm\": {}, \"gpu\": \"{}\", \"ram_mb\": {}}}",
                if is_vm { "true" } else { "false" },
                gpu_clean,
                ram_mb
            );
        },
        _ => {
        }
    }
}
