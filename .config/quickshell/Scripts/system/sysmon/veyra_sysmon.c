/*
 * veyra-sysmon — Lightweight zero-dependency C telemetry helper for Veyra Quickshell.
 *
 * Replaces repeated Python process scanning and lock-screen polling with a single
 * ~35 KB C binary (~1.5 MB RSS, <1 ms startup, pure POSIX libc).
 *
 * Modes:
 *   --island [--once]          Full telemetry JSON lines (SysMonPanel schema)
 *   --gpu-only [--once]        GPU-only JSON lines (GamingBar; zero /proc scan)
 *   --lock [interval_ms] [--once]  Lock-screen CPU/RAM/uptime JSON lines
 *
 * Build:
 *   gcc -O2 -Wall -Wextra -o veyra-sysmon veyra_sysmon.c
 */

#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t g_stop = 0;

static void handle_signal(int sig) {
    (void)sig;
    g_stop = 1;
}

static void sleep_ms(long ms) {
    if (ms <= 0 || g_stop) return;
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (ms % 1000) * 1000000L;
    while (nanosleep(&ts, &ts) == -1 && errno == EINTR) {
        if (g_stop) break;
    }
}

static double monotonic_sec(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}

static bool read_small_file(const char *path, char *buf, size_t size) {
    FILE *f = fopen(path, "r");
    if (!f) return false;
    size_t n = fread(buf, 1, size - 1, f);
    fclose(f);
    buf[n] = '\0';
    while (n > 0 && (buf[n - 1] == '\n' || buf[n - 1] == '\r' || buf[n - 1] == ' ' || buf[n - 1] == '\t')) {
        buf[--n] = '\0';
    }
    return n > 0;
}

static void print_json_escaped(const char *s) {
    putchar('"');
    for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
        if (*p == '"') {
            fputs("\\\"", stdout);
        } else if (*p == '\\') {
            fputs("\\\\", stdout);
        } else if (*p < 0x20) {
            printf("\\u%04x", *p);
        } else {
            putchar(*p);
        }
    }
    putchar('"');
}

/* ── CPU ticks ─────────────────────────────────────────────────────────────── */

typedef struct {
    unsigned long long total;
    unsigned long long idle;
} CpuSample;

static bool read_cpu_ticks(CpuSample *out) {
    FILE *f = fopen("/proc/stat", "r");
    if (!f) return false;
    char line[512];
    bool ok = false;
    if (fgets(line, sizeof(line), f)) {
        unsigned long long v[8] = {0};
        int n = sscanf(line, "cpu %llu %llu %llu %llu %llu %llu %llu %llu",
                       &v[0], &v[1], &v[2], &v[3], &v[4], &v[5], &v[6], &v[7]);
        if (n >= 4) {
            unsigned long long tot = 0;
            for (int i = 0; i < n; i++) tot += v[i];
            out->total = tot;
            out->idle = v[3] + (n >= 5 ? v[4] : 0);
            ok = true;
        }
    }
    fclose(f);
    return ok;
}

/* ── Memory & Swap ─────────────────────────────────────────────────────────── */

typedef struct {
    long mem_total_kb;
    long mem_avail_kb;
    long swap_total_kb;
    long swap_free_kb;
} MemInfo;

static bool read_meminfo(MemInfo *m) {
    memset(m, 0, sizeof(*m));
    FILE *f = fopen("/proc/meminfo", "r");
    if (!f) return false;
    char line[256];
    int found = 0;
    while (fgets(line, sizeof(line), f)) {
        long val = 0;
        if (sscanf(line, "MemTotal: %ld kB", &val) == 1) {
            m->mem_total_kb = val;
            found++;
        } else if (sscanf(line, "MemAvailable: %ld kB", &val) == 1) {
            m->mem_avail_kb = val;
            found++;
        } else if (sscanf(line, "SwapTotal: %ld kB", &val) == 1) {
            m->swap_total_kb = val;
            found++;
        } else if (sscanf(line, "SwapFree: %ld kB", &val) == 1) {
            m->swap_free_kb = val;
            found++;
        }
        if (found >= 4) break;
    }
    fclose(f);
    return m->mem_total_kb > 0;
}

/* ── Network RX / TX ───────────────────────────────────────────────────────── */

