#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <stdio.h>
/* Play window manager: publish every top-level window in _NET_CLIENT_LIST
 * and give the i-th one _NET_WM_PID 100000+i. */
int main(void)
{
    Display *d = XOpenDisplay(NULL);
    Window root = DefaultRootWindow(d), r, p, *kids; unsigned n;
    XQueryTree(d, root, &r, &p, &kids, &n);
    Atom pidAtom = XInternAtom(d, "_NET_WM_PID", False);
    for (unsigned i = 0; i < n; i++) {
        unsigned long pid = 100000 + i;
        XChangeProperty(d, kids[i], pidAtom, XA_CARDINAL, 32, PropModeReplace, (unsigned char *)&pid, 1);
    }
    XChangeProperty(d, root, XInternAtom(d, "_NET_CLIENT_LIST", False), XA_WINDOW, 32,
                    PropModeReplace, (unsigned char *)kids, n);
    XSync(d, False);
    printf("published %u windows\n", n);
    return 0;
}
