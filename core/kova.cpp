#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <string>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;

// KOVA 24-bit ANSI Design Tokens
const std::string LIME = "\033[38;2;163;230;53m";
const std::string WHITE = "\033[38;2;237;237;237m";
const std::string MUTED = "\033[38;2;133;133;141m";
const std::string WARN = "\033[38;2;245;158;11m";
const std::string BOLD = "\033[1m";
const std::string RESET = "\033[0m";

void step(const std::string &msg) {
  std::cout << LIME << BOLD << ":: " << RESET << WHITE << BOLD << msg << RESET
            << "\n";
}

void warn(const std::string &msg) {
  std::cout << WARN << BOLD << "warning: " << RESET << WHITE << msg << RESET
            << "\n";
}

void printDivider() {
  std::cout << MUTED << "──────────────────────────────────────────" << RESET
            << "\n";
}

bool isRoot() { return geteuid() == 0; }

bool hasCommand(const std::string &name) {
  const char *pathEnv = std::getenv("PATH");
  if (!pathEnv)
    return false;
  std::stringstream ss(pathEnv);
  std::string dir;
  while (std::getline(ss, dir, ':')) {
    if (dir.empty())
      dir = ".";
    std::error_code ec;
    const fs::path candidate = fs::path(dir) / name;
    if (fs::exists(candidate, ec) && access(candidate.c_str(), X_OK) == 0)
      return true;
  }
  return false;
}

int runCommand(const std::vector<std::string> &args) {
  if (args.empty())
    return 1;

  pid_t pid = fork();
  if (pid < 0) {
    std::perror("fork");
    return 1;
  }
  if (pid == 0) {
    std::vector<char *> argv;
    argv.reserve(args.size() + 1);
    for (const auto &arg : args)
      argv.push_back(const_cast<char *>(arg.c_str()));
    argv.push_back(nullptr);
    execvp(argv[0], argv.data());
    std::perror(argv[0]);
    _exit(127);
  }

  int status = 0;
  if (waitpid(pid, &status, 0) < 0) {
    std::perror("waitpid");
    return 1;
  }
  if (WIFEXITED(status))
    return WEXITSTATUS(status);
  if (WIFSIGNALED(status))
    return 128 + WTERMSIG(status);
  return 1;
}

std::vector<std::string> privileged(const std::vector<std::string> &cmd) {
  if (isRoot() || cmd.empty() || !hasCommand("sudo"))
    return cmd;
  std::vector<std::string> out;
  out.reserve(cmd.size() + 1);
  out.push_back("sudo");
  out.insert(out.end(), cmd.begin(), cmd.end());
  return out;
}

std::string readOsPrettyName() {
  std::ifstream file("/etc/os-release");
  std::string line;
  while (std::getline(file, line)) {
    const std::string key = "PRETTY_NAME=";
    if (line.rfind(key, 0) == 0) {
      std::string value = line.substr(key.size());
      if (value.size() >= 2 && value.front() == '"' && value.back() == '"')
        value = value.substr(1, value.size() - 2);
      return value;
    }
  }
  return "KOVA Linux";
}

std::string humanBytes(unsigned long long bytes) {
  static const char *units[] = {"B", "KiB", "MiB", "GiB", "TiB"};
  double value = static_cast<double>(bytes);
  size_t unit = 0;
  while (value >= 1024.0 && unit < 4) {
    value /= 1024.0;
    ++unit;
  }
  char buf[32];
  std::snprintf(buf, sizeof(buf), unit == 0 ? "%.0f %s" : "%.1f %s", value,
                units[unit]);
  return buf;
}

void printVersion() {
  std::cout << LIME << BOLD << "KOVA" << RESET << " CLI"
            << MUTED << " // " << RESET << readOsPrettyName() << "\n"
            << MUTED << "Native C++ system & package interface (rolling)"
            << RESET << "\n";
}