static void read_network(unsigned long long *rx_out, unsigned long long *tx_out) {
    *rx_out = 0;
    *tx_out = 0;
    FILE *f = fopen("/proc/net/dev", "r");
    if (!f) return;
    char line[512];
    int lineno = 0;
    while (fgets(line, sizeof(line), f)) {
        if (++lineno <= 2) continue;
        char *colon = strchr(line, ':');
        if (!colon) continue;
        *colon = '\0';
        char *name = line;
        while (*name == ' ' || *name == '\t') name++;
        if (strcmp(name, "lo") == 0 ||
            strncmp(name, "veth", 4) == 0 ||
            strncmp(name, "docker", 6) == 0 ||
            strncmp(name, "br-", 3) == 0) {
            continue;
        }
        unsigned long long rx = 0, tx = 0, d = 0;
        int n = sscanf(colon + 1, "%llu %llu %llu %llu %llu %llu %llu %llu %llu",
                       &rx, &d, &d, &d, &d, &d, &d, &d, &tx);
        if (n == 9) {
            *rx_out += rx;
            *tx_out += tx;
        }
    }
    fclose(f);
}

/* ── CPU Temperature ───────────────────────────────────────────────────────── */

static bool read_cpu_temp(int *temp_c) {
    char path[PATH_MAX];
    char buf[128];

    DIR *dir = opendir("/sys/class/hwmon");
    if (dir) {
        struct dirent *ent;
        while ((ent = readdir(dir)) != NULL) {
            if (strncmp(ent->d_name, "hwmon", 5) != 0) continue;
            snprintf(path, sizeof(path), "/sys/class/hwmon/%s/name", ent->d_name);
            if (!read_small_file(path, buf, sizeof(buf))) continue;
            if (strcmp(buf, "coretemp") == 0 ||
                strcmp(buf, "k10temp") == 0 ||
                strcmp(buf, "zenpower") == 0) {
                snprintf(path, sizeof(path), "/sys/class/hwmon/%s/temp1_input", ent->d_name);
                if (read_small_file(path, buf, sizeof(buf))) {
                    long milli = strtol(buf, NULL, 10);
                    if (milli > 0) {
                        *temp_c = (int)((milli + 500) / 1000);
                        closedir(dir);
                        return true;
                    }
                }
            }
        }
        closedir(dir);
    }

    dir = opendir("/sys/class/thermal");
    if (dir) {
        struct dirent *ent;
        while ((ent = readdir(dir)) != NULL) {
            if (strncmp(ent->d_name, "thermal_zone", 12) != 0) continue;
            snprintf(path, sizeof(path), "/sys/class/thermal/%s/type", ent->d_name);
            if (!read_small_file(path, buf, sizeof(buf))) continue;
            if (strcmp(buf, "x86_pkg_temp") == 0 ||
                strcmp(buf, "cpu-thermal") == 0 ||
                strcmp(buf, "Tctl") == 0 ||
                strcmp(buf, "acpitz") == 0) {
                snprintf(path, sizeof(path), "/sys/class/thermal/%s/temp", ent->d_name);
                if (read_small_file(path, buf, sizeof(buf))) {
                    long milli = strtol(buf, NULL, 10);
                    if (milli > 0) {
                        *temp_c = (int)((milli + 500) / 1000);
                        closedir(dir);
                        return true;
                    }
                }
            }
        }
        closedir(dir);
    }

    return false;
}

/* ── Disk & Uptime ─────────────────────────────────────────────────────────── */

static bool read_disk_mib(unsigned long long *used_mib, unsigned long long *total_mib) {
    const char *home = getenv("HOME");
    if (!home || !*home) home = "/";
    struct statvfs st;
    if (statvfs(home, &st) != 0) return false;
    unsigned long long frsize = st.f_frsize ? (unsigned long long)st.f_frsize : (unsigned long long)st.f_bsize;
    unsigned long long total = (unsigned long long)st.f_blocks * frsize;
    unsigned long long free_b = (unsigned long long)st.f_bfree * frsize;
    unsigned long long used = total > free_b ? total - free_b : 0;
    *used_mib = used / (1024ULL * 1024ULL);
    *total_mib = total / (1024ULL * 1024ULL);
    return true;
}

static long read_uptime_sec(void) {
    char buf[128];
    if (!read_small_file("/proc/uptime", buf, sizeof(buf))) return 0;
    double up = strtod(buf, NULL);
    return up > 0 ? (long)up : 0;
}

