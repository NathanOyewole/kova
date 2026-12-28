#include <algorithm>
#include <cctype>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>
#include <sys/statvfs.h>
#include <sys/wait.h>
#include <thread>

namespace fs = std::filesystem;

struct CpuTimes {
  long long user = 0, nice = 0, system = 0, idle = 0, iowait = 0, irq = 0,
            softirq = 0;
  long long total() const {
    return user + nice + system + idle + iowait + irq + softirq;
  }
  long long active() const { return total() - idle - iowait; }
};

struct NetBytes {
  unsigned long long rx = 0, tx = 0;
};

struct GitInfo {
  std::string state = "no-repository";
  std::string repo;
  std::string branch;
  int modified = 0;
  int ahead = 0;
  bool dirty = false;
};

struct HardwareProfile {
  std::string profile = "balanced";
  std::string reason = "default";
  std::string source = "auto";
  std::string compositor = "unknown";
  int battery = 0;
};

std::string readSmallFile(const std::string &path) {
  std::ifstream file(path);
  if (!file)
    return "";
  std::string value;
  std::getline(file, value);
  return value;
}

std::string trimCopy(std::string value) {
  const auto notSpace = [](unsigned char c) { return !std::isspace(c); };
  value.erase(value.begin(),
              std::find_if(value.begin(), value.end(), notSpace));
  value.erase(std::find_if(value.rbegin(), value.rend(), notSpace).base(),
              value.end());
  return value;
}

std::string lowerCopy(std::string value) {
  std::transform(value.begin(), value.end(), value.begin(),
                 [](unsigned char c) { return std::tolower(c); });
  return value;
}

std::string profileOverride() {
  const char *env = std::getenv("KOVA_PROFILE");
  std::string value = env ? trimCopy(env) : "";
  if (!value.empty())
    return value;
  const char *home = std::getenv("HOME");
  if (home && *home) {
    value = trimCopy(readSmallFile(std::string(home) + "/.config/kova/profile"));
    if (!value.empty())
      return value;
  }
  value = trimCopy(readSmallFile("/etc/kova/profile"));
  return value;
}

bool isVirtualMachine() {
  const std::string dmi =
      lowerCopy(readSmallFile("/sys/class/dmi/id/product_name") + " " +
                readSmallFile("/sys/class/dmi/id/sys_vendor") + " " +
                readSmallFile("/sys/class/dmi/id/board_vendor"));
  for (const char *needle :
       {"virtualbox", "innotek", "qemu", "kvm", "vmware", "virtual machine",
        "hyper-v", "microsoft corporation", "bochs", "xen"}) {
    if (dmi.find(needle) != std::string::npos)
      return true;
  }
  return false;
}

int readBattery() {
  std::error_code ec;
  for (const auto &entry :
       fs::directory_iterator("/sys/class/power_supply", ec)) {
    const std::string name = entry.path().filename().string();
    if (name.rfind("BAT", 0) != 0)
      continue;
    const std::string cap = trimCopy(readSmallFile(entry.path() / "capacity"));
    try {
      if (!cap.empty())
        return std::stoi(cap);
    } catch (...) {
    }
  }
  return 0;
}

HardwareProfile detectProfile(double memTotalGb) {
  HardwareProfile out;
  if (std::getenv("HYPRLAND_INSTANCE_SIGNATURE"))
    out.compositor = "hyprland";
  else if (std::getenv("NIRI_SOCKET"))
    out.compositor = "niri";
  out.battery = readBattery();

  const std::string override = profileOverride();
  if (override == "eco" || override == "balanced" ||
      override == "performance") {
    out.profile = override;
    out.source = "override";
    out.reason = "configured profile";
    return out;
  }

  const long long memMiB = static_cast<long long>(memTotalGb * 1024.0);
  const int threads = std::max(1u, std::thread::hardware_concurrency());
  const bool vm = isVirtualMachine();

  if (memMiB <= 4096 || threads <= 2) {
    out.profile = "eco";
    out.reason = "low memory/cpu";
  } else if (memMiB >= 15360 && threads >= 8 && !vm) {
    out.profile = "performance";
    out.reason = "high-end hardware";
  } else if (vm) {
    out.profile = "balanced";
    out.reason = "virtual machine";
  } else {
    out.profile = "balanced";
    out.reason = "standard hardware";
  }
  return out;
}