void printHelp() {
  std::cout << LIME << BOLD << "KOVA // " << WHITE
            << "Engineered System & Package Interface" << RESET << "\n"
            << MUTED << "Usage: kova <command> [args]\n\n"
            << RESET << WHITE << BOLD
            << "Package Operations (Pacman / AUR Unified):\n"
            << RESET
            << "  " << LIME << "install <pkg...>" << RESET
            << "   Install package (official repo -> yay AUR)\n"
            << "  " << LIME << "remove <pkg...>" << RESET
            << "    Remove package, dependencies, and configs\n"
            << "  " << LIME << "search <term>" << RESET
            << "      Search official + AUR repositories\n"
            << "  " << LIME << "update" << RESET
            << "             Full system upgrade + sync KOVA checkout\n"
            << "  " << LIME << "clean" << RESET
            << "              Prune package caches & reclaim disk space\n"
            << MUTED << "  Also accepts pacman-style flags: -S, -Rns, -Ss, "
            << "-Syu, -Scc\n\n"
            << RESET << WHITE << BOLD << "System & Shell Operations:\n"
            << RESET
            << "  " << LIME << "status" << RESET
            << "             Display live RAM, ZRAM, disk, kernel telemetry\n"
            << "  " << LIME << "doctor" << RESET
            << "             Check KOVA runtime, desktop, and package health\n"
            << "  " << LIME << "sync" << RESET
            << "               Pull & recompile KOVA from a git checkout\n"
            << "  " << LIME << "drawer" << RESET
            << "             Toggle the KOVA command drawer\n"
            << "  " << LIME << "lock" << RESET
            << "               Engage the KOVA session lockscreen\n"
            << "  " << LIME << "version" << RESET
            << "            Show KOVA CLI & distro version\n";
}

bool isExecutable(const std::string &path) {
  return access(path.c_str(), X_OK) == 0;
}

bool isReadable(const std::string &path) {
  return access(path.c_str(), R_OK) == 0;
}

void printCheck(const std::string &label, bool ok, const std::string &detail) {
  std::cout << (ok ? LIME : WARN) << BOLD << (ok ? "  ok  " : " warn ")
            << RESET << WHITE << label << RESET;
  if (!detail.empty())
    std::cout << MUTED << "  " << detail << RESET;
  std::cout << "\n";
}

void printDoctor() {
  std::cout << LIME << BOLD << "KOVA // SYSTEM CHECK" << RESET << "\n";
  printDivider();
  std::cout << WHITE << "DISTRO : " << RESET << readOsPrettyName() << "\n";
  printDivider();

  printCheck("package manager", hasCommand("pacman"),
             hasCommand("pacman") ? "pacman" : "pacman not found");
  printCheck("AUR helper", hasCommand("yay"),
             hasCommand("yay") ? "yay (optional)" : "yay not installed (optional)");
  printCheck("kova CLI", isExecutable("/usr/local/bin/kova"),
             "/usr/local/bin/kova");
  printCheck("telemetry core",
             isExecutable("/usr/libexec/kova/kova-telemetry"),
             "/usr/libexec/kova/kova-telemetry");
  printCheck("shell", isReadable("/usr/share/kova/shell/shell.qml"),
             "/usr/share/kova/shell");
  printCheck("Hyprland config",
             isReadable("/usr/share/kova/compositor/hyprland.conf"),
             "/usr/share/kova/compositor/hyprland.conf");
  printCheck("Niri config", isReadable("/usr/share/kova/compositor/niri.kdl"),
             "/usr/share/kova/compositor/niri.kdl");
  printCheck("ZRAM config", isReadable("/etc/systemd/zram-generator.conf"),
             "/etc/systemd/zram-generator.conf");

  const bool wayland = std::getenv("WAYLAND_DISPLAY") != nullptr ||
                       std::getenv("HYPRLAND_INSTANCE_SIGNATURE") != nullptr;
  printCheck("Wayland session", wayland,
             wayland ? "active" : "not running (expected over SSH/TTY)");
  printCheck("quickshell", hasCommand("qs"),
             hasCommand("qs") ? "qs" : "qs not found");
  printCheck("compositor", hasCommand("Hyprland") || hasCommand("niri"),
             hasCommand("Hyprland") ? "Hyprland"
                                    : (hasCommand("niri") ? "niri" : "missing"));
  printCheck("terminal", hasCommand("kitty"),
             hasCommand("kitty") ? "kitty" : "kitty not found");
  printDivider();
}

std::vector<std::string> packageRunner() {
  if (hasCommand("yay") && !isRoot())
    return {"yay"};
  return {"pacman"};
}