static void format_uptime_short(long seconds, char *out, size_t out_sz) {
    if (seconds < 0) seconds = 0;
    long days = seconds / 86400;
    long rem = seconds % 86400;
    long hours = rem / 3600;
    long mins = (rem % 3600) / 60;
    if (days > 0) {
        snprintf(out, out_sz, "%ldd %ldh", days, hours);
    } else if (hours > 0) {
        snprintf(out, out_sz, "%ldh %ldm", hours, mins);
    } else {
        snprintf(out, out_sz, "%ldm", mins);
    }
}

/* ── GPU Telemetry (NVIDIA runtime-PM safe + AMD sysfs) ────────────────────── */

typedef enum { GPU_NONE = 0, GPU_NVIDIA = 1, GPU_AMD = 2 } GpuVendor;

typedef struct {
    bool valid;
    bool active;
    int util;
    bool has_temp;
    int temp;
    int mem_used;
    int mem_total;
} GpuReading;

static GpuVendor discover_gpu(char *dev_path, size_t dev_sz) {
    DIR *dir = opendir("/sys/bus/pci/devices");
    if (!dir) return GPU_NONE;

    char p[PATH_MAX];
    char vendor[32], cls[32], vram_buf[64];
    char best_amd[PATH_MAX] = {0};
    long long best_amd_vram = -1;

    struct dirent *ent;
    while ((ent = readdir(dir)) != NULL) {
        if (ent->d_name[0] == '.') continue;
        snprintf(p, sizeof(p), "/sys/bus/pci/devices/%s/vendor", ent->d_name);
        if (!read_small_file(p, vendor, sizeof(vendor))) continue;
        snprintf(p, sizeof(p), "/sys/bus/pci/devices/%s/class", ent->d_name);
        if (!read_small_file(p, cls, sizeof(cls))) continue;
        if (strncmp(cls, "0x03", 4) != 0) continue;

        if (strcmp(vendor, "0x10de") == 0) {
            snprintf(dev_path, dev_sz, "/sys/bus/pci/devices/%s", ent->d_name);
            closedir(dir);
            return GPU_NVIDIA;
        }
        if (strcmp(vendor, "0x1002") == 0) {
            char busy_p[PATH_MAX], vram_p[PATH_MAX];
            snprintf(busy_p, sizeof(busy_p), "/sys/bus/pci/devices/%s/gpu_busy_percent", ent->d_name);
            snprintf(vram_p, sizeof(vram_p), "/sys/bus/pci/devices/%s/mem_info_vram_total", ent->d_name);
            if (access(busy_p, F_OK) != 0 && access(vram_p, F_OK) != 0) continue;
            long long vram = 0;
            if (read_small_file(vram_p, vram_buf, sizeof(vram_buf))) {
                vram = strtoll(vram_buf, NULL, 10);
            }
            if (vram > best_amd_vram) {
                best_amd_vram = vram;
                snprintf(best_amd, sizeof(best_amd), "/sys/bus/pci/devices/%s", ent->d_name);
            }
        }
    }
    closedir(dir);

    if (best_amd[0]) {
        snprintf(dev_path, dev_sz, "%s", best_amd);
        return GPU_AMD;
    }
    return GPU_NONE;
}

static bool query_amd_gpu(const char *dev_path, GpuReading *out) {
    memset(out, 0, sizeof(*out));
    char p[PATH_MAX], buf[128];
    bool has_util = false, has_total = false;

    snprintf(p, sizeof(p), "%s/gpu_busy_percent", dev_path);
    if (read_small_file(p, buf, sizeof(buf))) {
        out->util = (int)strtol(buf, NULL, 10);
        has_util = true;
    }
    snprintf(p, sizeof(p), "%s/mem_info_vram_used", dev_path);
    if (read_small_file(p, buf, sizeof(buf))) {
        long long bytes = strtoll(buf, NULL, 10);
        out->mem_used = (int)((bytes + 524288LL) / 1048576LL);
    }
    snprintf(p, sizeof(p), "%s/mem_info_vram_total", dev_path);
    if (read_small_file(p, buf, sizeof(buf))) {
        long long bytes = strtoll(buf, NULL, 10);
        out->mem_total = (int)((bytes + 524288LL) / 1048576LL);
        has_total = true;
    }
    if (!has_util && !has_total) return false;

    snprintf(p, sizeof(p), "%s/hwmon", dev_path);
    DIR *dir = opendir(p);
    if (dir) {
        struct dirent *ent;
        while ((ent = readdir(dir)) != NULL) {
            if (strncmp(ent->d_name, "hwmon", 5) != 0) continue;
            snprintf(p, sizeof(p), "%s/hwmon/%s/temp1_input", dev_path, ent->d_name);
            if (read_small_file(p, buf, sizeof(buf))) {
                long milli = strtol(buf, NULL, 10);
                if (milli > 0) {
                    out->temp = (int)((milli + 500) / 1000);
                    out->has_temp = true;
                    break;
                }
            }
        }
        closedir(dir);
    }

    out->valid = true;
    out->active = true;
    return true;
}

