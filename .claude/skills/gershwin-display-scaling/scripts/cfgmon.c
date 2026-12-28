/* cfgmon CLIENT FRAME - print ConfigureNotify (S = synthetic) and _NET_FRAME_EXTENTS changes of both */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <X11/Xlib.h>
#include <X11/Xatom.h>
static double now(void) { struct timeval t; gettimeofday(&t, NULL); return t.tv_sec % 100 + t.tv_usec / 1e6; }
int main(int argc, char **argv) {
  Display *d = XOpenDisplay(NULL); if (!d || argc < 3) return 1;
  Window c = strtoul(argv[1], NULL, 0), f = strtoul(argv[2], NULL, 0);
  Atom ext = XInternAtom(d, "_NET_FRAME_EXTENTS", False);
  XSelectInput(d, c, StructureNotifyMask | PropertyChangeMask);
  XSelectInput(d, f, StructureNotifyMask);
  for (;;) {
    XEvent e; XNextEvent(d, &e);
    if (e.type == ConfigureNotify)
      printf("%.3f %s %c %dx%d+%d+%d\n", now(), e.xconfigure.window == c ? "client" : "frame ",
             e.xconfigure.send_event ? 'S' : '-', e.xconfigure.width, e.xconfigure.height, e.xconfigure.x, e.xconfigure.y);
    else if (e.type == PropertyNotify && e.xproperty.atom == ext) {
      Atom t; int fmt; unsigned long n, a; unsigned char *p = NULL;
      XGetWindowProperty(d, c, ext, 0, 4, False, XA_CARDINAL, &t, &fmt, &n, &a, &p);
      long *v = (long *)p;
      if (p && n == 4) printf("%.3f extents %ld %ld %ld %ld\n", now(), v[0], v[1], v[2], v[3]);
      if (p) XFree(p);
    }
    fflush(stdout);
  }
}
