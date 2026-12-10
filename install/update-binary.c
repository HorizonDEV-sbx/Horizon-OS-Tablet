/* Horizon OS Tablet — update-binary per TWRP (programma statico arm64).
 *
 * TWRP esegue META-INF/com/google/android/update-binary con: API FD ZIP. Gli strumenti dei TWRP cambiano
 * (shell senza /sbin/sh, mksh che non scrive su descrittori da 10 in su, unzip diversi): questo programma
 * non dipende da nessuno di loro. Scrive in /tmp lo script di installazione (install/horizon-install.sh,
 * incluso qui da horizon-install.h al momento della build)
 * e lo esegue con il busybox statico che porta con sé (busybox.h, da busybox-static di Ubuntu): così unzip,
 * sha256sum, dd e la shell sono gli stessi in ogni TWRP. Se busybox non parte, cerca una shell del TWRP. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>

#include "horizon-install.h" /* horizon_install_sh[], horizon_install_sh_len */
#include "busybox.h"         /* busybox_bin[], busybox_bin_len */

static int outfd = -1;

static void ui(const char *msg) {
    if (outfd >= 0) dprintf(outfd, "ui_print %s\nui_print\n", msg);
    fprintf(stderr, "%s\n", msg);
}

int main(int argc, char **argv) {
    if (argc > 2) outfd = atoi(argv[2]);
    const char *script = "/tmp/horizon-install.sh";
    int fd = open(script, O_WRONLY | O_CREAT | O_TRUNC, 0755);
    if (fd < 0 || write(fd, horizon_install_sh, horizon_install_sh_len) != (ssize_t)horizon_install_sh_len) {
        ui("ERRORE: non riesco a scrivere in /tmp. Il tablet non è stato toccato.");
        return 1;
    }
    close(fd);
    chmod(script, 0755);

    /* busybox in /tmp/horizon-bb, con i comandi che servono allo script (gli altri, come getprop e mke2fs,
       restano quelli del TWRP) */
    const char *bbdir = "/tmp/horizon-bb", *bb = "/tmp/horizon-bb/busybox";
    int have_bb = 0;
    mkdir(bbdir, 0755);
    fd = open(bb, O_WRONLY | O_CREAT | O_TRUNC, 0755);
    if (fd >= 0 && write(fd, busybox_bin, busybox_bin_len) == (ssize_t)busybox_bin_len) {
        close(fd);
        chmod(bb, 0755);
        static const char *applets[] = {"sh", "unzip", "sha256sum", "dd", "cut", "grep", "sync", "readlink",
                                        "blockdev", "basename", "dirname", "mount", "umount", "cat", "mkdir",
                                        "cp", "rm", "printf", "echo", "head", "tail", "stat", "ls", "blkid",
                                        "strings", "tr", "wc", NULL};
        char link[256];
        for (int i = 0; applets[i]; i++) {
            snprintf(link, sizeof link, "%s/%s", bbdir, applets[i]);
            unlink(link);
            symlink("busybox", link);
        }
        have_bb = 1;
    } else if (fd >= 0) {
        close(fd);
    }

    const char *old = getenv("PATH");
    char path[1024];
    snprintf(path, sizeof path, "%s:/sbin:/system/bin:/system/xbin:/vendor/bin:/bin:/usr/bin%s%s",
             have_bb ? bbdir : "/tmp", old ? ":" : "", old ? old : "");
    setenv("PATH", path, 1);

    char *args[8];
    if (have_bb) {
        int n = 0;
        args[n++] = (char *)bb;
        args[n++] = "sh";
        args[n++] = (char *)script;
        for (int a = 1; a < argc && a <= 3; a++) args[n++] = argv[a];
        args[n] = NULL;
        execv(bb, args);
        ui("busybox non parte: uso la shell del TWRP");
    }

    /* shell semplici e busybox (con l'applet "sh") */
    static const char *shells[] = {"/sbin/sh", "/system/bin/sh", "/bin/sh", "/system/bin/mksh", NULL};
    static const char *busyboxes[] = {"/sbin/busybox", "/system/bin/busybox", "/system/xbin/busybox",
                                      "/tmp/busybox", "/bin/busybox", NULL};
    for (int i = 0; shells[i]; i++) {
        if (access(shells[i], X_OK) != 0) continue;
        int n = 0;
        args[n++] = (char *)shells[i];
        args[n++] = (char *)script;
        for (int a = 1; a < argc && a <= 3; a++) args[n++] = argv[a];
        args[n] = NULL;
        execv(shells[i], args);
    }
    for (int i = 0; busyboxes[i]; i++) {
        if (access(busyboxes[i], X_OK) != 0) continue;
        int n = 0;
        args[n++] = (char *)busyboxes[i];
        args[n++] = "sh";
        args[n++] = (char *)script;
        for (int a = 1; a < argc && a <= 3; a++) args[n++] = argv[a];
        args[n] = NULL;
        execv(busyboxes[i], args);
    }
    ui("ERRORE: in questo TWRP non trovo una shell (sh o busybox). Il tablet non è stato toccato.");
    return 1;
}