static bool parse_optional_int(const char *tok, int *out) {
    while (*tok == ' ' || *tok == '\t') tok++;
    if (!*tok || *tok == '[') return false;
    char *endp = NULL;
    long v = strtol(tok, &endp, 10);
    if (endp == tok) return false;
    *out = (int)v;
    return true;
}

static bool query_nvidia_gpu(GpuReading *out) {
    memset(out, 0, sizeof(*out));
    FILE *fp = popen(
        "timeout -k 1 2 nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total "
        "--format=csv,noheader,nounits 2>/dev/null",
        "r");
    if (!fp) return false;
    char line[256];
    bool ok = false;
    if (fgets(line, sizeof(line), fp)) {
        char *saveptr = NULL;
        char *tok_u = strtok_r(line, ",\r\n", &saveptr);
        char *tok_t = strtok_r(NULL, ",\r\n", &saveptr);
        char *tok_mu = strtok_r(NULL, ",\r\n", &saveptr);
        char *tok_mt = strtok_r(NULL, ",\r\n", &saveptr);
        if (tok_u && tok_t && tok_mu && tok_mt) {
            bool has_u = parse_optional_int(tok_u, &out->util);
            bool has_t = parse_optional_int(tok_t, &out->temp);
            bool has_mu = parse_optional_int(tok_mu, &out->mem_used);
            bool has_mt = parse_optional_int(tok_mt, &out->mem_total);
            if (has_u || has_t || has_mu || has_mt) {
                out->valid = true;
                out->active = true;
                out->has_temp = has_t;
                ok = true;
            }
        }
    }
    pclose(fp);
    return ok;
}

static void sample_gpu(GpuVendor vendor, const char *dev_path, GpuReading *gpu) {
    if (vendor == GPU_NONE) {
        gpu->valid = false;
        return;
    }
    char status_path[PATH_MAX], status_buf[64];
    snprintf(status_path, sizeof(status_path), "%s/power/runtime_status", dev_path);
    if (read_small_file(status_path, status_buf, sizeof(status_buf)) &&
        strcmp(status_buf, "active") != 0) {
        gpu->valid = true;
        gpu->active = false;
        return;
    }
    if (vendor == GPU_NVIDIA) {
        if (!query_nvidia_gpu(gpu)) gpu->valid = false;
    } else {
        if (!query_amd_gpu(dev_path, gpu)) gpu->valid = false;
    }
}

static void print_gpu_json(const GpuReading *gpu) {
    if (!gpu->valid) {
        fputs("null", stdout);
        return;
    }
    if (!gpu->active) {
        fputs("{\"state\":\"off\"}", stdout);
        return;
    }
    printf("{\"state\":\"on\",\"util\":%d,\"temp\":", gpu->util);
    if (gpu->has_temp) {
        printf("%d", gpu->temp);
    } else {
        fputs("null", stdout);
    }
    printf(",\"memUsed\":%d,\"memTotal\":%d}", gpu->mem_used, gpu->mem_total);
}

/* ── Top Processes Snapshot (/proc scan in pure C) ─────────────────────────── */

typedef struct {
    int pid;
    char name[24];
    unsigned long long ticks;
    long rss_kb;
} ProcEntry;

typedef struct {
    ProcEntry *items;
    size_t count;
    size_t cap;
} ProcList;

typedef struct {
    int pid;
    char name[24];
    double cpu_pct;
    double mem_pct;
} TopProc;

static void proc_list_free(ProcList *pl) {
    free(pl->items);
    pl->items = NULL;
    pl->count = 0;
    pl->cap = 0;
}

static int cmp_proc_pid(const void *a, const void *b) {
    const ProcEntry *pa = (const ProcEntry *)a;
    const ProcEntry *pb = (const ProcEntry *)b;
    return (pa->pid > pb->pid) - (pa->pid < pb->pid);
}

