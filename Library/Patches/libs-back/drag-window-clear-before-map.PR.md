XGDragView maps the drag image window first and only afterwards makes it override-redirect, so a window manager still gets a MapRequest for a window that just follows the pointer and may frame, place or shadow it; with a compositing manager and a 32-bit visual its first frame is also whatever the server had there, because the window has no background.

To see the MapRequest, a small program that takes `SubstructureRedirectMask` on the root window and prints every MapRequest (wmwatch.c), and a program that shows the drag window and prints its attributes (dragframe.m). Run on a private Xvfb, one backend bundle built from master and one with the change:

```c
#include <X11/Xlib.h>
#include <stdio.h>
#include <unistd.h>

static int ignore(Display *d, XErrorEvent *e) { return 0; }

int main(void)
{
  Display *dpy = XOpenDisplay(NULL);
  XEvent ev;

  XSetErrorHandler(ignore);
  XSelectInput(dpy, DefaultRootWindow(dpy), SubstructureRedirectMask);
  XSync(dpy, False);
  printf("ready\n");
  fflush(stdout);
  for (;;)
    {
      XNextEvent(dpy, &ev);
      if (ev.type == MapRequest)
        {
          printf("MapRequest for window 0x%lx\n", ev.xmaprequest.window);
          fflush(stdout);
          XMapWindow(dpy, ev.xmaprequest.window);
        }
    }
}
```

```objc
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSDisplayServer.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>

int main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  GSDisplayServer *srv;
  NSWindow *w;
  XWindowAttributes attrs;
  Display *dpy;
  Window xwin;

  [NSApplication sharedApplication];
  srv = GSCurrentServer();
  dpy = [srv serverDevice];
  w = [(NSView *)[srv dragInfo] window];
  [w setFrame: NSMakeRect(10, 10, 32, 32) display: NO];
  [w orderFront: nil];
  xwin = (Window)(uintptr_t)[srv windowDevice: [w windowNumber]];
  XSync(dpy, False);
  XGetWindowAttributes(dpy, xwin, &attrs);
  printf("drag window 0x%lx: override_redirect %d, save_under %d\n",
    xwin, attrs.override_redirect, attrs.save_under);
  [pool release];
  return 0;
}
```

master:

```
$ ./wmwatch & ./dragframe -GSBackend backdc0
drag window 0x600021: override_redirect 0, save_under 1
MapRequest for window 0x600021
```

with the change:

```
$ ./wmwatch & ./dragframe -GSBackend backdc1
drag window 0x600021: override_redirect 1, save_under 1
(no MapRequest for window 0x600021)
```

The new `Tests/x11/dragwindow.m` checks the same through the attributes (built by hand here, since `gnustep-tests` cannot link `-lXmu` on this machine):

```
master:       Failed test:  dragwindow.m:67 ... the drag image window is override-redirect
              Passed test:  dragwindow.m:68 ... the drag image window saves what is under it
              Skipped set:  dragwindow.m 72 ... the screen has no visual with an alpha channel
with change:  Passed test:  dragwindow.m:67 ... the drag image window is override-redirect
              Passed test:  dragwindow.m:68 ... the drag image window saves what is under it
              Skipped set:  dragwindow.m 72 ... the screen has no visual with an alpha channel
```

The change sets the save-under and override-redirect attributes before the window is ordered in, and clears a window of depth 32 to a transparent background. The Xvfb used here gives windows depth 24, so the transparent-background half only compiles here; it is checked by the test when a 32-bit visual is the default, and skipped otherwise like restrictshape.m. It follows #265, which leaves such windows unshaped under a compositing manager.

cc @pkgdemon
