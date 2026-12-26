#include "cstdlib"
#include "vector"
#include <iostream>
#include <string>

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

void printHelp() {
  std::cout << LIME << BOLD << "KOVA // " << WHITE
            << "Engineered System & Package Interface" << RESET << "\n"
            << MUTED << "Usage: kova <operation> [targets]\n\n"
            << RESET << WHITE << BOLD
            << "Package Operations (Pacman / AUR Unified):\n"
            << RESET << "  " << LIME << "-S   <pkg>" << RESET
            << "   Install package (official repo -> yay AUR)\n"
            << "  " << LIME << "-Rns <pkg>" << RESET
            << "   Remove package, dependencies, and configs\n"
            << "  " << LIME << "-Ss  <term>" << RESET
            << "  Search official + AUR repositories\n"
            << "  " << LIME << "-Syu" << RESET
            << "         Full system upgrade + sync KOVA OS & C++ core\n"
            << "  " << LIME << "-Scc" << RESET
            << "         Prune package caches & reclaim 128GB SSD space\n\n"
            << WHITE << BOLD << "System & Shell Operations:\n"
            << RESET << "  " << LIME << "status" << RESET
            << "       Display live RAM, ZRAM, disk, and kernel telemetry\n"
            << "  " << LIME << "sync" << RESET
            << "         Pull latest KOVA dotfiles & recompile C++ binaries\n"
            << "  " << LIME << "drawer" << RESET
            << "       Toggle frosted glass command drawer\n"
            << "  " << LIME << "lock" << RESET
            << "         Engage Wayland session lockscreen\n";
}

std::string joinArgs(const std::vector<std::string> &args, size_t start) {
  std::string out;
  for (size_t i = start; i < args.size(); ++i) {
    if (i > start)
      out += " ";
    out += "\"" + args[i] + "\"";
  }
  return out;
}

bool hasYay() { return std::system("command -v yay >/dev/null 2>&1") == 0; }

void syncKovaCore(const std::string &repo) {
  step("Synchronizing KOVA repository...");
  std::string gitCheck = "test -d \"" + repo + "/.git\"";
  if (std::system(gitCheck.c_str()) != 0) {
    warn("no git checkout at " + repo +
         " — update KOVA with 'pacman -Syu' or clone the repo there");
    return;
  }
  std::string pullCmd = "git -C \"" + repo + "\" pull";
  if (std::system(pullCmd.c_str()) == 0) {
    step("Compiling native C++ telemetry & CLI engines...");
    std::string buildTel = "g++ -O2 -std=c++17 \"" + repo +
                           "/core/telemetry.cpp\" -o \"" + repo +
                           "/core/kova-telemetry\"";
    std::string buildCli = "g++ -O2 -std=c++17 \"" + repo +
                           "/core/kova.cpp\" -o \"" + repo + "/core/kova\"";
    if (std::system(buildTel.c_str()) == 0 &&
        std::system(buildCli.c_str()) == 0) {
      std::string installTel =
          "sudo install -Dm755 \"" + repo +
          "/core/kova-telemetry\" /usr/libexec/kova/kova-telemetry";
      std::string installCli = "sudo install -Dm755 \"" + repo +
                               "/core/kova\" /usr/local/bin/kova";
      std::system(installTel.c_str());
      std::system(installCli.c_str());
    }
  }
}

int main(int argc, char *argv[]) {
  if (argc < 2) {
    printHelp();
    return 0;
  }

  std::vector<std::string> args(argv, argv + argc);
  std::string op = args[1];
  const char *homeEnv = std::getenv("HOME");
  std::string home = homeEnv ? homeEnv : "/root";
  const char *repoEnv = std::getenv("KOVA_REPO");
  std::string repo = repoEnv ? repoEnv : home + "/kova";

  if (op == "-S") {
    if (args.size() < 3) {
      warn("no targets specified for -S");
      return 1;
    }
    std::string targets = joinArgs(args, 2);
    step("Resolving targets via KOVA unified pipeline...");
    std::string cmd = hasYay() ? "yay -S --needed " + targets
                               : "sudo pacman -S --needed " + targets;
    return std::system(cmd.c_str());
  } else if (op == "-Rns" || op == "-R") {
    if (args.size() < 3) {
      warn("no targets specified for removal");
      return 1;
    }
    std::string targets = joinArgs(args, 2);
    step("Purging packages and orphaned dependencies...");
    std::string cmd = "sudo pacman -Rns " + targets;
    return std::system(cmd.c_str());
  } else if (op == "-Ss") {
    if (args.size() < 3) {
      warn("no search query specified");
      return 1;
    }
    std::string query = joinArgs(args, 2);
    step("Querying repositories...");
    std::string cmd = hasYay() ? "yay -Ss " + query : "pacman -Ss " + query;
    return std::system(cmd.c_str());
  } else if (op == "-Syu") {
    step("Synchronizing Arch & AUR package databases...");
    std::string sysUp = hasYay() ? "yay -Syu" : "sudo pacman -Syu";
    std::system(sysUp.c_str());
    syncKovaCore(repo);
    step("KOVA system & packages are up to date.");
  } else if (op == "-Scc" || op == "clean") {
    step("Pruning old package caches for 128GB SSD efficiency...");
    std::system("command -v paccache >/dev/null 2>&1 && sudo paccache -rk1 || "
                "sudo pacman -Sc --noconfirm");
    step("Storage cleanup complete.");
  } else if (op == "sync") {
    syncKovaCore(repo);
    step("KOVA core synchronized.");
  } else if (op == "status") {
    std::cout << LIME << BOLD << "KOVA // SYSTEM TELEMETRY" << RESET << "\n";
    std::cout << MUTED << "──────────────────────────────────────────" << RESET
              << "\n";
    std::system("uname -sr | awk '{print \"KERNEL : \" $0}'");
    std::system("free -h | awk '/^Mem:/ {print \"MEMORY : \" $3 \" / \" $2}'");
    std::system("df -h / | awk 'NR==2 {print \"DISK   : \" $3 \" / \" $2 \" "
                "(\" $5 \")\"}'");
    std::system("command -v zramctl >/dev/null 2>&1 && zramctl --noheadings | "
                "awk '{print \"ZRAM   : \" $1 \" (\" $3 \" compressed -> \" $4 "
                "\")\"}' || echo 'ZRAM   : inactive'");
    std::cout << MUTED << "──────────────────────────────────────────" << RESET
              << "\n";
  } else if (op == "drawer") {
    std::system("qs ipc call kova toggleDrawer");
  } else if (op == "lock") {
    std::system("qs ipc call kova lock");
  } else {
    printHelp();
    return 1;
  }

  return 0;
}