static int cmp_top_cpu_desc(const void *a, const void *b) {
    const TopProc *ta = (const TopProc *)a;
    const TopProc *tb = (const TopProc *)b;
    if (tb->cpu_pct > ta->cpu_pct) return 1;
    if (tb->cpu_pct < ta->cpu_pct) return -1;
    return (tb->mem_pct > ta->mem_pct) - (tb->mem_pct < ta->mem_pct);
}

static void take_proc_snapshot(ProcList *out, long page_kb) {
    out->count = 0;
    DIR *dir = opendir("/proc");
    if (!dir) return;

    char path[64], buf[1024];
    struct dirent *ent;
    while ((ent = readdir(dir)) != NULL) {
        if (!isdigit((unsigned char)ent->d_name[0])) continue;
        char *endp = NULL;
        long pid = strtol(ent->d_name, &endp, 10);
        if (!endp || *endp != '\0' || pid <= 0) continue;

        snprintf(path, sizeof(path), "/proc/%ld/stat", pid);
        if (!read_small_file(path, buf, sizeof(buf))) continue;

        char *open_p = strchr(buf, '(');
        char *close_p = strrchr(buf, ')');
        if (!open_p || !close_p || close_p <= open_p) continue;

        /* Parse fields after ") ": utime (14 -> #12), stime (15 -> #13), rss (24 -> #22). */
        char *p = close_p + 1;
        int field = 0;
        unsigned long long utime = 0, stime = 0;
        long rss_pages = 0;
        while (*p && field < 22) {
            while (*p == ' ') p++;
            if (!*p) break;
            field++;
            if (field == 12) {
                utime = strtoull(p, &p, 10);
            } else if (field == 13) {
                stime = strtoull(p, &p, 10);
            } else if (field == 22) {
                rss_pages = strtol(p, &p, 10);
            } else {
                while (*p && *p != ' ') p++;
            }
        }
        if (field < 22) continue;

        long rss_kb = rss_pages > 0 ? (rss_pages * page_kb) : 0;

        if (out->count == out->cap) {
            size_t new_cap = out->cap ? out->cap * 2 : 256;
            ProcEntry *ni = realloc(out->items, new_cap * sizeof(ProcEntry));
            if (!ni) break;
            out->items = ni;
            out->cap = new_cap;
        }
        ProcEntry *e = &out->items[out->count++];
        e->pid = (int)pid;
        size_t nlen = (size_t)(close_p - (open_p + 1));
        if (nlen > 22) nlen = 22;
        memcpy(e->name, open_p + 1, nlen);
        e->name[nlen] = '\0';
        e->ticks = utime + stime;
        e->rss_kb = rss_kb;
    }
    closedir(dir);

    if (out->count > 1) {
        qsort(out->items, out->count, sizeof(ProcEntry), cmp_proc_pid);
    }
}

static size_t compute_top_procs(
    const ProcList *prev,
    const ProcList *curr,
    unsigned long long total_cpu_delta,
    long total_mem_kb,
    TopProc *top_out,
    size_t limit
) {
    if (curr->count == 0 || prev->count == 0) return 0;
    TopProc *all = malloc(curr->count * sizeof(TopProc));
    if (!all) return 0;

    double cpu_div = (double)(total_cpu_delta > 0 ? total_cpu_delta : 1ULL);
    double mem_div = (double)(total_mem_kb > 0 ? total_mem_kb : 1L);

    size_t i = 0, j = 0, n = 0;
    while (i < prev->count && j < curr->count) {
        if (prev->items[i].pid < curr->items[j].pid) {
            i++;
        } else if (prev->items[i].pid > curr->items[j].pid) {
            j++;
        } else {
            unsigned long long dt = curr->items[j].ticks >= prev->items[i].ticks
                ? (curr->items[j].ticks - prev->items[i].ticks)
                : 0ULL;
            all[n].pid = curr->items[j].pid;
            memcpy(all[n].name, curr->items[j].name, sizeof(all[n].name));
            all[n].cpu_pct = 100.0 * (double)dt / cpu_div;
            all[n].mem_pct = 100.0 * (double)curr->items[j].rss_kb / mem_div;
            n++;
            i++;
            j++;
        }
    }

    if (n > 1) {
        qsort(all, n, sizeof(TopProc), cmp_top_cpu_desc);
    }
    size_t take = n < limit ? n : limit;
    memcpy(top_out, all, take * sizeof(TopProc));
    free(all);
    return take;
}