bool syncKovaCore(const std::string &repo) {
  const fs::path repoPath(repo);
  if (!fs::exists(repoPath / ".git")) {
    warn("no git checkout at " + repo +
         " — update KOVA with 'pacman -Syu' or clone the repo there");
    return false;
  }

  step("Synchronizing KOVA repository...");
  if (runCommand({"git", "-C", repo, "pull"}) != 0) {
    warn("git pull failed");
    return false;
  }

  if (!hasCommand("g++")) {
    warn("g++ not installed; install base-devel to rebuild KOVA from source");
    return false;
  }

  step("Compiling native C++ telemetry & CLI engines...");
  const fs::path core = repoPath / "core";
  if (runCommand({"g++", "-O2", "-std=c++17",
                  (core / "telemetry.cpp").string(), "-o",
                  (core / "kova-telemetry").string()}) != 0 ||
      runCommand({"g++", "-O2", "-std=c++17", (core / "kova.cpp").string(),
                  "-o", (core / "kova").string()}) != 0) {
    warn("compilation failed");
    return false;
  }

  int rc = runCommand(
      privileged({"install", "-Dm755", (core / "kova-telemetry").string(),
                  "/usr/libexec/kova/kova-telemetry"}));
  rc |= runCommand(privileged({"install", "-Dm755",
                               (core / "kova").string(),
                               "/usr/local/bin/kova"}));
  if (rc != 0) {
    warn("could not install compiled binaries");
    return false;
  }
  return true;
}

void printStatus() {
  std::cout << LIME << BOLD << "KOVA // SYSTEM TELEMETRY" << RESET << "\n";
  printDivider();
  std::cout << WHITE << "DISTRO : " << RESET << readOsPrettyName() << "\n";

  struct utsname uts {};
  if (uname(&uts) == 0)
    std::cout << WHITE << "KERNEL : " << RESET << uts.release << "\n";

  std::ifstream meminfo("/proc/meminfo");
  std::string key, unit;
  unsigned long long value = 0, memTotal = 0, memAvail = 0;
  while (meminfo >> key >> value >> unit) {
    if (key == "MemTotal:")
      memTotal = value;
    else if (key == "MemAvailable:")
      memAvail = value;
  }
  if (memTotal > 0) {
    const unsigned long long used = memTotal - memAvail;
    std::cout << WHITE << "MEMORY : " << RESET << humanBytes(used * 1024)
              << " / " << humanBytes(memTotal * 1024) << "\n";
  }

  struct statvfs st {};
  if (statvfs("/", &st) == 0) {
    const unsigned long long total =
        static_cast<unsigned long long>(st.f_blocks) * st.f_frsize;
    const unsigned long long avail =
        static_cast<unsigned long long>(st.f_bavail) * st.f_frsize;
    std::cout << WHITE << "DISK   : " << RESET
              << humanBytes(total - avail) << " / " << humanBytes(total)
              << "\n";
  }

  std::ifstream zramStat("/sys/block/zram0/mm_stat");
  unsigned long long orig = 0, compr = 0;
  if (zramStat >> orig >> compr && orig > 0) {
    std::cout << WHITE << "ZRAM   : " << RESET << "/dev/zram0 ("
              << humanBytes(compr) << " compressed / " << humanBytes(orig)
              << " data)\n";
  } else {
    std::cout << WHITE << "ZRAM   : " << RESET << "inactive\n";
  }

  std::ifstream tempFile("/sys/class/thermal/thermal_zone0/temp");
  long milliC = 0;
  if (tempFile >> milliC && milliC > 0)
    std::cout << WHITE << "CPU    : " << RESET << (milliC / 1000) << "°C\n";

  std::ifstream uptimeFile("/proc/uptime");
  double upSec = 0;
  if (uptimeFile >> upSec) {
    const int totalMin = static_cast<int>(upSec) / 60;
    char buf[32];
    std::snprintf(buf, sizeof(buf), "%02dD %02dH %02dM", totalMin / 1440,
                  (totalMin / 60) % 24, totalMin % 60);
    std::cout << WHITE << "UPTIME : " << RESET << buf << "\n";
  }

  printDivider();
}

