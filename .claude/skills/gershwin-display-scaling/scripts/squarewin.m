/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */
/* A window with a 100x100 point black square on white, for measuring in
   screenshots how many pixels a point gets on each monitor.  It logs every
   backing property change and its frame, and quits after a while. */
#import <AppKit/AppKit.h>
#include <stdio.h>

@interface SquareView : NSView
@end

@implementation SquareView
- (void) drawRect: (NSRect)r
{
  [[NSColor whiteColor] set];
  NSRectFill([self bounds]);
  [[NSColor blackColor] set];
  NSRectFill(NSMakeRect(20, 20, 100, 100));
}
@end

@interface Logger : NSObject
@end

@implementation Logger
- (void) log: (NSNotification *)n
{
  NSWindow *w = [n object];

  printf("%s factor %.2f old %s frame %s content %s screen %d\n",
         [[n name] UTF8String], [w userSpaceScaleFactor],
         [[[[n userInfo] objectForKey: @"NSBackingPropertyOldScaleFactorKey"]
            description] UTF8String],
         [NSStringFromRect([w frame]) UTF8String],
         [NSStringFromRect([[w contentView] frame]) UTF8String],
         [[w screen] screenNumber]);
  fflush(stdout);
}
- (void) quit: (id)t
{
  [NSApp terminate: nil];
}
@end

int main(int argc, char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      Logger *l = [Logger new];

      [NSApplication sharedApplication];
      {
        NSString *maps = [NSString stringWithContentsOfFile: @"/proc/self/maps"];
        NSEnumerator *e = [[maps componentsSeparatedByString: @"\n"]
                            objectEnumerator];
        NSString *line;

        while ((line = [e nextObject]) != nil)
          {
            if ([line rangeOfString: @"libgnustep-gui"].location != NSNotFound)
              {
                printf("gui %s\n", [[[line componentsSeparatedByString: @" "]
                                      lastObject] UTF8String]);
                break;
              }
          }
      }
      printf("backend %s\n",
             [[[NSBundle bundleForClass: NSClassFromString(@"XGServer")]
                bundlePath] UTF8String]);
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 600, 300, 200)
                                      styleMask: NSTitledWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
      [w setTitle: @"scalewin"];
      [w setContentView: AUTORELEASE([SquareView new])];
      [[NSNotificationCenter defaultCenter] addObserver: l
        selector: @selector(log:)
        name: @"NSWindowDidChangeBackingPropertiesNotification" object: w];
      [[NSNotificationCenter defaultCenter] addObserver: l
        selector: @selector(log:)
        name: NSWindowDidMoveNotification object: w];
      [w orderFront: nil];
      printf("start factor %.2f frame %s content %s\n", [w userSpaceScaleFactor],
             [NSStringFromRect([w frame]) UTF8String],
             [NSStringFromRect([[w contentView] frame]) UTF8String]);
      fflush(stdout);
      [NSTimer scheduledTimerWithTimeInterval: 25 target: l
        selector: @selector(quit:) userInfo: nil repeats: NO];
      [NSApp run];
    }
  return 0;
}
