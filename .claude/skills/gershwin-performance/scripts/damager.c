/*
 * damager - synthetic DamageNotify load for WindowManager A/B runs: one
 * 200x150 window repainting itself black/white at ~50 Hz, so old and new
 * builds see the same steady damage.
 *
 * Build: cc -O2 damager.c -o damager -lX11
 * Run:   DISPLAY=:<isolated slot> ./damager &    (never on :0; kill when done)
 */
#include <X11/Xlib.h>
#include <unistd.h>
int main(void) {
    Display *d = XOpenDisplay(NULL);
    if (!d) return 1;
    int screen = DefaultScreen(d);
    Window win = XCreateSimpleWindow(d, RootWindow(d, screen), 10, 10, 200, 150, 1,
                                      BlackPixel(d, screen), WhitePixel(d, screen));
    XMapWindow(d, win);
    XFlush(d);
    GC gc = XCreateGC(d, win, 0, NULL);
    int i = 0;
    for (;;) {
        XSetForeground(d, gc, (i % 2) ? BlackPixel(d, screen) : WhitePixel(d, screen));
        XFillRectangle(d, win, gc, 0, 0, 200, 150);
        XFlush(d);
        i++;
        usleep(20000);
    }
    return 0;
}
