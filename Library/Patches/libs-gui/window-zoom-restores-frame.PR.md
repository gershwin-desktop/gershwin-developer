-[NSWindow zoom:] only gives a zoomed window its earlier frame back when the window has a frame autosave name. Any other window stays zoomed when it is zoomed a second time, for example from the title bar's zoom button.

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
  Delegate *d = [Delegate new];

  [NSApplication sharedApplication];
  w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 300, 200)
                                  styleMask: NSTitledWindowMask | NSResizableWindowMask
                                    backing: NSBackingStoreBuffered
                                      defer: NO];
  [w setDelegate: d];
  printf("initial      %s\n", [NSStringFromRect([w frame]) UTF8String]);
  [w zoom: nil];
  printf("first zoom   %s\n", [NSStringFromRect([w frame]) UTF8String]);
  [w zoom: nil];
  printf("second zoom  %s\n", [NSStringFromRect([w frame]) UTF8String]);
  [pool release];
  return 0;
}
```

master:

```
initial      {x = 100; y = 100; width = 300; height = 200}
first zoom   {x = 10; y = 10; width = 640; height = 480}
second zoom  {x = 10; y = 10; width = 640; height = 480}
```

with this change:

```
initial      {x = 100; y = 100; width = 300; height = 200}
first zoom   {x = 10; y = 10; width = 640; height = 480}
second zoom  {x = 100; y = 100; width = 300; height = 200}
```

The change remembers the frame that -zoom: replaces and restores it on the next zoom, before falling back to the autosave name. The new test `Tests/gui/NSWindow/zoom.m` checks the same three steps; on master its second check fails, with the change all three pass.

cc @pkgdemon
