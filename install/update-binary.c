/* Horizon OS Tablet — update-binary per TWRP (programma statico arm64).
 *
 * TWRP esegue META-INF/com/google/android/update-binary con: API FD ZIP. Uno script con "#!/sbin/sh" non
 * parte se quel TWRP non ha /sbin/sh (succede nei TWRP per Android 10): TWRP scrive solo "Updater process
 * ended with ERROR: 1". Questo programma non dipende da nessun interprete: scrive in /tmp lo script di
 * installazione (install/horizon-install.sh, incluso qui da horizon-install.h al momento della build),
 * cerca una shell fra quelle che i TWRP hanno di solito e la avvia con gli stessi argomenti. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>

#include "horizon-install.h" /* horizon_install_sh[], horizon_install_sh_len */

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

    const char *old = getenv("PATH");
    char path[1024];
    snprintf(path, sizeof path, "/sbin:/system/bin:/system/xbin:/vendor/bin:/bin:/usr/bin:/tmp%s%s",
             old ? ":" : "", old ? old : "");
    setenv("PATH", path, 1);

    /* shell semplici e busybox (con l'applet "sh") */
    static const char *shells[] = {"/sbin/sh", "/system/bin/sh", "/bin/sh", "/system/bin/mksh", NULL};
    static const char *busyboxes[] = {"/sbin/busybox", "/system/bin/busybox", "/system/xbin/busybox",
                                      "/tmp/busybox", "/bin/busybox", NULL};
    char *args[8];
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
