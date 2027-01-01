#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <string>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#include <vector>

namespace fs = std::filesystem;

#ifndef KOVA_VERSION
#define KOVA_VERSION "dev"
#endif

// KOVA 24-bit ANSI Design Tokens
const std::string LIME = "\033[38;2;163;230;53m";
const std::string WHITE = "\033[38;2;237;237;237m";
const std::string MUTED = "\033[38;2;133;133;141m";
const std::string WARN = "\033[38;2;245;158;11m";
const std::string BOLD = "\033[1m";
const std::string RESET = "\033[0m";

const std::string DEFAULT_UPDATE_REPO = "NathanOyewole/kova";
const std::string KOVA_REPO_STABLE_URL =
    "https://nathanoyewole.github.io/kova/repo/stable/$arch";
const std::string KOVA_REPO_ROLLING_URL =
    "https://nathanoyewole.github.io/kova/repo/main/$arch";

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

std::string trim(const std::string &value) {
  size_t start = 0;
  while (start < value.size() &&
         std::isspace(static_cast<unsigned char>(value[start])))
    ++start;
  size_t end = value.size();
  while (end > start &&
         std::isspace(static_cast<unsigned char>(value[end - 1])))
    --end;
  return value.substr(start, end - start);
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

bool isExecutable(const std::string &path);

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

bool runCapture(const std::vector<std::string> &args, std::string &output) {
  if (args.empty())
    return false;

  int pipefd[2];
  if (pipe(pipefd) != 0) {
    std::perror("pipe");
    return false;
  }

  pid_t pid = fork();
  if (pid < 0) {
    std::perror("fork");
    close(pipefd[0]);
    close(pipefd[1]);
    return false;
  }
  if (pid == 0) {
    close(pipefd[0]);
    dup2(pipefd[1], STDOUT_FILENO);
    dup2(pipefd[1], STDERR_FILENO);
    close(pipefd[1]);
    std::vector<char *> argv;
    argv.reserve(args.size() + 1);
    for (const auto &arg : args)
      argv.push_back(const_cast<char *>(arg.c_str()));
    argv.push_back(nullptr);
    execvp(argv[0], argv.data());
    _exit(127);
  }

  close(pipefd[1]);
  output.clear();
  char buffer[4096];
  ssize_t count = 0;
  while ((count = read(pipefd[0], buffer, sizeof(buffer))) > 0)
    output.append(buffer, static_cast<size_t>(count));
  close(pipefd[0]);

  int status = 0;
  if (waitpid(pid, &status, 0) < 0)
    return false;
  return WIFEXITED(status) && WEXITSTATUS(status) == 0;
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

std::string readFile(const std::string &path) {
  std::ifstream file(path);
  if (!file)
    return "";
  std::ostringstream ss;
  ss << file.rdbuf();
  return ss.str();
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

std::string installRoot() {
  const char *env = std::getenv("KOVA_UPDATE_ROOT");
  if (!env || !*env)
    return "";
  std::string root = env;
  while (root.size() > 1 && root.back() == '/')
    root.pop_back();
  if (root == "/")
    return "";
  return root;
}

std::string rooted(const std::string &path) {
  const std::string root = installRoot();
  if (root.empty())
    return path;
  if (!path.empty() && path.front() == '/')
    return root + path;
  return root + "/" + path;
}

bool parseConfigValue(const std::string &path, const std::string &key,
                      std::string &out) {
  std::ifstream file(path);
  std::string line;
  while (std::getline(file, line)) {
    line = trim(line);
    if (line.empty() || line[0] == '#')
      continue;
    const size_t eq = line.find('=');
    if (eq == std::string::npos)
      continue;
    if (trim(line.substr(0, eq)) != key)
      continue;
    std::string value = trim(line.substr(eq + 1));
    if (value.size() >= 2 &&
        ((value.front() == '"' && value.back() == '"') ||
         (value.front() == '\'' && value.back() == '\'')))
      value = value.substr(1, value.size() - 2);
    out = value;
    return true;
  }
  return false;
}

std::string configValue(const std::string &key) {
  const char *home = std::getenv("HOME");
  if (home && *home) {
    std::string value;
    if (parseConfigValue(std::string(home) + "/.config/kova/update.conf", key,
                         value))
      return value;
  }
  std::string value;
  if (parseConfigValue(rooted("/etc/kova/update.conf"), key, value))
    return value;
  return "";
}

std::string userConfigPath(const std::string &name) {
  const char *home = std::getenv("HOME");
  if (!home || !*home)
    return "";
  return (fs::path(home) / ".config" / "kova" / name).string();
}

bool setUserConfigKey(const std::string &key, const std::string &value) {
  const std::string path = userConfigPath("update.conf");
  if (path.empty())
    return false;
  std::vector<std::string> lines;
  {
    std::ifstream in(path);
    std::string line;
    while (std::getline(in, line)) {
      const std::string trimmed = trim(line);
      if (trimmed.rfind(key + "=", 0) == 0)
        continue;
      lines.push_back(line);
    }
  }
  if (!value.empty())
    lines.push_back(key + "=" + value);
  std::error_code ec;
  fs::create_directories(fs::path(path).parent_path(), ec);
  std::ofstream out(path);
  if (!out)
    return false;
  for (const auto &line : lines)
    out << line << "\n";
  chmod(path.c_str(), 0600);
  return true;
}

enum class RepoChannelSwitch { NoConfig, AlreadySet, Updated, Custom, Failed };

bool kovaRepoPointsToRolling() {
  const std::string content = readFile(rooted("/etc/pacman.d/kova-repo.conf"));
  return content.find(KOVA_REPO_ROLLING_URL) != std::string::npos;
}

RepoChannelSwitch switchKovaRepoChannel(bool rolling) {
  const std::string path = rooted("/etc/pacman.d/kova-repo.conf");
  std::error_code ec;
  if (!fs::exists(path, ec))
    return RepoChannelSwitch::NoConfig;
  const std::string target =
      rolling ? KOVA_REPO_ROLLING_URL : KOVA_REPO_STABLE_URL;
  const std::string other =
      rolling ? KOVA_REPO_STABLE_URL : KOVA_REPO_ROLLING_URL;
  std::string content = readFile(path);
  if (content.find(target) != std::string::npos)
    return RepoChannelSwitch::AlreadySet;
  if (content.find(other) == std::string::npos)
    return RepoChannelSwitch::Custom;
  size_t pos = 0;
  while ((pos = content.find(other, pos)) != std::string::npos) {
    content.replace(pos, other.size(), target);
    pos += target.size();
  }
  std::string tmpl = "/tmp/kova-repo-conf-XXXXXX";
  std::vector<char> buf(tmpl.begin(), tmpl.end());
  buf.push_back('\0');
  const int fd = mkstemp(buf.data());
  if (fd < 0)
    return RepoChannelSwitch::Failed;
  const std::string tmpPath(buf.data());
  close(fd);
  {
    std::ofstream out(tmpPath);
    if (!out) {
      fs::remove(tmpPath, ec);
      return RepoChannelSwitch::Failed;
    }
    out << content;
  }
  chmod(tmpPath.c_str(), 0644);
  int rc = 0;
  if (!installRoot().empty()) {
    fs::copy_file(tmpPath, path, fs::copy_options::overwrite_existing, ec);
    rc = ec ? 1 : 0;
  } else {
    rc = runCommand(privileged({"install", "-m644", tmpPath, path}));
  }
  fs::remove(tmpPath, ec);
  return rc == 0 ? RepoChannelSwitch::Updated : RepoChannelSwitch::Failed;
}

std::string envOrEmpty(const char *name) {
  const char *value = std::getenv(name);
  return value ? value : "";
}

std::string urlEncode(const std::string &value) {
  static const char *hex = "0123456789ABCDEF";
  std::string out;
  for (unsigned char c : value) {
    if (std::isalnum(c) || c == '-' || c == '_' || c == '.' || c == '~') {
      out.push_back(static_cast<char>(c));
    } else {
      out.push_back('%');
      out.push_back(hex[c >> 4]);
      out.push_back(hex[c & 0x0F]);
    }
  }
  return out;
}

std::string installedKovaVersion() {
  const std::string fromFile =
      trim(readFile(rooted("/usr/share/kova/version")));
  if (!fromFile.empty())
    return fromFile;
  return KOVA_VERSION;
}

struct ProfileInfo {
  std::string profile = "balanced";
  std::string reason = "standard hardware";
  std::string source = "auto";
  long long memMiB = 0;
  int threads = 1;
  bool vm = false;
};

bool isValidProfile(const std::string &value) {
  return value == "eco" || value == "balanced" || value == "performance" ||
         value == "auto";
}

std::string profileOverride() {
  std::string value = trim(envOrEmpty("KOVA_PROFILE"));
  if (!value.empty())
    return value;
  const char *home = std::getenv("HOME");
  if (home && *home) {
    value = trim(readFile(std::string(home) + "/.config/kova/profile"));
    if (!value.empty())
      return value;
  }
  return trim(readFile(rooted("/etc/kova/profile")));
}

ProfileInfo detectProfile() {
  ProfileInfo info;
  std::ifstream meminfo("/proc/meminfo");
  std::string key, unit;
  long long value = 0;
  while (meminfo >> key >> value >> unit) {
    if (key == "MemTotal:") {
      info.memMiB = value / 1024;
      break;
    }
  }
  info.threads = static_cast<int>(std::max(1u, std::thread::hardware_concurrency()));
  std::string dmi = readFile("/sys/class/dmi/id/product_name") + " " +
                    readFile("/sys/class/dmi/id/sys_vendor") + " " +
                    readFile("/sys/class/dmi/id/board_vendor");
  std::transform(dmi.begin(), dmi.end(), dmi.begin(),
                 [](unsigned char c) { return std::tolower(c); });
  for (const char *needle :
       {"virtualbox", "innotek", "qemu", "kvm", "vmware", "virtual machine",
        "hyper-v", "microsoft corporation", "bochs", "xen"}) {
    if (dmi.find(needle) != std::string::npos) {
      info.vm = true;
      break;
    }
  }

  const std::string override = profileOverride();
  if (override == "eco" || override == "balanced" ||
      override == "performance") {
    info.profile = override;
    info.source = "override";
    info.reason = "configured profile";
    return info;
  }

  if (info.memMiB <= 4096 || info.threads <= 2) {
    info.profile = "eco";
    info.reason = "low memory/cpu";
  } else if (info.memMiB >= 15360 && info.threads >= 8 && !info.vm) {
    info.profile = "performance";
    info.reason = "high-end hardware";
  } else if (info.vm) {
    info.profile = "balanced";
    info.reason = "virtual machine";
  } else {
    info.profile = "balanced";
    info.reason = "standard hardware";
  }
  return info;
}

int setProfile(const std::string &value) {
  if (!isValidProfile(value)) {
    warn("unknown profile '" + value +
         "' (expected auto, eco, balanced, or performance)");
    return 1;
  }
  const char *home = std::getenv("HOME");
  if (!home || !*home) {
    warn("HOME is not set; cannot write user profile");
    return 1;
  }
  const fs::path path =
      fs::path(home) / ".config" / "kova" / "profile";
  std::error_code ec;
  if (value == "auto") {
    fs::remove(path, ec);
    step("Profile override cleared; hardware detection will be used.");
    return 0;
  }
  fs::create_directories(path.parent_path(), ec);
  std::ofstream out(path);
  if (!out) {
    warn("could not write " + path.string());
    return 1;
  }
  out << value << "\n";
  step("Profile set to " + value +
       ". Sign out and back in (or restart kova-telemetry) to apply it.");
  return 0;
}

int printChannel() {
  const std::string tag = trim(configValue("release_tag"));
  const std::string manifest = trim(configValue("manifest_url"));
  std::cout << LIME << BOLD << "KOVA // UPDATE CHANNEL" << RESET << "\n";
  printDivider();
  if (!manifest.empty()) {
    std::cout << WHITE << "CHANNEL : " << RESET << "custom manifest\n";
    std::cout << WHITE << "MANIFEST: " << RESET << manifest << "\n";
  } else if (tag.empty() || tag == "stable") {
    std::cout << WHITE << "CHANNEL : " << RESET << "stable (latest GitHub release)\n";
  } else {
    std::cout << WHITE << "CHANNEL : " << RESET << tag << "\n";
  }
  if (fs::exists(rooted("/etc/pacman.d/kova-repo.conf"))) {
    std::cout << WHITE << "PACKAGES: " << RESET
              << (kovaRepoPointsToRolling()
                      ? "rolling ([kova-repo] main)"
                      : "stable ([kova-repo] stable)")
              << "\n";
  }
  printDivider();
  std::cout << MUTED
            << "Set with: kova channel stable|main-latest" << RESET << "\n";
  return 0;
}

int setChannel(const std::string &channel) {
  std::string value;
  if (channel == "stable" || channel == "release") {
    value = "";
  } else if (channel == "main-latest" || channel == "main") {
    value = "main-latest";
  } else {
    warn("unknown channel '" + channel +
         "' (expected stable or main-latest)");
    return 1;
  }
  if (!setUserConfigKey("release_tag", value)) {
    warn("could not write user update configuration");
    return 1;
  }
  const bool rolling = !value.empty();
  const RepoChannelSwitch repoSwitch = switchKovaRepoChannel(rolling);
  if (repoSwitch == RepoChannelSwitch::Updated) {
    step(rolling ? "[kova-repo] switched to the rolling main package repository."
                 : "[kova-repo] switched to the stable package repository.");
  } else if (repoSwitch == RepoChannelSwitch::Custom) {
    warn("custom [kova-repo] Server left unchanged; update it manually to "
         "switch package channels.");
  } else if (repoSwitch == RepoChannelSwitch::Failed) {
    warn("could not update /etc/pacman.d/kova-repo.conf; rerun from an "
         "interactive terminal with sudo access or edit its Server line.");
  }
  step(value.empty() ? "Update channel set to stable releases."
                     : "Update channel set to main-latest rolling builds.");
  return 0;
}

std::string githubToken();
void printDoctor();

void printReport() {
  std::cout << LIME << BOLD << "KOVA // DIAGNOSTIC REPORT" << RESET << "\n";
  printDivider();
  std::cout << WHITE << "DISTRO  : " << RESET << readOsPrettyName() << "\n";
  std::cout << WHITE << "VERSION : " << RESET << installedKovaVersion() << "\n";
  struct utsname uts {};
  if (uname(&uts) == 0)
    std::cout << WHITE << "KERNEL  : " << RESET << uts.release << "\n";
  for (const char *name : {"XDG_CURRENT_DESKTOP", "XDG_SESSION_TYPE",
                           "WAYLAND_DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE",
                           "NIRI_SOCKET", "KOVA_PROFILE"}) {
    const std::string value = envOrEmpty(name);
    if (!value.empty())
      std::cout << WHITE << name << " : " << RESET << value << "\n";
  }
  const ProfileInfo profile = detectProfile();
  std::cout << WHITE << "PROFILE : " << RESET << profile.profile << " ("
            << profile.reason << ", " << profile.source << ")\n";
  std::cout << WHITE << "CHANNEL : " << RESET
            << (trim(configValue("release_tag")).empty()
                    ? "stable"
                    : trim(configValue("release_tag")))
            << "\n";
  std::cout << WHITE << "TOKEN   : " << RESET
            << (githubToken().empty() ? "optional (unauthenticated)"
                                      : "configured")
            << "\n";
  printDivider();
  printDoctor();

  std::string failed;
  if (hasCommand("systemctl") &&
      runCapture({"systemctl", "--failed", "--no-legend", "--plain"},
                 failed)) {
    failed = trim(failed);
    if (!failed.empty()) {
      std::cout << WARN << BOLD << "FAILED SYSTEMD UNITS" << RESET << "\n";
      std::cout << failed << "\n";
      printDivider();
    }
  }
}

int printLogs() {
  if (!hasCommand("journalctl")) {
    warn("journalctl is not installed");
    return 1;
  }
  return runCommand(
      {"journalctl", "-b", "-p", "err", "--no-pager", "-n", "60"});
}

int applyDoctorFixes() {
  int fixed = 0;
  const std::string userDir = userConfigPath("update.conf");
  if (!userDir.empty()) {
    std::error_code ec;
    fs::create_directories(fs::path(userDir).parent_path(), ec);
  }
  const std::string home = envOrEmpty("HOME");
  if (!home.empty()) {
    std::error_code ec;
    fs::create_directories(fs::path(home) / "Pictures" / "Screenshots", ec);
    fs::create_directories(fs::path(home) / ".config" / "kova", ec);
  }

  const std::string sysConf = rooted("/etc/kova/update.conf");
  if (!fs::exists(sysConf)) {
    const std::string seed = rooted("/usr/share/kova/branding/update.conf");
    if (fs::exists(seed) &&
        runCommand(privileged({"install", "-Dm644", seed, sysConf})) == 0)
      ++fixed;
  } else {
    struct stat st {};
    if (stat(sysConf.c_str(), &st) == 0 && (st.st_mode & 077) != 0 &&
        !trim(configValue("github_token")).empty() &&
        runCommand(privileged({"chmod", "600", sysConf})) == 0)
      ++fixed;
  }

  const std::string zram = rooted("/etc/systemd/zram-generator.conf");
  const std::string zramText = readFile(zram);
  if (zramText.find("zram-size = ram\n") != std::string::npos) {
    if (runCommand(privileged(
            {"sed", "-i", "s/^zram-size = ram$/zram-size = min(ram, 8192)/",
             zram})) == 0)
      ++fixed;
  }

  // Remove shadowed /usr/bin/kova when /usr/local/bin/kova exists (KOVA installs to /usr/local/bin)
  if (isExecutable("/usr/local/bin/kova") && isExecutable("/usr/bin/kova")) {
    if (runCommand(privileged({"rm", "-f", "/usr/bin/kova"})) == 0) {
      step("Removed shadowed /usr/bin/kova (canonical binary is /usr/local/bin/kova)");
      ++fixed;
    }
  }

  step("Doctor applied " + std::to_string(fixed) + " fix(es).");
  return 0;
}

int printProfile() {
  const ProfileInfo info = detectProfile();
  std::cout << LIME << BOLD << "KOVA // HARDWARE PROFILE" << RESET << "\n";
  printDivider();
  std::cout << WHITE << "PROFILE : " << RESET << BOLD << info.profile << RESET
            << MUTED << "  (" << info.reason << ", " << info.source << ")"
            << RESET << "\n";
  std::cout << WHITE << "MEMORY  : " << RESET << info.memMiB << " MiB\n";
  std::cout << WHITE << "THREADS : " << RESET << info.threads << "\n";
  std::cout << WHITE << "VM      : " << RESET << (info.vm ? "yes" : "no")
            << "\n";
  printDivider();
  std::cout << MUTED
            << "Set with: kova profile set auto|eco|balanced|performance"
            << RESET << "\n";
  return 0;
}

std::string githubToken() {
  for (const char *name :
       {"KOVA_GITHUB_TOKEN", "GH_TOKEN", "GITHUB_TOKEN"}) {
    std::string token = trim(envOrEmpty(name));
    if (!token.empty())
      return token;
  }
  const std::string configured = trim(configValue("github_token"));
  if (!configured.empty())
    return configured;
  if (hasCommand("gh")) {
    std::string out;
    if (runCapture({"gh", "auth", "token"}, out)) {
      std::string token = trim(out);
      if (!token.empty())
        return token;
    }
  }
  return "";
}

bool isLocalSource(const std::string &source) {
  return source.rfind("http://", 0) != 0 &&
         source.rfind("https://", 0) != 0;
}

std::string localSourcePath(const std::string &source) {
  if (source.rfind("file://", 0) == 0)
    return source.substr(7);
  return source;
}

std::string urlDirname(const std::string &source) {
  if (isLocalSource(source))
    return fs::path(localSourcePath(source)).parent_path().string();
  const size_t slash = source.find_last_of('/');
  if (slash == std::string::npos)
    return source;
  return source.substr(0, slash);
}

std::string resolveSource(const std::string &manifestSource,
                          const std::string &reference) {
  if (reference.rfind("http://", 0) == 0 ||
      reference.rfind("https://", 0) == 0 ||
      reference.rfind("file://", 0) == 0)
    return reference;
  if (manifestSource.rfind("http://", 0) == 0 ||
      manifestSource.rfind("https://", 0) == 0) {
    if (!reference.empty() && reference.front() == '/')
      return manifestSource.substr(0, manifestSource.find("://") + 3) +
             reference.substr(1);
    return urlDirname(manifestSource) + "/" + reference;
  }
  return (fs::path(urlDirname(manifestSource)) / reference).string();
}

struct TempDir {
  fs::path path;

  TempDir() {
    std::error_code ec;
    fs::path base = fs::temp_directory_path(ec);
    if (ec)
      base = "/tmp";
    std::string pattern = (base / "kova-update-XXXXXX").string();
    std::vector<char> buffer(pattern.begin(), pattern.end());
    buffer.push_back('\0');
    char *created = mkdtemp(buffer.data());
    if (created)
      path = created;
  }

  ~TempDir() {
    if (!path.empty()) {
      std::error_code ec;
      fs::remove_all(path, ec);
    }
  }
};

bool downloadFile(const std::string &source, const fs::path &destination,
                  const std::string &token, bool githubAsset) {
  if (isLocalSource(source)) {
    std::error_code ec;
    const fs::path local = localSourcePath(source);
    if (fs::equivalent(local, destination, ec)) {
      return fs::exists(local, ec);
    }
    fs::copy_file(local, destination, fs::copy_options::overwrite_existing,
                  ec);
    return !ec;
  }

  if (!hasCommand("curl")) {
    warn("curl is required for KOVA network updates");
    return false;
  }

  std::vector<std::string> cmd = {"curl", "-fsSL", "--retry", "2",
                                  "--connect-timeout", "15", "-o",
                                  destination.string()};
  if (!token.empty()) {
    cmd.push_back("-H");
    cmd.push_back("Authorization: Bearer " + token);
  }
  if (githubAsset) {
    cmd.push_back("-H");
    cmd.push_back("Accept: application/octet-stream");
  } else {
    cmd.push_back("-H");
    cmd.push_back("Accept: application/vnd.github+json");
  }
  cmd.push_back(source);
  return runCommand(cmd) == 0;
}

std::string jsonString(const std::string &json, const std::string &key) {
  const std::string needle = "\"" + key + "\"";
  size_t pos = 0;
  while ((pos = json.find(needle, pos)) != std::string::npos) {
    size_t cursor = pos + needle.size();
    while (cursor < json.size() &&
           std::isspace(static_cast<unsigned char>(json[cursor])))
      ++cursor;
    if (cursor >= json.size() || json[cursor] != ':') {
      pos = cursor;
      continue;
    }
    ++cursor;
    while (cursor < json.size() &&
           std::isspace(static_cast<unsigned char>(json[cursor])))
      ++cursor;
    if (cursor >= json.size() || json[cursor] != '"')
      return "";
    ++cursor;
    std::string value;
    bool escaped = false;
    for (; cursor < json.size(); ++cursor) {
      const char c = json[cursor];
      if (escaped) {
        escaped = false;
        switch (c) {
        case 'n':
          value.push_back('\n');
          break;
        case 'r':
          value.push_back('\r');
          break;
        case 't':
          value.push_back('\t');
          break;
        case '"':
        case '\\':
        case '/':
          value.push_back(c);
          break;
        default:
          value.push_back(c);
          break;
        }
        continue;
      }
      if (c == '\\') {
        escaped = true;
        continue;
      }
      if (c == '"')
        return value;
      value.push_back(c);
    }
    return value;
  }
  return "";
}

struct Asset {
  std::string name;
  std::string apiUrl;
  std::string browserUrl;
};

std::vector<Asset> releaseAssets(const std::string &json) {
  std::vector<Asset> assets;
  const size_t assetsKey = json.find("\"assets\"");
  if (assetsKey == std::string::npos)
    return assets;
  const size_t arrStart = json.find('[', assetsKey);
  if (arrStart == std::string::npos)
    return assets;

  size_t i = arrStart + 1;
  while (i < json.size()) {
    while (i < json.size() &&
           (std::isspace(static_cast<unsigned char>(json[i])) ||
            json[i] == ','))
      ++i;
    if (i >= json.size() || json[i] == ']')
      break;
    if (json[i] != '{') {
      ++i;
      continue;
    }

    const size_t start = i;
    int depth = 0;
    bool inString = false;
    bool escaped = false;
    for (; i < json.size(); ++i) {
      const char c = json[i];
      if (inString) {
        if (escaped)
          escaped = false;
        else if (c == '\\')
          escaped = true;
        else if (c == '"')
          inString = false;
        continue;
      }
      if (c == '"') {
        inString = true;
      } else if (c == '{') {
        ++depth;
      } else if (c == '}') {
        --depth;
        if (depth == 0) {
          ++i;
          break;
        }
      }
    }

    const std::string object = json.substr(start, i - start);
    Asset asset;
    asset.name = jsonString(object, "name");
    asset.apiUrl = jsonString(object, "url");
    asset.browserUrl = jsonString(object, "browser_download_url");
    if (!asset.name.empty())
      assets.push_back(asset);
  }
  return assets;
}

const Asset *findAsset(const std::vector<Asset> &assets,
                       const std::string &name) {
  for (const auto &asset : assets) {
    if (asset.name == name)
      return &asset;
  }
  return nullptr;
}

struct UpdateManifest {
  std::string version;
  std::string tag;
  std::string bundle;
  std::string bundleUrl;
  std::string sha256;
  std::string iso;
  std::string isoSha256;
  std::string released;
  std::string token;
  bool githubAsset = false;
};

UpdateManifest parseManifest(const std::string &json) {
  UpdateManifest manifest;
  manifest.version = jsonString(json, "version");
  manifest.tag = jsonString(json, "tag");
  manifest.bundle = jsonString(json, "bundle");
  manifest.bundleUrl = jsonString(json, "bundle_url");
  manifest.sha256 = jsonString(json, "sha256");
  manifest.iso = jsonString(json, "iso");
  manifest.isoSha256 = jsonString(json, "iso_sha256");
  manifest.released = jsonString(json, "released");
  return manifest;
}

bool readManifestSource(const std::string &source, const TempDir &tmp,
                        std::string &json, const std::string &token,
                        bool githubAsset) {
  if (isLocalSource(source)) {
    json = readFile(localSourcePath(source));
    return !json.empty();
  }
  const fs::path manifestFile = tmp.path / "manifest.json";
  if (!downloadFile(source, manifestFile, token, githubAsset))
    return false;
  json = readFile(manifestFile.string());
  return !json.empty();
}

bool resolveUpdateManifest(UpdateManifest &manifest, std::string &error) {
  TempDir tmp;

  std::string directSource = trim(envOrEmpty("KOVA_UPDATE_URL"));
  if (directSource.empty())
    directSource = configValue("manifest_url");

  if (!directSource.empty()) {
    std::string json;
    if (!readManifestSource(directSource, tmp, json, "", false)) {
      error = "could not fetch KOVA update manifest: " + directSource;
      return false;
    }
    manifest = parseManifest(json);
    if (manifest.version.empty() || manifest.bundle.empty()) {
      error = "KOVA update manifest is missing version or bundle information";
      return false;
    }
    if (manifest.bundleUrl.empty())
      manifest.bundleUrl = resolveSource(directSource, manifest.bundle);
    return true;
  }

  std::string repo = trim(envOrEmpty("KOVA_UPDATE_REPO"));
  if (repo.empty())
    repo = configValue("github_repo");
  if (repo.empty())
    repo = DEFAULT_UPDATE_REPO;

  std::string releaseTag = trim(envOrEmpty("KOVA_UPDATE_TAG"));
  if (releaseTag.empty())
    releaseTag = trim(configValue("release_tag"));

  const std::string token = githubToken();
  const std::string apiBase = "https://api.github.com/repos/" + repo;
  const std::string apiUrl =
      releaseTag.empty()
          ? apiBase + "/releases/latest"
          : apiBase + "/releases/tags/" + urlEncode(releaseTag);
  const fs::path releaseFile = tmp.path / "release.json";
  if (!downloadFile(apiUrl, releaseFile, token, false)) {
    error = "could not query KOVA releases for " + repo +
            (releaseTag.empty() ? "" : " (tag " + releaseTag + ")") +
            " (set KOVA_GITHUB_TOKEN for a private repository, or "
            "KOVA_UPDATE_URL for a custom update channel)";
    return false;
  }

  const std::string releaseJson = readFile(releaseFile.string());
  const std::vector<Asset> assets = releaseAssets(releaseJson);
  const Asset *manifestAsset = findAsset(assets, "latest.json");
  if (!manifestAsset) {
    error = "latest GitHub release has no latest.json update manifest";
    return false;
  }

  const std::string manifestUrl =
      !token.empty() ? manifestAsset->apiUrl : manifestAsset->browserUrl;
  std::string manifestJson;
  if (!readManifestSource(manifestUrl, tmp, manifestJson, token,
                          !token.empty())) {
    error = "could not download KOVA update manifest from release assets";
    return false;
  }

  manifest = parseManifest(manifestJson);
  if (manifest.version.empty() || manifest.bundle.empty()) {
    error = "KOVA update manifest is missing version or bundle information";
    return false;
  }
  if (manifest.tag.empty())
    manifest.tag = jsonString(releaseJson, "tag_name");

  const Asset *bundleAsset = findAsset(assets, manifest.bundle);
  if (!bundleAsset) {
    error = "KOVA release is missing update bundle " + manifest.bundle;
    return false;
  }

  manifest.token = token;
  if (!token.empty()) {
    manifest.bundleUrl = bundleAsset->apiUrl;
    manifest.githubAsset = true;
  } else {
    manifest.bundleUrl = bundleAsset->browserUrl;
  }
  return true;
}

std::vector<int> versionParts(const std::string &version) {
  std::vector<int> parts;
  int current = 0;
  bool hasDigit = false;
  for (char c : version) {
    if (std::isdigit(static_cast<unsigned char>(c))) {
      current = current * 10 + (c - '0');
      hasDigit = true;
    } else if (c == '.') {
      parts.push_back(hasDigit ? current : 0);
      current = 0;
      hasDigit = false;
    } else {
      break;
    }
  }
  if (hasDigit || parts.empty())
    parts.push_back(current);
  while (parts.size() < 3)
    parts.push_back(0);
  return parts;
}

int compareVersions(const std::string &left, const std::string &right) {
  const std::vector<int> a = versionParts(left);
  const std::vector<int> b = versionParts(right);
  const size_t count = std::max(a.size(), b.size());
  for (size_t i = 0; i < count; ++i) {
    const int av = i < a.size() ? a[i] : 0;
    const int bv = i < b.size() ? b[i] : 0;
    if (av != bv)
      return av < bv ? -1 : 1;
  }
  const bool aPre = left.find('-') != std::string::npos;
  const bool bPre = right.find('-') != std::string::npos;
  if (aPre != bPre)
    return aPre ? -1 : 1;
  return 0;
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
            << MUTED << "Version " << RESET << WHITE << BOLD
            << installedKovaVersion() << RESET << MUTED
            << " · Arch Linux rolling base" << RESET << "\n";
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
            << "             Arch package upgrade + latest KOVA release\n"
            << "             (--iso <file.iso> applies the KOVA layer offline)\n"
            << "  " << LIME << "check-update" << RESET
            << "       Check for a newer KOVA release without installing\n"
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
            << "  " << LIME << "profile" << RESET
            << "            Show/choose adaptive hardware profile\n"
            << "  " << LIME << "channel" << RESET
            << "            Show/choose stable or main-latest update channel\n"
            << "  " << LIME << "report" << RESET
            << "             Collect system, profile, and update diagnostics\n"
            << "  " << LIME << "logs" << RESET
            << "               Show recent boot errors from journalctl\n"
            << "  " << LIME << "sync" << RESET
            << "               Pull & recompile KOVA from a local git checkout\n"
            << "  " << LIME << "drawer" << RESET
            << "             Toggle the KOVA command drawer\n"
            << "  " << LIME << "lock" << RESET
            << "               Engage the KOVA session lockscreen\n"
            << "  " << LIME << "version" << RESET
            << "            Show KOVA CLI & distro version\n\n"
            << RESET << MUTED
            << "Update flags: --system-only, --kova-only, --force, --iso <path.iso>\n"
            << "Update channel: KOVA_UPDATE_URL or /etc/kova/update.conf\n"
            << "Stable repo updates use pacman -Syu; force the bundle fallback "
               "with KOVA_UPDATE_BACKEND=bundle\n";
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
  std::cout << WHITE << "DISTRO  : " << RESET << readOsPrettyName() << "\n";
  std::cout << WHITE << "VERSION : " << RESET << installedKovaVersion() << "\n";
  printDivider();

  printCheck("package manager", hasCommand("pacman"),
             hasCommand("pacman") ? "pacman" : "pacman not found");
  printCheck("AUR helper", hasCommand("yay"),
             hasCommand("yay") ? "yay (optional)" : "yay not installed (optional)");

  // Check for shadowed kova binary (KOVA installs to /usr/local/bin/kova)
  const bool hasLocalBin = isExecutable("/usr/local/bin/kova");
  const bool hasUsrBin = isExecutable("/usr/bin/kova");
  if (hasLocalBin && hasUsrBin) {
    printCheck("kova CLI", false,
               "SHADOWED: /usr/bin/kova exists alongside /usr/local/bin/kova (run 'kova doctor --fix')");
  } else if (hasLocalBin) {
    printCheck("kova CLI", true, "/usr/local/bin/kova");
  } else if (hasUsrBin) {
    printCheck("kova CLI", true, "/usr/bin/kova (legacy)");
  } else {
    printCheck("kova CLI", false, "kova CLI not found");
  }

  printCheck("telemetry core",
             isExecutable("/usr/libexec/kova/kova-telemetry"),
             "/usr/libexec/kova/kova-telemetry");
  printCheck("shell", isReadable("/usr/share/kova/shell/shell.qml"),
             "/usr/share/kova/shell");
  printCheck("Hyprland config",
             isReadable("/usr/share/kova/compositor/hyprland.lua"),
             "/usr/share/kova/compositor/hyprland.lua");
  printCheck("Niri config", isReadable("/usr/share/kova/compositor/niri.kdl"),
             "/usr/share/kova/compositor/niri.kdl");
  const std::string validator =
      isExecutable(rooted("/usr/libexec/kova/kova-config-validator"))
          ? rooted("/usr/libexec/kova/kova-config-validator")
          : (isExecutable(rooted("/usr/local/bin/kova-config-validator"))
                 ? rooted("/usr/local/bin/kova-config-validator")
                 : "");
  printCheck("config validator", !validator.empty(),
             validator.empty() ? "kova-config-validator not found" : validator);
  printCheck("ZRAM config", isReadable("/etc/systemd/zram-generator.conf"),
             "/etc/systemd/zram-generator.conf");
  printCheck("curl updater", hasCommand("curl"),
             hasCommand("curl") ? "curl" : "curl not found");
  const bool rootOverride = !installRoot().empty();
  printCheck("version file",
             isReadable(rooted("/usr/share/kova/version")) || rootOverride,
             rooted("/usr/share/kova/version"));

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
  printCheck("NetworkManager", hasCommand("nmcli"),
             hasCommand("nmcli") ? "nmcli" : "nmcli not found");
  printCheck("pipewire", hasCommand("pipewire"),
             hasCommand("pipewire") ? "pipewire" : "pipewire not found");
  printCheck("pipewire-pulse", hasCommand("pipewire-pulse"),
             hasCommand("pipewire-pulse") ? "pipewire-pulse" : "pipewire-pulse not found");
  printCheck("wireplumber", hasCommand("wireplumber"),
             hasCommand("wireplumber") ? "wireplumber" : "wireplumber not found");
  const ProfileInfo profile = detectProfile();
  printCheck("hardware profile", true,
             profile.profile + " (" + profile.reason + ")");
  printDivider();
}

// Forward declarations
void syncInstalledKovaConfig(const std::string &targetRoot);

std::vector<std::string> packageRunner() {
  if (hasCommand("yay") && !isRoot())
    return {"yay"};
  return {"pacman"};
}

bool syncKovaCore(const std::string &repo) {
  const fs::path repoPath(repo);
  if (!fs::exists(repoPath / ".git")) {
    // No local git checkout — fall back to installed system sync
    step("No local KOVA repo found; syncing installed config templates...");
    syncInstalledKovaConfig("/");
    return true;
  }

  step("Synchronizing KOVA repository...");
  if (!hasCommand("git")) {
    warn("git not installed; install git with 'sudo pacman -S git' to sync from source");
    return false;
  }
  if (runCommand({"git", "-C", repo, "pull"}) != 0) {
    warn("git pull failed");
    return false;
  }

  if (!hasCommand("g++")) {
    warn("g++ not installed; install base-devel to rebuild KOVA from source");
    return false;
  }

  std::string version = trim(readFile((repoPath / "VERSION").string()));
  if (version.empty())
    version = "dev";
  const std::string versionDefine = "-DKOVA_VERSION=\"" + version + "\"";

  step("Compiling native C++ telemetry & CLI engines...");
  const fs::path core = repoPath / "core";
  if (runCommand({"g++", "-O2", "-std=c++17", versionDefine,
                  (core / "telemetry.cpp").string(), "-o",
                  (core / "kova-telemetry").string()}) != 0 ||
      runCommand({"g++", "-O2", "-std=c++17", versionDefine,
                  (core / "kova.cpp").string(), "-o",
                  (core / "kova").string()}) != 0) {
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
  // Also sync config templates after building from source
  syncInstalledKovaConfig("/");
  return true;
}

void printStatus() {
  std::cout << LIME << BOLD << "KOVA // SYSTEM TELEMETRY" << RESET << "\n";
  printDivider();
  std::cout << WHITE << "DISTRO  : " << RESET << readOsPrettyName() << "\n";
  std::cout << WHITE << "KOVA    : " << RESET << installedKovaVersion() << "\n";

  struct utsname uts {};
  if (uname(&uts) == 0)
    std::cout << WHITE << "KERNEL  : " << RESET << uts.release << "\n";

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
    std::cout << WHITE << "MEMORY  : " << RESET << humanBytes(used * 1024)
              << " / " << humanBytes(memTotal * 1024) << "\n";
  }

  struct statvfs st {};
  if (statvfs("/", &st) == 0) {
    const unsigned long long total =
        static_cast<unsigned long long>(st.f_blocks) * st.f_frsize;
    const unsigned long long avail =
        static_cast<unsigned long long>(st.f_bavail) * st.f_frsize;
    std::cout << WHITE << "DISK    : " << RESET
              << humanBytes(total - avail) << " / " << humanBytes(total)
              << "\n";
  }

  std::ifstream zramStat("/sys/block/zram0/mm_stat");
  unsigned long long orig = 0, compr = 0;
  if (zramStat >> orig >> compr && orig > 0) {
    std::cout << WHITE << "ZRAM    : " << RESET << "/dev/zram0 ("
              << humanBytes(compr) << " compressed / " << humanBytes(orig)
              << " data)\n";
  } else {
    std::cout << WHITE << "ZRAM    : " << RESET << "inactive\n";
  }

  std::ifstream tempFile("/sys/class/thermal/thermal_zone0/temp");
  long milliC = 0;
  if (tempFile >> milliC && milliC > 0)
    std::cout << WHITE << "CPU     : " << RESET << (milliC / 1000) << "°C\n";

  std::ifstream uptimeFile("/proc/uptime");
  double upSec = 0;
  if (uptimeFile >> upSec) {
    const int totalMin = static_cast<int>(upSec) / 60;
    char buf[32];
    std::snprintf(buf, sizeof(buf), "%02dD %02dH %02dM", totalMin / 1440,
                  (totalMin / 60) % 24, totalMin % 60);
    std::cout << WHITE << "UPTIME  : " << RESET << buf << "\n";
  }

  printDivider();
}

bool isRollingManifest(const UpdateManifest &manifest) {
  return manifest.tag == "main-latest";
}

bool verifySha256(const fs::path &file, const std::string &expected,
                  const std::string &label) {
  std::string output;
  if (!runCapture({"sha256sum", file.string()}, output) || output.empty()) {
    warn("could not verify " + label + " checksum");
    return false;
  }
  std::string actual = output.substr(0, output.find_first_of(" \t\n"));
  std::string wanted = expected;
  std::transform(actual.begin(), actual.end(), actual.begin(),
                 [](unsigned char c) { return std::tolower(c); });
  std::transform(wanted.begin(), wanted.end(), wanted.begin(),
                 [](unsigned char c) { return std::tolower(c); });
  if (actual != wanted) {
    warn(label + " checksum mismatch");
    return false;
  }
  return true;
}

bool extractKovaBundle(const fs::path &bundlePath,
                       const std::string &targetRoot) {
  std::vector<std::string> extractCmd = {
      "tar", "-xzf", bundlePath.string(), "-C", targetRoot,
      "--no-same-owner"};
  if (targetRoot == "/")
    extractCmd = privileged(extractCmd);
  if (runCommand(extractCmd) != 0) {
    warn("failed to apply KOVA update bundle");
    return false;
  }
  return true;
}

void refreshInstalledInitramfs(const std::string &targetRoot) {
  // The Plymouth theme and daemon config are embedded in the initramfs, so
  // extract-only updates need an initramfs rebuild on installed systems.
  const bool installedSystem =
      targetRoot == "/" && fs::exists("/etc/mkinitcpio.conf") &&
      !fs::exists("/etc/mkinitcpio.conf.d/archiso.conf");
  if (!installedSystem)
    return;
  bool plymouthHook = false;
  std::istringstream mkinitcpioConf(readFile("/etc/mkinitcpio.conf"));
  std::string line;
  while (std::getline(mkinitcpioConf, line)) {
    line = trim(line);
    if (line.rfind("HOOKS=", 0) == 0 &&
        line.find("plymouth") != std::string::npos) {
      plymouthHook = true;
      break;
    }
  }
  const bool plymouthConfigured =
      plymouthHook &&
      fs::exists("/usr/share/plymouth/themes/kova/kova.script") &&
      fs::exists("/etc/plymouth/plymouthd.conf");
  if (!plymouthConfigured) {
    warn("Plymouth boot splash is not configured; reinstall KOVA or add "
         "the plymouth hook and run 'sudo mkinitcpio -P'");
  } else if (hasCommand("mkinitcpio")) {
    step("Refreshing initramfs with updated KOVA splash...");
    if (runCommand(privileged({"mkinitcpio", "-P"})) != 0) {
      warn("could not rebuild initramfs; run 'sudo mkinitcpio -P' to embed "
           "the updated Plymouth theme");
    }
  } else {
    warn("mkinitcpio not found; run 'sudo mkinitcpio -P' to embed the "
         "updated Plymouth theme");
  }
}

void announceKovaUpdate(const std::string &current, const std::string &next,
                        const std::string &suffix) {
  step("KOVA updated: " + current + " -> " + next + suffix);
  std::cout << MUTED
            << "Restart Quickshell (or sign out and back in) to load updated "
               "shell/components."
            << RESET << "\n";
}

void syncInstalledKovaConfig(const std::string &targetRoot) {
  const fs::path script =
      fs::path(targetRoot) / "usr/libexec/kova/kova-system-sync";
  std::error_code ec;
  if (!fs::exists(script, ec) || !fs::is_regular_file(script, ec))
    return;
  std::vector<std::string> cmd;
  if (targetRoot == "/") {
    cmd = privileged({"/usr/libexec/kova/kova-system-sync", "--config-only"});
  } else {
    cmd = {"env", "KOVA_SYNC_ROOT=" + targetRoot, script.string(),
           "--config-only"};
  }
  if (runCommand(cmd) != 0)
    warn("could not synchronize KOVA system configuration");
}

int templateVersionOf(const std::string &content) {
  std::istringstream stream(content);
  std::string line;
  int lines = 0;
  const std::string marker = "KOVA_TEMPLATE_VERSION:";
  while (std::getline(stream, line) && lines < 40) {
    ++lines;
    const size_t pos = line.find(marker);
    if (pos == std::string::npos)
      continue;
    const std::string value = trim(line.substr(pos + marker.size()));
    try {
      size_t consumed = 0;
      const int version = std::stoi(value, &consumed);
      if (consumed > 0 && version > 0)
        return version;
    } catch (...) {
    }
    return 0;
  }
  return 0;
}

void offerCompositorTemplateSync(const std::string &targetRoot) {
  const char *homeEnv = std::getenv("HOME");
  if (!homeEnv || !*homeEnv)
    return;
  const fs::path home(homeEnv);
  const fs::path shippedRoot =
      targetRoot == "/" ? fs::path("/usr/share/kova/compositor")
                        : fs::path(targetRoot) / "usr/share/kova/compositor";
  struct TemplatePair {
    const char *name;
    const char *userRelative;
    const char *shippedName;
  };
  const TemplatePair pairs[] = {
      {"Hyprland", ".config/hypr/hyprland.lua", "hyprland.lua"},
      {"Niri", ".config/niri/config.kdl", "niri.kdl"},
  };
  for (const auto &pair : pairs) {
    const fs::path userPath = home / pair.userRelative;
    const fs::path shippedPath = shippedRoot / pair.shippedName;
    std::error_code ec;
    if (!fs::exists(userPath, ec) || !fs::is_regular_file(userPath, ec))
      continue;
    if (!fs::exists(shippedPath, ec) ||
        !fs::is_regular_file(shippedPath, ec))
      continue;
    const std::string userContent = readFile(userPath.string());
    const std::string shippedContent = readFile(shippedPath.string());
    if (userContent == shippedContent)
      continue;
    const int userVersion = templateVersionOf(userContent);
    const int shippedVersion = templateVersionOf(shippedContent);
    if (shippedVersion <= 0 || shippedVersion <= userVersion)
      continue;
    std::cout << MUTED << pair.name << " config " << userPath.string()
              << " is template v"
              << (userVersion > 0 ? std::to_string(userVersion)
                                  : std::string("pre-versioned"))
              << "; KOVA ships v" << shippedVersion << RESET << "\n";
    if (!isatty(STDIN_FILENO)) {
      std::cout << MUTED
                << "Kept your config unchanged; compare it with "
                << shippedPath.string()
                << " or run 'kova update' interactively to back up and sync."
                << RESET << "\n";
      continue;
    }
    std::cout << WHITE << "Back up your " << pair.name
              << " config and install the KOVA template? [y/N] " << RESET
              << std::flush;
    std::string answer;
    if (!std::getline(std::cin, answer))
      answer.clear();
    answer = trim(answer);
    std::string lower = answer;
    std::transform(lower.begin(), lower.end(), lower.begin(),
                   [](unsigned char c) { return std::tolower(c); });
    if (lower != "y" && lower != "yes") {
      std::cout << MUTED << "Kept " << userPath.string() << " unchanged."
                << RESET << "\n";
      continue;
    }
    const std::string stamp = std::to_string(std::time(nullptr));
    fs::path backup = userPath;
    backup += ".kova-backup-" + stamp;
    int attempt = 1;
    while (fs::exists(backup, ec)) {
      backup = userPath;
      backup += ".kova-backup-" + stamp + "-" + std::to_string(attempt++);
    }
    if (!fs::copy_file(userPath, backup, fs::copy_options::none, ec)) {
      warn("could not back up " + userPath.string() + ": " + ec.message());
      continue;
    }
    if (!fs::copy_file(shippedPath, userPath,
                       fs::copy_options::overwrite_existing, ec)) {
      warn("could not sync " + userPath.string() + ": " + ec.message());
      continue;
    }
    chmod(userPath.c_str(), 0644);
    step(std::string(pair.name) + " config backed up to " + backup.string() +
         " and synced to template v" + std::to_string(shippedVersion) + ".");
  }
}

bool updateBackendForcesBundle() {
  const std::string backend = trim(envOrEmpty("KOVA_UPDATE_BACKEND"));
  return backend == "bundle" || backend == "bundle-only" ||
         backend == "tarball";
}

bool isRollingUpdateChannel() {
  std::string tag = trim(envOrEmpty("KOVA_UPDATE_TAG"));
  if (tag.empty())
    tag = trim(configValue("release_tag"));
  return tag == "main-latest" || tag == "main";
}

bool kovaRepoConfigured() {
  if (updateBackendForcesBundle())
    return false;
  if (!installRoot().empty())
    return false;
  if (!hasCommand("pacman"))
    return false;
  std::error_code ec;
  if (!fs::exists(rooted("/etc/pacman.d/kova-repo.conf"), ec))
    return false;
  std::istringstream conf(readFile(rooted("/etc/pacman.conf")));
  std::string line;
  while (std::getline(conf, line)) {
    line = trim(line);
    if (line == "Include = /etc/pacman.d/kova-repo.conf" ||
        line == "Include=/etc/pacman.d/kova-repo.conf")
      return true;
  }
  return false;
}

bool pacmanPackageInstalled(const std::string &package) {
  std::string output;
  if (!runCapture({"pacman", "-Qq", package}, output))
    return false;
  std::istringstream lines(output);
  std::string line;
  while (std::getline(lines, line)) {
    if (trim(line) == package)
      return true;
  }
  return false;
}

bool kovaPackageInstalled() {
  if (!hasCommand("pacman"))
    return false;
  if (pacmanPackageInstalled("kova-system"))
    return true;
  std::string output;
  if (!runCapture({"pacman", "-Qq", "kova-cli", "kova-desktop"}, output))
    return false;
  bool hasCli = false;
  bool hasDesktop = false;
  std::istringstream lines(output);
  std::string line;
  while (std::getline(lines, line)) {
    const std::string name = trim(line);
    if (name == "kova-cli")
      hasCli = true;
    else if (name == "kova-desktop")
      hasDesktop = true;
  }
  return hasCli && hasDesktop;
}

bool adoptKovaPackage() {
  step("Registering KOVA platform with pacman "
       "(kova-cli + kova-desktop / kova-system)...");
  // pacman matches these patterns against package paths without a leading
  // slash; '*' spans nested directories.
  const std::string overwrite =
      "usr/*,etc/skel/*,etc/gtk-3.0/*,etc/gtk-4.0/*,etc/xdg/gtk-3.0/*,"
      "etc/xdg/gtk-4.0/*,etc/xdg/qt6ct/*,etc/pam.d/quickshell,etc/dconf/*,"
      "etc/systemd/system/kova-radio-init.service,"
      "etc/systemd/system/multi-user.target.wants/kova-radio-init.service,"
      "etc/pacman.d/kova-repo.conf";
  const int rc = runCommand(privileged(
      {"pacman", "-S", "--needed", "--noconfirm", "--overwrite", overwrite,
       "kova-system"}));
  if (rc != 0) {
    warn("could not register KOVA packages with pacman; using update bundle "
         "fallback");
    return false;
  }
  return kovaPackageInstalled();
}

struct MountGuard {
  fs::path path;
  bool active = false;
  void release() {
    if (!active)
      return;
    active = false;
    if (runCommand(privileged({"umount", path.string()})) != 0)
      warn("could not unmount temporary KOVA ISO mount: " + path.string());
  }
  ~MountGuard() { release(); }
};

int checkKovaUpdate() {
  UpdateManifest manifest;
  std::string error;
  if (!resolveUpdateManifest(manifest, error)) {
    warn(error);
    return 2;
  }

  const std::string current = installedKovaVersion();
  const int cmp = compareVersions(manifest.version, current);
  const bool rolling = isRollingManifest(manifest);
  const std::string tag = manifest.tag.empty() ? configValue("release_tag") : manifest.tag;
  std::cout << LIME << BOLD << "KOVA // UPDATE CHECK" << RESET << "\n";
  printDivider();
  std::cout << WHITE << "INSTALLED : " << RESET << current << "\n";
  std::cout << WHITE << "AVAILABLE : " << RESET << manifest.version;
  if (!manifest.tag.empty())
    std::cout << MUTED << "  (" << manifest.tag << ")" << RESET;
  std::cout << "\n";
  if (cmp == 0) {
    // On main-latest/rolling, even equal versions are considered "update available"
    // if the Git ref is newer than the installed one (tracked via tag suffix or
    // manifest suffix). For stable, true up-to-date.
    if (rolling && tag != "stable") {
      std::cout << LIME << BOLD << "STATUS    : " << RESET << LIME
                << "update available" << RESET << MUTED << "  (rolling build)"
              << RESET << "\n";
    } else {
      std::cout << LIME << BOLD << "STATUS    : " << RESET << WHITE
                << "up to date" << RESET << "\n";
    }
  } else if (rolling) {
    std::cout << LIME << BOLD << "STATUS    : " << RESET << LIME
              << "update available" << RESET << MUTED << "  (rolling build)"
              << RESET << "\n";
    std::cout << MUTED
              << "Run 'kova update' to upgrade Arch + KOVA packages from "
                 "[kova-repo], or set KOVA_UPDATE_BACKEND=bundle to use the "
                 "update bundle."
              << RESET << "\n";
  } else if (cmp > 0) {
    std::cout << LIME << BOLD << "STATUS    : " << RESET << LIME
              << "update available" << RESET << "\n";
    std::cout << MUTED << "Run 'kova update' to install it." << RESET << "\n";
  } else {
    std::cout << LIME << BOLD << "STATUS    : " << RESET << WHITE
              << "up to date" << RESET << "\n";
  }
  printDivider();
  return 0;
}

int applyKovaUpdate(bool force) {
  UpdateManifest manifest;
  std::string error;
  if (!resolveUpdateManifest(manifest, error)) {
    warn(error);
    return 2;
  }

  const std::string current = installedKovaVersion();
  const bool rolling = isRollingManifest(manifest);
  if (!force && !rolling &&
      compareVersions(manifest.version, current) <= 0) {
    step("KOVA platform is already up to date (v" + current + ").");
    return 0;
  }

  TempDir tmp;
  if (tmp.path.empty()) {
    warn("could not create temporary update directory");
    return 1;
  }
  const fs::path bundleName =
      fs::path(manifest.bundle).filename();
  const fs::path bundlePath = tmp.path / bundleName;
  step("Downloading KOVA " + manifest.version + " update bundle...");
  if (!downloadFile(manifest.bundleUrl, bundlePath, manifest.token,
                    manifest.githubAsset)) {
    warn("failed to download KOVA update bundle");
    return 1;
  }

  if (!manifest.sha256.empty()) {
    if (!verifySha256(bundlePath, manifest.sha256, "update bundle"))
      return 1;
  } else {
    warn("update manifest has no checksum; continuing without verification");
  }

  const std::string targetRoot = installRoot().empty() ? "/" : installRoot();
  if (targetRoot != "/" && !fs::exists(targetRoot)) {
    warn("update target root does not exist: " + targetRoot);
    return 1;
  }

  step("Installing KOVA " + manifest.version + " platform layer...");
  if (!extractKovaBundle(bundlePath, targetRoot))
    return 1;
  syncInstalledKovaConfig(targetRoot);
  offerCompositorTemplateSync(targetRoot);

  const std::string installedAfter =
      trim(readFile(rooted("/usr/share/kova/version")));
  if (!installedAfter.empty() && installedAfter != manifest.version) {
    warn("installed version marker (" + installedAfter +
         ") does not match release manifest (" + manifest.version + ")");
  }
  refreshInstalledInitramfs(targetRoot);
  announceKovaUpdate(current, manifest.version,
                     rolling ? " (rolling main-latest)" : "");

  // --- POST-INSTALL: sync shell/ assets from git checkout or bundle source ---
  // Copy fresh QML/modules/theme files so the running Quickshell session
  // doesn't serve stale assets. Assumes the update source is a git checkout
  // at $KOVA_GIT_CHECKOUT or falls back to the bundle's parent directory.
  {
    std::string gitCheckout;
    const char *env = std::getenv("KOVA_GIT_CHECKOUT");
    if (env && *env)
      gitCheckout = env;
    else {
      // try common locations
      if (fs::exists("/home/bola/kova")) gitCheckout = "/home/bola/kova";
      else if (fs::exists("/opt/kova")) gitCheckout = "/opt/kova";
    }
    if (!gitCheckout.empty() && fs::is_directory(gitCheckout)) {
      step("Syncing KOVA shell assets from git checkout...");
      // rsync the shell/ tree, deleting anything that shouldn't be there
      std::vector<std::string> rsyncCmd = {"rsync", "-a", "--delete",
                                          "--exclude=.git",
                                          gitCheckout + "/shell/",
                                          "/usr/share/kova/shell/"};
      if (runCommand(rsyncCmd) != 0) {
        warn("failed to sync KOVA shell assets; running kova sync or "
             "kova update from the repo root is recommended.");
      } else {
        step("KOVA shell assets synced successfully.");
      }
    } else {
      step("KOVA git checkout not set (KOVA_GIT_CHECKOUT); skipping shell sync.");
    }
  }

  // Trigger Quickshell/QML reload if a session is running
  {
    const char *runtime = std::getenv("XDG_RUNTIME_DIR");
    const char *display = std::getenv("WAYLAND_DISPLAY");
    if (runtime && display) {
      step("Triggering Quickshell/QML reload after update...");
      std::string qrPath = std::string(runtime) + "/kova-qr-reload";
      // Write a reload token; the running qs session watches this file
      std::ofstream tokenFile(qrPath);
      if (tokenFile.is_open()) {
        tokenFile << manifest.version << std::endl;
        tokenFile.close();
        // Set a short-lived flag; qs polls this on startup/ idle
        chmod(qrPath.c_str(), 0644);
      }
    } else {
      step("No active Wayland/QS session detected (XDG_RUNTIME_DIR/WAYLAND_DISPLAY); "
             "restart Quickshell manually after update: qs -p /usr/share/kova/shell");
    }
  }

  return 0;
}

int applyKovaUpdateFromIso(const std::string &isoPath) {
  const fs::path iso = isoPath;
  std::error_code ec;
  if (!fs::exists(iso, ec) || !fs::is_regular_file(iso, ec)) {
    warn("KOVA ISO does not exist: " + isoPath);
    return 1;
  }

  TempDir tmp;
  if (tmp.path.empty()) {
    warn("could not create temporary update directory");
    return 1;
  }
  const fs::path mountDir = tmp.path / "iso";
  fs::create_directories(mountDir, ec);
  if (ec) {
    warn("could not create temporary mount directory");
    return 1;
  }

  step("Mounting KOVA ISO " + iso.filename().string() + "...");
  if (runCommand(privileged({"mount", "-o", "loop,ro", iso.string(),
                             mountDir.string()})) != 0) {
    warn("could not mount ISO read-only (loop mounts require root)");
    return 1;
  }
  MountGuard mount;
  mount.path = mountDir;
  mount.active = true;

  const fs::path updateDir = mountDir / "usr" / "share" / "kova" / "update";
  fs::path bundlePath;
  if (fs::exists(updateDir, ec) && fs::is_directory(updateDir, ec)) {
    fs::directory_iterator it(updateDir, ec);
    for (; !ec && it != fs::directory_iterator(); it.increment(ec)) {
      const fs::path candidate = it->path();
      std::error_code typeEc;
      if (!it->is_regular_file(typeEc))
        continue;
      const std::string name = candidate.filename().string();
      const std::string prefix = "kova-update-";
      const std::string suffix = ".tar.gz";
      if (name.rfind(prefix, 0) == 0 &&
          name.size() > prefix.size() + suffix.size() &&
          name.compare(name.size() - suffix.size(), suffix.size(), suffix) ==
              0) {
        bundlePath = candidate;
        break;
      }
    }
  }
  if (bundlePath.empty()) {
    warn("KOVA ISO has no embedded update bundle; rebuild it with the "
         "current scripts/build-iso.sh");
    return 1;
  }

  const fs::path checksumFile = fs::path(bundlePath.string() + ".sha256");
  std::string expected;
  if (fs::exists(checksumFile, ec)) {
    std::istringstream checksumStream(readFile(checksumFile.string()));
    checksumStream >> expected;
  }
  if (!expected.empty()) {
    if (!verifySha256(bundlePath, expected, "ISO update bundle"))
      return 1;
  } else {
    warn("ISO update bundle has no checksum; continuing without verification");
  }

  const std::string isoVersion =
      trim(readFile((mountDir / "usr/share/kova/version").string()));
  const std::string current = installedKovaVersion();
  const std::string targetRoot = installRoot().empty() ? "/" : installRoot();
  if (targetRoot != "/" && !fs::exists(targetRoot)) {
    warn("update target root does not exist: " + targetRoot);
    return 1;
  }

  step("Installing KOVA " + (isoVersion.empty() ? "platform" : isoVersion) +
       " layer from ISO...");
  if (!extractKovaBundle(bundlePath, targetRoot))
    return 1;
  syncInstalledKovaConfig(targetRoot);
  offerCompositorTemplateSync(targetRoot);

  const std::string installedAfter =
      trim(readFile(rooted("/usr/share/kova/version")));
  if (!isoVersion.empty() && !installedAfter.empty() &&
      installedAfter != isoVersion) {
    warn("installed version marker (" + installedAfter +
         ") does not match ISO bundle (" + isoVersion + ")");
  }
  const std::string next =
      !isoVersion.empty()
          ? isoVersion
          : (installedAfter.empty() ? current : installedAfter);
  refreshInstalledInitramfs(targetRoot);
  mount.release();
  announceKovaUpdate(current, next, "");
  return 0;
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
  else if (op == "check-update" || op == "check_update")
    op = "check-update";
  else if (op == "clean-cache")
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
    bool systemOnly = false;
    bool kovaOnly = false;
    bool forceKova = false;
    std::string isoPath;
    std::vector<std::string> passthrough;
    for (size_t i = 2; i < args.size(); ++i) {
      if (args[i] == "--system-only" || args[i] == "--no-kova")
        systemOnly = true;
      else if (args[i] == "--kova-only")
        kovaOnly = true;
      else if (args[i] == "--force")
        forceKova = true;
      else if (args[i] == "--iso") {
        if (i + 1 >= args.size()) {
          warn("usage: kova update --iso <path.iso>");
          return 1;
        }
        isoPath = args[++i];
      } else if (args[i].rfind("--iso=", 0) == 0)
        isoPath = args[i].substr(6);
      else
        passthrough.push_back(args[i]);
    }

    if (!isoPath.empty()) {
      if (systemOnly) {
        warn("--iso cannot be combined with --system-only");
        return 1;
      }
      step("Applying KOVA platform layer from ISO (packages unchanged)...");
      return applyKovaUpdateFromIso(isoPath);
    }

    const std::string versionBefore = installedKovaVersion();
    const bool rollingChannel = isRollingUpdateChannel();
    const bool repoConfigured = kovaRepoConfigured();
    const bool repoChannelReady =
        repoConfigured && (!rollingChannel || kovaRepoPointsToRolling());
    bool repoFallback = false;
    if (!kovaOnly) {
      const bool packageWasInstalled = kovaPackageInstalled();
      std::vector<std::string> cmd = packageRunner();
      const bool useYay = cmd[0] == "yay";
      cmd.push_back("-Syu");
      cmd.insert(cmd.end(), passthrough.begin(), passthrough.end());
      if (!useYay)
        cmd = privileged(cmd);
      step("Synchronizing Arch Linux packages...");
      const int rc = runCommand(cmd);
      if (rc != 0) {
        if (!systemOnly && !packageWasInstalled &&
            !rollingChannel && kovaRepoConfigured()) {
          warn("package repository sync failed; falling back to the KOVA "
               "update bundle");
          repoFallback = true;
        } else {
          warn("package upgrade returned an error");
          return rc;
        }
      }
    }

    if (!systemOnly && rollingChannel && repoConfigured &&
        !kovaRepoPointsToRolling()) {
      warn("[kova-repo] still points at the stable channel; run 'kova channel "
           "main-latest' to switch it (using the update bundle for now)");
    }

    bool repoManaged = false;
    if (!systemOnly && !repoFallback && repoChannelReady) {
      if (kovaPackageInstalled()) {
        if (kovaOnly) {
          warn("--kova-only is the bundle fallback, not the [kova-repo] path");
          warn("Run 'kova update' (pacman -Syu) for repository-managed KOVA "
               "updates, or set KOVA_UPDATE_BACKEND=bundle to force the "
               "bundle.");
          return 1;
        }
        repoManaged = true;
      } else if (!kovaOnly) {
        repoManaged = adoptKovaPackage();
      }
    }

    if (!systemOnly) {
      if (repoManaged) {
        offerCompositorTemplateSync("/");
        const std::string versionAfter = installedKovaVersion();
        if (versionAfter != versionBefore) {
          announceKovaUpdate(versionBefore, versionAfter,
                             " (pacman repository)");
        } else {
          step("KOVA platform is up to date via [kova-repo].");
        }
      } else {
        const int rc = applyKovaUpdate(forceKova);
        if (rc == 2) {
          // Release channel unavailable (for example an offline dev machine).
          if (fs::exists(fs::path(repo) / ".git")) {
            if (!kovaOnly)
              step("Falling back to local KOVA checkout...");
            const bool ok = syncKovaCore(repo);
            if (kovaOnly && !ok)
              return 1;
          } else if (kovaOnly) {
            return 1;
          } else {
            warn("KOVA platform update skipped (no release channel available)");
          }
        } else if (rc != 0) {
          return rc;
        }
      }
    }

    step("KOVA system is up to date.");
    return 0;
  }

  if (op == "check-update") {
    const int rc = checkKovaUpdate();
    return rc == 2 ? 1 : rc;
  }

  if (op == "clean" || op == "-Scc") {
    step("Pruning old package caches and journal logs...");
    int rc = 1;
    if (hasCommand("paccache")) {
      rc = runCommand(privileged({"paccache", "-rk1"}));
    } else {
      rc = runCommand(privileged({"pacman", "-Sc", "--noconfirm"}));
    }
    if (hasCommand("journalctl")) {
      const int jrc = runCommand(privileged(
          {"journalctl", "--vacuum-size=200M", "--vacuum-time=14d"}));
      if (rc == 0)
        rc = jrc;
    }
    if (rc == 0)
      step("Storage cleanup complete.");
    return rc;
  }

  if (op == "channel") {
    if (args.size() < 3 || args[2] == "status" || args[2] == "show")
      return printChannel();
    if (args[2] == "set") {
      if (args.size() < 4) {
        warn("usage: kova channel set stable|main-latest");
        return 1;
      }
      return setChannel(args[3]);
    }
    return setChannel(args[2]);
  }

  if (op == "report") {
    printReport();
    return 0;
  }

  if (op == "logs") {
    return printLogs();
  }

  if (op == "sync") {
    return syncKovaCore(repo) ? 0 : 1;
  }

  if (op == "status") {
    printStatus();
    return 0;
  }

  if (op == "profile") {
    if (args.size() < 3 || args[2] == "status" || args[2] == "show")
      return printProfile();
    if (args[2] == "set") {
      if (args.size() < 4) {
        warn("usage: kova profile set auto|eco|balanced|performance");
        return 1;
      }
      return setProfile(args[3]);
    }
    if (isValidProfile(args[2]))
      return setProfile(args[2]);
    warn("unknown profile command: " + args[2]);
    return 1;
  }

  if (op == "doctor" || op == "check") {
    // Allow "check update" as alias for "check-update"
    if (op == "check" && args.size() >= 3 && args[2] == "update")
      op = "check-update";
    else if (op == "check" && args.size() >= 3 && args[2] == "--fix")
      op = "doctor --fix";
    if (op == "check-update")
      return checkKovaUpdate();

    // Integrate Config Schema Validator: catch config errors before building ISO
    const std::string validatorCandidates[] = {
        rooted("/usr/libexec/kova/kova-config-validator"),
        rooted("/usr/local/bin/kova-config-validator"),
    };
    std::string validatorPath;
    for (const std::string &candidate : validatorCandidates) {
      if (isExecutable(candidate)) {
        validatorPath = candidate;
        break;
      }
    }
    if (!validatorPath.empty()) {
      struct SchemaCheck {
        const char *schema;
        const char *configFile;
      };
      const SchemaCheck checks[] = {
          {"hyprland", "/etc/skel/.config/hypr/hyprland.lua"},
          {"zsh", "/etc/skel/.zshrc"},
      };
      for (const auto &check : checks) {
        const std::string configFile = rooted(check.configFile);
        if (access(configFile.c_str(), F_OK) != 0)
          continue;
        if (runCommand({validatorPath, "--config", configFile, "--schema",
                        check.schema}) != 0) {
          warn("Config schema validation failed for " +
               std::string(check.schema) + " (" + configFile + ")");
          return 1;
        }
      }
    }

    printDoctor();
    if (std::find(args.begin() + 2, args.end(), "--fix") != args.end())
      return applyDoctorFixes();
    return 0;
  }

  if (op == "drawer") {
    if (!hasCommand("qs")) {
      warn("quickshell (qs) is not installed");
      return 1;
    }
    return runCommand({"qs", "-p", "/usr/share/kova/shell", "ipc", "call", "kova", "toggleDrawer"});
  }

  if (op == "lock") {
    if (!hasCommand("qs")) {
      warn("quickshell (qs) is not installed");
      return 1;
    }
    return runCommand({"qs", "-p", "/usr/share/kova/shell", "ipc", "call", "kova", "lock"});
  }

  printHelp();
  return 1;
}
