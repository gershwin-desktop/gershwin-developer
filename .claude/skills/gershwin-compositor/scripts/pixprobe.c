/*
 * Poll a window's composite pixmap (the pixels the compositor reads, not the
 * screen) and print a 1x14 column at X,Y whenever it changes, with a
 * millisecond timestamp.  Runs ~3 s.  Usage: pixprobe 0xWIN X Y
 * Build: cc -o pixprobe pixprobe.c -lxcb -lxcb-composite
 */
#include <xcb/xcb.h>
#include <xcb/composite.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/time.h>

int main(int argc, char **argv)
{
    if (argc < 4) {
        fprintf(stderr, "usage: %s 0xWIN X Y\n", argv[0]);
        return 2;
    }
    xcb_connection_t *c = xcb_connect(NULL, NULL);
    xcb_window_t w = strtoul(argv[1], NULL, 16);
    int x = atoi(argv[2]), y = atoi(argv[3]);
    free(xcb_composite_query_version_reply(c, xcb_composite_query_version(c, 0, 4), NULL));

    struct timeval t0, t;
    gettimeofday(&t0, NULL);
    char last[256] = "";
    for (int i = 0; i < 600; i++) {
        /* The pixmap only exists while the window is mapped; a new one is
         * allocated on every map and resize, so name it anew each time. */
        xcb_pixmap_t p = xcb_generate_id(c);
        xcb_generic_error_t *e = xcb_request_check(c,
            xcb_composite_name_window_pixmap_checked(c, w, p));
        if (e) {
            free(e);
            usleep(5000);
            continue;
        }
        xcb_get_image_reply_t *r = xcb_get_image_reply(c,
            xcb_get_image(c, XCB_IMAGE_FORMAT_Z_PIXMAP, p, x, y, 1, 14, ~0U), NULL);
        char buf[256] = "";
        if (r) {
            uint32_t *d = (uint32_t *)xcb_get_image_data(r);
            snprintf(buf, sizeof buf, "%08x %08x %08x", d[1], d[6], d[12]);
            free(r);
        }
        xcb_free_pixmap(c, p);
        if (strcmp(buf, last) != 0) {
            gettimeofday(&t, NULL);
            printf("%ld ms %s\n", (long)((t.tv_sec - t0.tv_sec) * 1000
                   + (t.tv_usec - t0.tv_usec) / 1000), buf);
            strcpy(last, buf);
            fflush(stdout);
        }
        usleep(5000);
    }
    xcb_disconnect(c);
    return 0;
}
