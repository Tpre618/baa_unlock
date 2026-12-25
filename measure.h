// Optional capacity study. Never holds the service supervisor's lock.
#include <sys/file.h>
#include <sys/stat.h>

#define MASTER "/sys/class/xm_power/fg_master/"
#define ENABLED DATA "/measure"
#define HISTORY DATA "/capacity.csv"

static bool measuring(void) {
    return access(ENABLED, F_OK) == 0 && access("module.prop", F_OK) == 0 &&
           access("disable", F_OK) != 0 && access("remove", F_OK) != 0;
}

static bool owned_pause(void) {
    char boot[64];
    return read_node("/proc/sys/kernel/random/boot_id", boot, sizeof(boot)) &&
           equals(DATA "/owner", boot) && property_is("init.svc.batteryantiaging", "stopped");
}

static bool record_row(const char *event) {
    const char *paths[] = { BAT "status", BAT "temp", BAT "capacity", FG "raw_soc",
        BAT "charge_full", BAT "charge_counter", BAT "voltage_now", BAT "current_now",
        MASTER "rm", MASTER "qmax", MASTER "fc", SMART "smart_fv", SMART "smart_batt",
        SMART "batt_safe_lvl", SMART "batt_safe_vlim", FG "fake_temp" };
    const char *mode = "unknown";
    if (property_is("init.svc.batteryantiaging", "running"))
        mode = access(DATA "/disable", F_OK) == 0 ? "stock" : "fallback";
    else if (owned_pause()) mode = "paused";
    FILE *out = fopen(HISTORY, "a");
    if (!out) return false;
    struct stat info;
    if (flock(fileno(out), LOCK_EX) || fstat(fileno(out), &info) ||
        info.st_size >= 8 * MAX_LOG) {
        fclose(out);
        return false;
    }
    if (!info.st_size)
        fputs("epoch,event,mode,status,temp_dC,soc,raw,fcc_uAh,counter_uAh,voltage_uV,current_uA,rm_uAh,qmax,fc,fv,batt,safe_lvl,safe_vlim,fake_temp\n", out);
    fprintf(out, "%lld,%s,%s", (long long)time(NULL), event, mode);
    for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]); ++i) {
        char text[64];
        fprintf(out, ",%s", read_node(paths[i], text, sizeof(text)) ? text : "");
    }
    fputc('\n', out);
    return fclose(out) == 0;
}

static int record_capacity(void) {
    int lock = open(DATA "/meter.lock", O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (lock < 0) return 1;
    if (flock(lock, LOCK_EX | LOCK_NB)) return errno == EWOULDBLOCK ? 0 : 1;
    int control = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    unsigned mask = IN_CREATE | IN_DELETE | IN_MOVED_TO | IN_MOVED_FROM | IN_DELETE_SELF;
    if (control < 0 || inotify_add_watch(control, DATA, mask) < 0 ||
        inotify_add_watch(control, ".", mask) < 0) return 1;
    struct pollfd fd = {control, POLLIN, 0};
    const char *event = "start";
    long long due = 0;
    while (measuring()) {
        if (event || now_ms() >= due) {
            if (!record_row(event ? event : "sample")) {
                puts("capacity recorder stopped: check storage and 8 MiB limit");
                return 1;
            }
            event = NULL;
            due = now_ms() + SAMPLE_MS;
        }
        long long wait = due - now_ms();
        if (wait <= 0) continue;
        int ready = poll(&fd, 1, (int)wait);
        if (ready < 0 && errno == EINTR) continue;
        if (ready < 0 || (fd.revents & (POLLHUP | POLLERR | POLLNVAL))) return 1;
        if (ready > 0) {
            char buf[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
            ssize_t n = read(control, buf, sizeof(buf));
            if (n < 0 && errno != EAGAIN && errno != EINTR) return 1;
            for (ssize_t pos = 0; pos < n;) {
                struct inotify_event *e = (struct inotify_event *)(buf + pos);
                if (e->len && !strcmp(e->name, "owner")) event = "transition";
                pos += sizeof(*e) + e->len;
            }
        }
    }
    return 0;
}
