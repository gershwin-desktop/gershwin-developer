/* Test shim: Xvfb, Xephyr and the multi-output Xorg dummy driver report 0 mm
 * through RandR, so inject LW_TEST_MM_W x LW_TEST_MM_H.
 * cc -shared -fPIC -o mmshim.so mmshim.c -ldl -lXrandr -lX11 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <X11/extensions/Xrandr.h>
XRROutputInfo *XRRGetOutputInfo(Display *d, XRRScreenResources *r, RROutput o)
{
    XRROutputInfo *(*real)(Display *, XRRScreenResources *, RROutput) =
        dlsym(RTLD_NEXT, "XRRGetOutputInfo");
    XRROutputInfo *i = real(d, r, o);
    if (i && getenv("LW_TEST_MM_W")) {
        i->mm_width = strtoul(getenv("LW_TEST_MM_W"), 0, 10);
        i->mm_height = strtoul(getenv("LW_TEST_MM_H"), 0, 10);
    }
    return i;
}
