// Android NDK, arm64. The supervisor owns the service transition and rollback.
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/system_properties.h>
#include <time.h>
#include <unistd.h>

#define DATA "/data/adb/baa_unlock"
#define BAT "/sys/class/power_supply/battery/"
#define SMART "/sys/class/xm_power/charger/smart_charge/"
#define FG "/sys/class/xm_power/fuelgauge/strategy_fg/"

enum { CHECK_MS = 5000, SAMPLE_MS = 60000, MAX_LOG = 1024 * 1024 };

static long long now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec * 1000LL + ts.tv_nsec / 1000000;
}

static bool read_fd(int fd, char *value, size_t size) {
    ssize_t n = pread(fd, value, size - 1, 0);
    if (n <= 0 || n == (ssize_t)size - 1) return false;
    value[n] = 0;
    value[strcspn(value, "\r\n")] = 0;
    return value[0] != 0;
}

static bool read_node(const char *path, char *value, size_t size) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return false;
    bool ok = read_fd(fd, value, size);
    close(fd);
    return ok;
}

static bool equals(const char *path, const char *expected) {
    char value[64];
    return read_node(path, value, sizeof(value)) && strcmp(value, expected) == 0;
}

static bool property_is(const char *name, const char *expected) {
    char value[PROP_VALUE_MAX] = {0};
    __system_property_get(name, value);
    return strcmp(value, expected) == 0;
}

static const char *check(int temp_fd, int status_fd, bool watching) {
    if (access(DATA "/disable", F_OK) == 0 || access("disable", F_OK) == 0 ||
        access("remove", F_OK) == 0 || access("module.prop", F_OK) != 0)
        return "module inactive";
    if (watching && !property_is("init.svc.batteryantiaging", "stopped"))
        return "service changed";
    if (property_is("init.svc.BAA-charger", "running")) return "charger mode";
    char text[64], *end;
    if (!read_fd(temp_fd, text, sizeof(text))) return "temperature unavailable";
    long temp = strtol(text, &end, 10);
    if (*end || temp < 150 || temp >= 400) return "temperature guard";
    if (!read_fd(status_fd, text, sizeof(text)) ||
        (strcmp(text, "Charging") && strcmp(text, "Discharging") &&
         strcmp(text, "Full") && strcmp(text, "Not charging"))) return "unknown status";
    if (!equals(BAT "health", "Good")) return "battery health";
    const char *nodes[] = { SMART "smart_fv", SMART "smart_batt",
                            SMART "batt_safe_lvl", SMART "batt_safe_vlim" };
    for (size_t i = 0; i < sizeof(nodes) / sizeof(nodes[0]); ++i)
        if (!equals(nodes[i], "0")) return nodes[i];
    return NULL;
}

static void sample(void) {
    const char *paths[] = { BAT "status", BAT "temp", BAT "capacity", FG "raw_soc",
                            BAT "charge_full", BAT "charge_counter", BAT "voltage_now",
                            BAT "current_now", SMART "smart_fv", SMART "smart_batt" };
    FILE *out = fopen(DATA "/samples.csv", "a");
    if (!out) return;
    if (fseek(out, 0, SEEK_END) || ftell(out) < 0) {
        fclose(out);
        return;
    }
    if (ftell(out) == 0)
        fputs("epoch,status,temp_dC,soc,raw,full_uAh,counter_uAh,voltage_uV,current_uA,fv,batt\n", out);
    if (ftell(out) < MAX_LOG) {
        fprintf(out, "%lld", (long long)time(NULL));
        for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]); ++i) {
            char text[64];
            fprintf(out, ",%s", read_node(paths[i], text, sizeof(text)) ? text : "");
        }
        fputc('\n', out);
    }
    fclose(out);
}

#include "measure.h"

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "record")) return record_capacity();
    if (argc == 2 && !strcmp(argv[1], "thermal-event"))
        return measuring() && record_row("temperature guard") ? 0 : 1;
    bool watching = argc == 2 && !strcmp(argv[1], "watch");
    if (!watching && (argc != 2 || strcmp(argv[1], "check"))) return 2;
    int temp = open(BAT "temp", O_RDONLY | O_CLOEXEC);
    int status = open(BAT "status", O_RDONLY | O_CLOEXEC);
    int control = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    unsigned mask = IN_CREATE | IN_DELETE | IN_MOVED_TO | IN_MOVE_SELF | IN_DELETE_SELF;
    if (control >= 0) {
        inotify_add_watch(control, DATA, mask);
        inotify_add_watch(control, ".", mask);
    }
    struct pollfd fds[] = {{control, POLLIN, 0}, {temp, POLLPRI, 0}, {status, POLLPRI, 0}};
    long long next_sample = 0;
    for (;;) {
        const char *reason = check(temp, status, watching);
        if (reason) {
            puts(reason);
            return 1;
        }
        if (!watching) return 0;
        if (access(DATA "/debug", F_OK) == 0 && now_ms() >= next_sample) {
            sample();
            next_sample = now_ms() + SAMPLE_MS;
        }
        // Some kernels never notify sysfs changes. Keep a non-waking safety timeout.
        long long start = now_ms();
        int ready = poll(fds, 3, CHECK_MS);
        if (ready < 0 && errno != EINTR) return 2;
        if (ready > 0 && (fds[0].revents & POLLIN)) {
            char events[4096];
            if (read(control, events, sizeof(events)) < 0 && errno != EAGAIN) return 2;
        }
        if ((fds[0].revents | fds[1].revents | fds[2].revents) & (POLLNVAL | POLLHUP)) return 2;
        // Coalesce noisy driver notifications without spinning.
        long long elapsed = now_ms() - start;
        if (ready > 0 && elapsed < 500) poll(NULL, 0, (int)(500 - elapsed));
    }
}