std::string jsonEscape(const std::string &value) {
  std::string out;
  for (char c : value) {
    if (c == '"' || c == '\\')
      out.push_back('\\');
    if (c == '\n' || c == '\r')
      continue;
    out.push_back(c);
  }
  return out;
}

CpuTimes readCpu() {
  std::ifstream file("/proc/stat");
  std::string label;
  CpuTimes t;
  file >> label >> t.user >> t.nice >> t.system >> t.idle >> t.iowait >>
      t.irq >> t.softirq;
  return t;
}

int readCpuTemp() {
  std::ifstream file("/sys/class/thermal/thermal_zone0/temp");
  long milliC = 0;
  if (file >> milliC)
    return static_cast<int>(milliC / 1000);
  return -1; // No readable sensor on virtual kernels like WSL2
}

void readMem(double &usedGb, double &totalGb) {
  std::ifstream file("/proc/meminfo");
  std::string key, unit;
  long long val = 0, memTotal = 0, memAvail = 0;
  while (file >> key >> val >> unit) {
    if (key == "MemTotal:")
      memTotal = val;
    else if (key == "MemAvailable:")
      memAvail = val;
  }
  totalGb = memTotal / (1024.0 * 1024.0);
  usedGb = (memTotal - memAvail) / (1024.0 * 1024.0);
}

void readDisk(double &usedGb, double &totalGb) {
  struct statvfs stat;
  if (statvfs("/", &stat) == 0) {
    double total = (double)stat.f_blocks * stat.f_frsize;
    double avail = (double)stat.f_bavail * stat.f_frsize;
    totalGb = total / (1024.0 * 1024.0 * 1024.0);
    usedGb = (total - avail) / (1024.0 * 1024.0 * 1024.0);
  }
}

NetBytes readNet() {
  std::ifstream file("/proc/net/dev");
  std::string line;
  NetBytes total;
  std::getline(file, line); // skip headers
  std::getline(file, line);

  while (std::getline(file, line)) {
    auto colon = line.find(':');
    if (colon == std::string::npos)
      continue;
    std::string iface = line.substr(0, colon);
    if (iface.find("lo") != std::string::npos)
      continue; // skip loopback

    std::istringstream iss(line.substr(colon + 1));
    unsigned long long rxBytes, rxPkts, rxErr, rxDrop, rxFifo, rxFrame, rxComp,
        rxMulti, txBytes;
    if (iss >> rxBytes >> rxPkts >> rxErr >> rxDrop >> rxFifo >> rxFrame >>
        rxComp >> rxMulti >> txBytes) {
      total.rx += rxBytes;
      total.tx += txBytes;
    }
  }
  return total;
}

std::string formatSpeed(unsigned long long bytesPerSec) {
  char buf[32];
  if (bytesPerSec >= 1024 * 1024) {
    std::snprintf(buf, sizeof(buf), "%.1fMB/s",
                  bytesPerSec / (1024.0 * 1024.0));
  } else {
    std::snprintf(buf, sizeof(buf), "%lluKB/s", bytesPerSec / 1024);
  }
  return std::string(buf);
}

std::string readUptime() {
  std::ifstream file("/proc/uptime");
  double upSec = 0;
  file >> upSec;
  int totalMin = static_cast<int>(upSec) / 60;
  char buf[32];
  std::snprintf(buf, sizeof(buf), "%02dD %02dH %02dM", totalMin / 1440,
                (totalMin / 60) % 24, totalMin % 60);
  return std::string(buf);
}

std::string shellQuote(const std::string &value) {
  std::string quoted = "'";
  for (char c : value) {
    if (c == '\'')
      quoted += "'\\''";
    else
      quoted.push_back(c);
  }
  quoted.push_back('\'');
  return quoted;
}

