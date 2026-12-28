/* Minimal fixture: a plain, non-override-redirect X11 top-level window that
 * sets _GNUSTEP_WM_ATTR window_level = NSFloatingWindowLevel (2), matching
 * how a Stickies note sets [self setLevel: NSFloatingWindowLevel] without
 * ever setting NSUtilityWindowMask - the case the WM's isUtilityPanel style
 * check misses.
 * Build: cc -O1 -o floating-note-fixture floating-note-fixture.c -lX11
 * Usage: DISPLAY=:N ./floating-note-fixture TITLE X Y W H
 * Used to prove that the F9 overview and Alt-Tab leave floating windows out
 * (URSOverviewUtilityWindows hide|keep) without running Stickies. */
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <X11/Xutil.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc != 6) { fprintf(stderr, "usage: %s TITLE X Y W H\n", argv[0]); return 1; }
    const char *title = argv[1];
    int x = atoi(argv[2]), y = atoi(argv[3]);
    unsigned w = (unsigned)atoi(argv[4]), h = (unsigned)atoi(argv[5]);

    Display *dpy = XOpenDisplay(NULL);
    if (!dpy) { fprintf(stderr, "cannot open display\n"); return 1; }
    int screen = DefaultScreen(dpy);
    Window win = XCreateSimpleWindow(dpy, RootWindow(dpy, screen), x, y, w, h, 0,
                                      BlackPixel(dpy, screen), WhitePixel(dpy, screen));
    XStoreName(dpy, win, title);
    XSetIconName(dpy, win, title);
    XClassHint *ch = XAllocClassHint();
    ch->res_name = (char *)"ursnote"; ch->res_class = (char *)"URSNote";
    XSetClassHint(dpy, win, ch);
    XFree(ch);

    Atom wmDelete = XInternAtom(dpy, "WM_DELETE_WINDOW", False);
    XSetWMProtocols(dpy, win, &wmDelete, 1);

    /* GNUstepWMAttributes: flags, window_style, window_level, ...
     * flags=0 (no bit says which fields are meaningful, matching a plain
     * NSBorderlessWindowMask window), window_style=0 (no NSUtilityWindowMask),
     * window_level=2 (NSFloatingWindowLevel). */
    Atom gsAttr = XInternAtom(dpy, "_GNUSTEP_WM_ATTR", False);
    long attrs[9] = {0, 0, 2, 0, 0, 0, 0, 0, 0};
    XChangeProperty(dpy, win, gsAttr, gsAttr, 32, PropModeReplace,
                     (unsigned char *)attrs, 9);

    XSelectInput(dpy, win, ExposureMask | StructureNotifyMask);
    XMapWindow(dpy, win);
    XFlush(dpy);

    XEvent ev;
    for (;;) {
        XNextEvent(dpy, &ev);
        if (ev.type == ClientMessage && (Atom)ev.xclient.data.l[0] == wmDelete) {
            break;
        }
    }
    XCloseDisplay(dpy);
    return 0;
}
