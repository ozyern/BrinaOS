/*
 * Adjustable torch brightness for SM8350 devices (OnePlus 9 / 9 Pro).
 *
 * Oplus' sendextcamcmd service asks camera.qcom.so for
 * OplusTurnOnTorchWithStrengthLevel/OplusGetTorchStrengthLevel. The SM8350
 * camera HAL has neither, so the torch slider did nothing. patch_torch_strength.py
 * points the service at this library instead. It turns the torch on through the
 * camera HAL as usual, then sets the current of the two torch LEDs.
 *
 * Needs write access to the LEDs: chown cameraserver, see patch_torch_strength.py.
 *
 * Build (NDK r27):
 *   aarch64-linux-android30-clang -shared -fPIC -O2 -Wall -Wextra -s \
 *     -Wl,-soname,libbrinatorch.so -Wl,-z,nodelete -Wl,-z,max-page-size=4096 \
 *     -o libbrinatorch.so brinatorch.c -llog -ldl
 */
#include <android/log.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define LOG(prio, ...) __android_log_print(ANDROID_LOG_##prio, "BrinaTorch", __VA_ARGS__)
#define EXPORT __attribute__((visibility("default"), used))
#define LED "/sys/class/leds/led:"

/* mA per LED. The HAL's own torch is 80 mA, which is defaultStrengthLevel (3). */
static const int kLevelMa[] = {25, 50, 80, 120};
#define LEVELS ((int)(sizeof(kLevelMa) / sizeof(kLevelMa[0])))

/* camera_module_t, 64-bit (hardware/camera_common.h) */
struct camera_module {
    uint8_t common[248]; /* hw_module_t */
    void *get_number_of_cameras, *get_camera_info, *set_callbacks;
    void *get_vendor_tag_ops, *open_legacy;
    int (*set_torch_mode)(const char *id, bool on);
};
_Static_assert(offsetof(struct camera_module, set_torch_mode) == 288, "camera_module layout");

static const struct camera_module *hal;
__attribute__((visibility("hidden"), used)) void *real_preconfig;

static long no_preconfig(void) { return -ENOSYS; }

__attribute__((constructor)) static void init(void) {
    real_preconfig = (void *)no_preconfig;
    void *h = dlopen("/vendor/lib64/hw/camera.qcom.so", RTLD_NOW);
    if (!h) {
        LOG(ERROR, "camera HAL: %s", dlerror());
        return;
    }
    hal = dlsym(h, "HMI");
    void *p = dlsym(h, "CamxPreconfig");
    if (p) real_preconfig = p;
}

/* The service also looks up CamxPreconfig here: jump to the HAL's own,
 * leaving every argument register untouched. */
__asm__(".text\n.global CamxPreconfig\n.type CamxPreconfig, %function\n"
        "CamxPreconfig:\n  bti c\n  adrp x16, real_preconfig\n"
        "  ldr x16, [x16, :lo12:real_preconfig]\n  br x16\n"
        ".size CamxPreconfig, .-CamxPreconfig\n");

static int read_led(const char *name) {
    char path[64], buf[16] = "";
    snprintf(path, sizeof(path), LED "%s/brightness", name);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -errno;
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    return n > 0 ? atoi(buf) : -EIO;
}

/* Never called with 0: writing 0 to an LED node removes its trigger. */
static int write_led(const char *name, int ma) {
    char path[64], buf[16];
    snprintf(path, sizeof(path), LED "%s/brightness", name);
    int fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return -errno;
    int len = snprintf(buf, sizeof(buf), "%d", ma);
    int rc = write(fd, buf, len) == len ? 0 : -errno;
    close(fd);
    return rc;
}

EXPORT int OplusTurnOnTorchWithStrengthLevel(const char *id, int level) {
    if (!id || level < 1) return -EINVAL;
    if (level > LEVELS) level = LEVELS;
    if (!hal || !hal->set_torch_mode) return -ENOSYS;
    /* switch_2 drives both torch LEDs; it is nonzero while the torch is on. */
    if (read_led("switch_2") <= 0) {
        int rc = hal->set_torch_mode(id, true);
        if (rc) {
            LOG(ERROR, "set_torch_mode(%s): %d", id, rc);
            return rc;
        }
    }
    int ma = kLevelMa[level - 1];
    int a = write_led("torch_0", ma), b = write_led("torch_1", ma);
    /* The torch is on either way, only at the HAL's brightness. */
    if (a || b) LOG(ERROR, "level %d: %s", level, strerror(a ? -a : -b));
    else LOG(INFO, "camera %s level %d: %d mA", id, level, ma);
    return 0;
}

EXPORT int OplusGetTorchStrengthLevel(const char *id, int *level) {
    if (!id) return -EINVAL;
    if (level) { /* the service passes NULL */
        int ma = read_led("torch_0"), i = 0;
        while (i < LEVELS - 1 && kLevelMa[i] < ma) i++;
        *level = i + 1;
    }
    return 0;
}
