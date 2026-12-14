A window manager that draws its own zoom button cannot ask a GNUstep application to zoom a window, so the application cannot choose the zoomed frame through its window delegate. A resizable window now lists `_GNUSTEP_WM_ZOOM_WINDOW` in `WM_PROTOCOLS`, and a `WM_PROTOCOLS` client message carrying it becomes a `GSAppKitWindowZoom` event, as `_GNUSTEP_WM_MINIATURIZE_WINDOW` becomes `GSAppKitWindowMiniaturize`. Other window managers ignore a protocol atom they do not know. This belongs together with gnustep/libs-gui#1074, which adds `GSAppKitWindowZoom` and handles it; please merge that one first.

Reproducer (source in the collapsed block): a resizable window whose delegate returns a standard frame; a second X connection sends the client message the way a window manager would, and the program prints the frame before and after. Built with `clang $(gnustep-config --objc-flags) wmzoom.m -o wmzoom $(gnustep-config --gui-libs) -lX11` and run under Xvfb without a window manager as `wmzoom -GSBackend <bundle> -GSTheme GNUstep -GSScaleFactor 1`:

```
libs-gui master, libs-back master:
zoom request listed in WM_PROTOCOLS: no
frame before: {x = 100; y = 100; width = 300; height = 200}
frame after the zoom request: {x = 100; y = 100; width = 300; height = 200}

libs-gui#1074, libs-back master:
zoom request listed in WM_PROTOCOLS: no
frame before: {x = 100; y = 100; width = 300; height = 200}
frame after the zoom request: {x = 100; y = 100; width = 300; height = 200}

libs-gui#1074, this change:
zoom request listed in WM_PROTOCOLS: yes
frame before: {x = 100; y = 100; width = 300; height = 200}
frame after the zoom request: {x = 10; y = 10; width = 640; height = 480}
```

<details><summary>wmzoom.m</summary>

```objc
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSDisplayServer.h>
#include <X11/Xlib.h>
#include <X11/Xatom.h>

@interface Delegate : NSObject
@end

@implementation Delegate
- (NSRect) windowWillUseStandardFrame: (NSWindow *)w defaultFrame: (NSRect)f
{
  return NSMakeRect(10, 10, 640, 480);
}
@end

static void
spin(double seconds)
{
  NSDate *end = [NSDate dateWithTimeIntervalSinceNow: seconds];
  NSEvent *e;

  while ((e = [NSApp nextEventMatchingMask: NSAnyEventMask
                                 untilDate: end
                                    inMode: NSDefaultRunLoopMode
                                   dequeue: YES]) != nil)
    {
      [NSApp sendEvent: e];
    }
}

int
main(int argc, char **argv)
{
  CREATE_AUTORELEASE_POOL(pool);
  NSWindow *w;
  Display *dpy;
  Window xw;
  Atom proto, zoom, type, *list = NULL;
  int format;
  unsigned long n = 0, i, after;
  int listed = 0;
  XEvent ev;

  [NSApplication sharedApplication];
  w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 300, 200)
                                  styleMask: NSTitledWindowMask
                                           | NSResizableWindowMask
                                    backing: NSBackingStoreBuffered
                                      defer: NO];
  [w setDelegate: [[Delegate alloc] init]];
  [w orderFront: nil];
  spin(0.5);

  dpy = XOpenDisplay(NULL);
  xw = (Window)(uintptr_t)[GSCurrentServer() windowDevice: [w windowNumber]];
  proto = XInternAtom(dpy, "WM_PROTOCOLS", False);
  zoom = XInternAtom(dpy, "_GNUSTEP_WM_ZOOM_WINDOW", False);
  if (XGetWindowProperty(dpy, xw, proto, 0, 32, False, XA_ATOM, &type,
    &format, &n, &after, (unsigned char **)&list) == Success && list)
    {
      for (i = 0; i < n; i++)
        {
          if (list[i] == zoom)
            {
              listed = 1;
            }
        }
    }
  fprintf(stderr, "zoom request listed in WM_PROTOCOLS: %s\n",
    listed ? "yes" : "no");
  fprintf(stderr, "frame before: %s\n",
    [NSStringFromRect([w frame]) UTF8String]);

  memset(&ev, 0, sizeof(ev));
  ev.xclient.type = ClientMessage;
  ev.xclient.window = xw;
  ev.xclient.message_type = proto;
  ev.xclient.format = 32;
  ev.xclient.data.l[0] = zoom;
  ev.xclient.data.l[1] = CurrentTime;
  XSendEvent(dpy, xw, False, NoEventMask, &ev);
  XFlush(dpy);
  spin(1.0);

  fprintf(stderr, "frame after the zoom request: %s\n",
    [NSStringFromRect([w frame]) UTF8String]);
  RELEASE(pool);
  return 0;
}
```

</details>

cc @pkgdemon