/* ── Modes ─────────────────────────────────────────────────────────────────── */

static int run_gpu_only(bool once) {
    char dev_path[PATH_MAX] = {0};
    GpuVendor vendor = discover_gpu(dev_path, sizeof(dev_path));
    GpuReading gpu = {0};

    while (!g_stop) {
        sample_gpu(vendor, dev_path, &gpu);
        fputs("{\"gpu\":", stdout);
        print_gpu_json(&gpu);
        fputs("}\n", stdout);
        if (fflush(stdout) != 0 || ferror(stdout)) break;
        if (once) break;
        sleep_ms(1500);
    }
    return 0;
}

static int run_lock(long interval_ms, bool once) {
    if (interval_ms < 1000) interval_ms = 1000;
    if (interval_ms > 60000) interval_ms = 60000;

    CpuSample prev = {0}, curr = {0};
    read_cpu_ticks(&prev);
    if (once) {
        sleep_ms(200);
    }

    bool first = !once;
    while (!g_stop) {
        read_cpu_ticks(&curr);
        double usage = 0.0;
        if (!first && curr.total > prev.total) {
            unsigned long long dt = curr.total - prev.total;
            unsigned long long di = curr.idle >= prev.idle ? (curr.idle - prev.idle) : 0;
            usage = 100.0 * (double)(dt > di ? dt - di : 0) / (double)dt;
            if (usage < 0.0) usage = 0.0;
            if (usage > 100.0) usage = 100.0;
        }
        first = false;
        prev = curr;

        MemInfo mem;
        double used_gb = 0.0, total_gb = 0.0;
        if (read_meminfo(&mem) && mem.mem_total_kb > 0) {
            long used_kb = mem.mem_total_kb > mem.mem_avail_kb ? (mem.mem_total_kb - mem.mem_avail_kb) : 0;
            used_gb = (double)used_kb / (1024.0 * 1024.0);
            total_gb = (double)mem.mem_total_kb / (1024.0 * 1024.0);
        }

        char up_str[64];
        format_uptime_short(read_uptime_sec(), up_str, sizeof(up_str));

        printf("{\"system\":{\"cpu_usage\":%.1f,\"mem_used_gb\":%.1f,\"mem_total_gb\":%.1f,\"uptime\":",
               usage, used_gb, total_gb);
        print_json_escaped(up_str);
        fputs("}}\n", stdout);
        if (fflush(stdout) != 0 || ferror(stdout)) break;
        if (once) break;
        sleep_ms(interval_ms);
    }
    return 0;
}