GitInfo readGit(const std::string &repoPath) {
  GitInfo info;
  std::error_code ec;
  const fs::path absPath = fs::weakly_canonical(repoPath, ec);
  if (ec || !fs::exists(absPath / ".git", ec))
    return info;

  const std::string cmd = "git -C " + shellQuote(absPath.string()) +
                          " status --porcelain -b 2>/dev/null";
  FILE *pipe = popen(cmd.c_str(), "r");
  if (!pipe) {
    info.state = "error";
    return info;
  }

  GitInfo parsed;
  const std::string repoName = absPath.filename().string();
  parsed.repo = repoName.empty() ? absPath.string() : repoName;

  char line[1024];
  bool firstLine = true;
  while (fgets(line, sizeof(line), pipe)) {
    std::string s(line);
    while (!s.empty() && (s.back() == '\n' || s.back() == '\r'))
      s.pop_back();
    if (firstLine) {
      firstLine = false;
      // Parse "## main...origin/main [ahead 1]".
      if (s.rfind("## ", 0) == 0) {
        s = s.substr(3);
        const auto dots = s.find("...");
        if (dots != std::string::npos) {
          parsed.branch = s.substr(0, dots);
        } else {
          const auto bracket = s.find(" [");
          if (bracket != std::string::npos)
            s = s.substr(0, bracket);
          const std::string noCommits = "No commits yet on ";
          const std::string initial = "Initial commit on ";
          if (s.rfind(noCommits, 0) == 0)
            parsed.branch = s.substr(noCommits.size());
          else if (s.rfind(initial, 0) == 0)
            parsed.branch = s.substr(initial.size());
          else
            parsed.branch = s;
        }
      }
      const auto aheadPos = s.find("ahead ");
      if (aheadPos != std::string::npos) {
        try {
          parsed.ahead = std::stoi(s.substr(aheadPos + 6));
        } catch (...) {
          parsed.ahead = 0;
        }
      }
    } else if (!s.empty()) {
      parsed.modified++;
      parsed.dirty = true;
    }
  }
  const int status = pclose(pipe);
  if (status == -1 || !WIFEXITED(status)) {
    info.state = "error";
    return info;
  }
  const int code = WEXITSTATUS(status);
  if (code == 127) {
    info.state = "unavailable";
    return info;
  }
  if (code != 0) {
    info.state = "error";
    return info;
  }
  if (parsed.branch.empty())
    parsed.branch = "detached";
  parsed.state = "ready";
  return parsed;
}

int main(int argc, char *argv[]) {
  std::string watchPath = (argc > 1) ? argv[1] : ".";
  CpuTimes prevCpu = readCpu();
  NetBytes prevNet = readNet();
  double startMemUsed = 0, startMemTotal = 0;
  readMem(startMemUsed, startMemTotal);
  HardwareProfile profile = detectProfile(startMemTotal);
  const int pollSeconds = profile.profile == "eco" ? 2 : 1;

  while (true) {
    std::this_thread::sleep_for(std::chrono::seconds(pollSeconds));

    CpuTimes currCpu = readCpu();
    long long totalDiff = currCpu.total() - prevCpu.total();
    long long activeDiff = currCpu.active() - prevCpu.active();
    int cpuPct =
        totalDiff > 0 ? static_cast<int>((100.0 * activeDiff) / totalDiff) : 0;
    prevCpu = currCpu;

    NetBytes currNet = readNet();
    std::string netDown =
        formatSpeed(currNet.rx >= prevNet.rx ? currNet.rx - prevNet.rx : 0);
    std::string netUp =
        formatSpeed(currNet.tx >= prevNet.tx ? currNet.tx - prevNet.tx : 0);
    prevNet = currNet;

    double memUsed = 0, memTotal = 0, diskUsed = 0, diskTotal = 0;
    readMem(memUsed, memTotal);
    readDisk(diskUsed, diskTotal);
    GitInfo git = readGit(watchPath);

    std::cout << std::fixed << std::setprecision(1) << "{\"cpu\":" << cpuPct
              << ",\"cpuTemp\":" << readCpuTemp() << ",\"memUsed\":" << memUsed
              << ",\"memTotal\":" << memTotal << ",\"diskUsed\":" << diskUsed
              << ",\"diskTotal\":" << diskTotal << ",\"netDown\":\"" << netDown
              << "\""
              << ",\"netUp\":\"" << netUp << "\""
              << ",\"uptime\":\"" << readUptime() << "\""
              << ",\"gitState\":\"" << git.state << "\""
              << ",\"gitRepo\":\"" << jsonEscape(git.repo) << "\""
              << ",\"gitBranch\":\"" << jsonEscape(git.branch) << "\""
              << ",\"gitModified\":" << git.modified
              << ",\"gitAhead\":" << git.ahead
              << ",\"gitDirty\":" << (git.dirty ? "true" : "false")
              << ",\"profile\":\"" << profile.profile << "\""
              << ",\"profileReason\":\"" << jsonEscape(profile.reason) << "\""
              << ",\"profileSource\":\"" << profile.source << "\""
              << ",\"compositor\":\"" << profile.compositor << "\""
              << ",\"battery\":" << profile.battery << "}"
              << std::endl;
  }
  return 0;
}
