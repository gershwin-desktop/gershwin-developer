A window manager that draws its own zoom button has no way to ask a GNUstep application to zoom a window, so the application cannot choose the zoomed frame through `windowWillUseStandardFrame:defaultFrame:` and `windowShouldZoom:toFrame:`. This adds the AppKit-defined event subtype `GSAppKitWindowZoom`; a window that receives it runs `-performZoom:`, as it does for `GSAppKitWindowMiniaturize` and the miniaturize request. This belongs together with gnustep/libs-back#269, which posts the event; please merge this one first. On its own it changes nothing, because no backend posts the event yet.

The program below sends the event to a window whose delegate chooses the zoomed frame (the subtype is written as `GSAppKitAppHide + 1`, so the program builds against master too):

```objc
#import <AppKit/AppKit.h>

@interface Delegate : NSObject
@end

@implementation Delegate
- (NSRect) windowWillUseStandardFrame: (NSWindow *)w defaultFrame: (NSRect)f
{
  return NSMakeRect(10, 10, 640, 480);
}
@end

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  NSWindow *w;
  NSEvent *e;

  [NSApplication sharedApplication];
  w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 300, 200)
                                  styleMask: NSTitledWindowMask | NSResizableWindowMask
                                    backing: NSBackingStoreBuffered
                                      defer: NO];
  [w setDelegate: [Delegate new]];
  printf("before        %s\n", [NSStringFromRect([w frame]) UTF8String]);
  e = [NSEvent otherEventWithType: NSAppKitDefined
                         location: NSZeroPoint
                    modifierFlags: 0
                        timestamp: 0
                     windowNumber: [w windowNumber]
                          context: nil
                          subtype: GSAppKitAppHide + 1
                            data1: 0
                            data2: 0];
  [w sendEvent: e];
  printf("zoom request  %s\n", [NSStringFromRect([w frame]) UTF8String]);
  [pool release];
  return 0;
}
```

master:

```
before        {x = 100; y = 100; width = 300; height = 200}
zoom request  {x = 100; y = 100; width = 300; height = 200}
```

with this change:

```
before        {x = 100; y = 100; width = 300; height = 200}
zoom request  {x = 10; y = 10; width = 640; height = 480}
```


New test `Tests/gui/NSWindow/zoomEvent.m` (sends the event to a window whose delegate returns a standard frame):

```
master:
Failed test:       zoomEvent.m:57 ... the window manager's zoom request zooms the window
Failed test:       zoomEvent.m:58 ... the window is zoomed to the frame its delegate chose

with the change:
Passed test:       zoomEvent.m:57 ... the window manager's zoom request zooms the window
Passed test:       zoomEvent.m:58 ... the window is zoomed to the frame its delegate chose
```

(On master the test is built with the subtype's value, as the identifier does not exist there.) The other tests in Tests/gui/NSWindow give the same results with and without the change.

cc @pkgdemon