int main(int argc, char *argv[]) {
  if (argc < 2) {
    printHelp();
    return 0;
  }

  const std::vector<std::string> args(argv, argv + argc);
  std::string op = args[1];

  if (op == "help" || op == "--help" || op == "-h") {
    printHelp();
    return 0;
  }
  if (op == "version" || op == "--version" || op == "-V") {
    printVersion();
    return 0;
  }

  // Human-friendly aliases for pacman-style operations.
  if (op == "install")
    op = "-S";
  else if (op == "remove")
    op = "-Rns";
  else if (op == "search")
    op = "-Ss";
  else if (op == "update" || op == "upgrade")
    op = "-Syu";
  else if (op == "clean")
    op = "-Scc";

  const char *homeEnv = std::getenv("HOME");
  const std::string home = homeEnv ? homeEnv : "/root";
  const char *repoEnv = std::getenv("KOVA_REPO");
  const std::string repo = repoEnv ? repoEnv : home + "/kova";

  if (op == "-S") {
    if (args.size() < 3) {
      warn("no targets specified for install");
      return 1;
    }
    std::vector<std::string> cmd = packageRunner();
    const bool useYay = cmd[0] == "yay";
    if (!useYay && !isRoot() && !hasCommand("yay"))
      warn("yay not found — using pacman (AUR unavailable)");
    if (isRoot() && hasCommand("yay"))
      warn("running as root — AUR helper disabled, using pacman");
    cmd.insert(cmd.end(), {"-S", "--needed"});
    for (size_t i = 2; i < args.size(); ++i)
      cmd.push_back(args[i]);
    if (!useYay)
      cmd = privileged(cmd);
    step("Resolving targets via KOVA package pipeline...");
    return runCommand(cmd);
  }

  if (op == "-Rns" || op == "-R") {
    if (args.size() < 3) {
      warn("no targets specified for removal");
      return 1;
    }
    std::vector<std::string> cmd = {"pacman", "-Rns"};
    for (size_t i = 2; i < args.size(); ++i)
      cmd.push_back(args[i]);
    step("Purging packages and orphaned dependencies...");
    return runCommand(privileged(cmd));
  }

  if (op == "-Ss") {
    if (args.size() < 3) {
      warn("no search query specified");
      return 1;
    }
    std::vector<std::string> cmd = packageRunner();
    cmd.push_back("-Ss");
    for (size_t i = 2; i < args.size(); ++i)
      cmd.push_back(args[i]);
    step("Querying repositories...");
    return runCommand(cmd);
  }

  if (op == "-Syu") {
    std::vector<std::string> cmd = packageRunner();
    const bool useYay = cmd[0] == "yay";
    cmd.push_back("-Syu");
    for (size_t i = 2; i < args.size(); ++i)
      cmd.push_back(args[i]);
    if (!useYay)
      cmd = privileged(cmd);
    step("Synchronizing system packages...");
    const int rc = runCommand(cmd);
    if (rc != 0) {
      warn("package upgrade returned an error");
      return rc;
    }
    if (fs::exists(fs::path(repo) / ".git"))
      syncKovaCore(repo);
    step("KOVA system is up to date.");
    return 0;
  }

  if (op == "-Scc" || op == "clean-cache") {
    step("Pruning old package caches...");
    int rc = 1;
    if (hasCommand("paccache")) {
      rc = runCommand(privileged({"paccache", "-rk1"}));
    } else {
      rc = runCommand(privileged({"pacman", "-Sc", "--noconfirm"}));
    }
    if (rc == 0)
      step("Storage cleanup complete.");
    return rc;
  }

  if (op == "sync") {
    return syncKovaCore(repo) ? 0 : 1;
  }

  if (op == "status") {
    printStatus();
    return 0;
  }

  if (op == "doctor" || op == "check") {
    printDoctor();
    return 0;
  }

  if (op == "drawer") {
    if (!hasCommand("qs")) {
      warn("quickshell (qs) is not installed");
      return 1;
    }
    return runCommand({"qs", "ipc", "call", "kova", "toggleDrawer"});
  }

  if (op == "lock") {
    if (!hasCommand("qs")) {
      warn("quickshell (qs) is not installed");
      return 1;
    }
    return runCommand({"qs", "ipc", "call", "kova", "lock"});
  }

  printHelp();
  return 1;
}