static int run_island(bool once) {
    long page_kb = sysconf(_SC_PAGESIZE) / 1024;
    if (page_kb <= 0) page_kb = 4;

    char dev_path[PATH_MAX] = {0};
    GpuVendor vendor = discover_gpu(dev_path, sizeof(dev_path));
    GpuReading gpu = {0};
    double gpu_at = 0.0;

    CpuSample c1 = {0}, c2 = {0};
    unsigned long long rx1 = 0, tx1 = 0, rx2 = 0, tx2 = 0;
    read_cpu_ticks(&c1);
    read_network(&rx1, &tx1);
    double n1 = monotonic_sec();

    ProcList prev_procs = {0}, curr_procs = {0};
    take_proc_snapshot(&prev_procs, page_kb);
    unsigned long long prev_proc_cpu = c1.total;
    double proc_at = 0.0;
    TopProc top[5];
    size_t top_n = 0;

    sleep_ms(200);

    while (!g_stop) {
        read_cpu_ticks(&c2);
        read_network(&rx2, &tx2);
        double n2 = monotonic_sec();
        unsigned long long dt = c2.total >= c1.total ? (c2.total - c1.total) : 0;
        unsigned long long di = c2.idle >= c1.idle ? (c2.idle - c1.idle) : 0;
        double elapsed = n2 - n1;
        if (elapsed < 0.001) elapsed = 0.001;

        if (vendor != GPU_NONE && (!gpu.valid || !gpu.active || (n2 - gpu_at) >= 1.0)) {
            sample_gpu(vendor, dev_path, &gpu);
            gpu_at = n2;
        }

        MemInfo mem;
        long ram_used = 0, ram_total = 0, swap_used = 0, swap_total = 0;
        if (read_meminfo(&mem)) {
            ram_total = mem.mem_total_kb / 1024;
            ram_used = (mem.mem_total_kb > mem.mem_avail_kb ? (mem.mem_total_kb - mem.mem_avail_kb) : 0) / 1024;
            swap_total = mem.swap_total_kb / 1024;
            swap_used = (mem.swap_total_kb > mem.swap_free_kb ? (mem.swap_total_kb - mem.swap_free_kb) : 0) / 1024;
        }

        unsigned long long disk_used = 0, disk_total = 0;
        bool has_disk = read_disk_mib(&disk_used, &disk_total);

        if (once || (n2 - proc_at) >= 2.0) {
            take_proc_snapshot(&curr_procs, page_kb);
            unsigned long long proc_dt = c2.total >= prev_proc_cpu ? (c2.total - prev_proc_cpu) : 0;
            top_n = compute_top_procs(&prev_procs, &curr_procs, proc_dt, mem.mem_total_kb, top, 5);
            ProcList tmp = prev_procs;
            prev_procs = curr_procs;
            curr_procs = tmp;
            prev_proc_cpu = c2.total;
            proc_at = n2;
        }

        int cpu_pct = dt > 0 ? (int)((100ULL * (dt > di ? dt - di : 0) + dt / 2) / dt) : 0;
        if (cpu_pct < 0) cpu_pct = 0;
        if (cpu_pct > 100) cpu_pct = 100;

        int temp_c = 0;
        bool has_temp = read_cpu_temp(&temp_c);

        double load[3] = {0};
        int nload = getloadavg(load, 3);

        double rx_rate = (rx2 >= rx1 ? (double)(rx2 - rx1) : 0.0) / elapsed;
        double tx_rate = (tx2 >= tx1 ? (double)(tx2 - tx1) : 0.0) / elapsed;

        printf("{\"cpu\":%d,\"cpuTemp\":", cpu_pct);
        if (has_temp) printf("%d", temp_c); else fputs("null", stdout);
        printf(",\"ramUsed\":%ld,\"ramTotal\":%ld,\"swapUsed\":%ld,\"swapTotal\":%ld",
               ram_used, ram_total, swap_used, swap_total);
        if (has_disk) {
            printf(",\"diskUsed\":%llu,\"diskTotal\":%llu", disk_used, disk_total);
        } else {
            fputs(",\"diskUsed\":null,\"diskTotal\":null", stdout);
        }
        printf(",\"uptime\":%ld,\"load\":[", read_uptime_sec());
        for (int k = 0; k < nload; k++) {
            if (k > 0) putchar(',');
            printf("%.2f", load[k]);
        }
        fputs("],\"processes\":[", stdout);
        for (size_t k = 0; k < top_n; k++) {
            if (k > 0) putchar(',');
            printf("{\"pid\":%d,\"name\":", top[k].pid);
            print_json_escaped(top[k].name);
            printf(",\"cpu\":%.1f,\"mem\":%.1f}", top[k].cpu_pct, top[k].mem_pct);
        }
        printf("],\"rx\":%.1f,\"tx\":%.1f,\"gpu\":", rx_rate, tx_rate);
        print_gpu_json(&gpu);
        fputs("}\n", stdout);

        if (fflush(stdout) != 0 || ferror(stdout)) break;
        if (once) break;

        c1 = c2;
        rx1 = rx2;
        tx1 = tx2;
        n1 = n2;
        sleep_ms(1000);
    }

    proc_list_free(&prev_procs);
    proc_list_free(&curr_procs);
    return 0;
}

int main(int argc, char **argv) {
    signal(SIGPIPE, SIG_IGN);
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = handle_signal;
    sigemptyset(&sa.sa_mask);
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);

    bool once = false;
    const char *mode = "island";
    long lock_interval = 6000;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--once") == 0) {
            once = true;
        } else if (strcmp(argv[i], "--island") == 0) {
            mode = "island";
        } else if (strcmp(argv[i], "--gpu-only") == 0) {
            mode = "gpu-only";
        } else if (strcmp(argv[i], "--lock") == 0) {
            mode = "lock";
            if (i + 1 < argc && isdigit((unsigned char)argv[i + 1][0])) {
                lock_interval = strtol(argv[++i], NULL, 10);
            }
        }
    }

    if (strcmp(mode, "gpu-only") == 0) {
        return run_gpu_only(once);
    }
    if (strcmp(mode, "lock") == 0) {
        return run_lock(lock_interval, once);
    }
    return run_island(once);
}
