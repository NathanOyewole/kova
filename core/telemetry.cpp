#include <chrono>
#include <cstdio>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>
#include <sys/statvfs.h>
#include <thread>

struct CpuTimes {
  long long user = 0, nice = 0, system = 0, idle = 0, iowait = 0, irq = 0,
            softirq = 0;
  long long total() const {
    return user + nice + system + idle + iowait + irq + softirq;
  }
  long long active() const { return total() - idle - iowait; }
};

CpuTimes readCpu() {
  std::ifstream file("/proc/stat");
  std::string label;
  CpuTimes t;
  if (file >> label >> t.user >> t.nice >> t.system >> t.idle >> t.iowait >>
      t.irq >> t.softirq) {
    return t;
  }
  return t;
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

std::string readUptime() {
  std::ifstream file("/proc/uptime");
  double upSec = 0;
  file >> upSec;
  int totalMin = static_cast<int>(upSec) / 60;
  int days = totalMin / (60 * 24);
  int hours = (totalMin / 60) % 24;
  int mins = totalMin % 60;

  char buf[32];
  std::snprintf(buf, sizeof(buf), "%02dD %02dH %02dM", days, hours, mins);
  return std::string(buf);
}

int main() {
  CpuTimes prev = readCpu();

  while (true) {
    std::this_thread::sleep_for(std::chrono::seconds(1));

    CpuTimes curr = readCpu();
    long long totalDiff = curr.total() - prev.total();
    long long activeDiff = curr.active() - prev.active();
    int cpuPct =
        totalDiff > 0 ? static_cast<int>((100.0 * activeDiff) / totalDiff) : 0;
    prev = curr;

    double memUsed = 0, memTotal = 0;
    double diskUsed = 0, diskTotal = 0;
    readMem(memUsed, memTotal);
    readDisk(diskUsed, diskTotal);
    std::string uptime = readUptime();

    std::cout << std::fixed << std::setprecision(1) << "{\"cpu\":" << cpuPct
              << ",\"memUsed\":" << memUsed << ",\"memTotal\":" << memTotal
              << ",\"diskUsed\":" << diskUsed << ",\"diskTotal\":" << diskTotal
              << ",\"uptime\":\"" << uptime << "\"}" << std::endl;
  }
  return 0;
}
