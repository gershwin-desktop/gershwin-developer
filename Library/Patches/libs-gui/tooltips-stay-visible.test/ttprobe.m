/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */

/* Tool tip probe for check.sh: a button with -setToolTip:, a button whose
 * tip was set while its frame was still empty (as code-built UIs do), and a
 * view that drops and re-adds its own tip rect every second (as views do
 * that rebuild their tips when their content changes), and a button in the
 * bottom right corner of the screen with a long tip.
 */
#import <AppKit/AppKit.h>

@interface Rebuilder : NSView
@end

@implementation Rebuilder
- (void) rebuild: (NSTimer *)t
{
  [self removeAllToolTips];
  [self addToolTipRect: [self bounds] owner: @"Rebuilt tip" userData: NULL];
}

- (void) drawRect: (NSRect)r
{
  [[NSColor grayColor] set];
  NSRectFill([self bounds]);
}
@end

@interface Probe : NSObject
@end

@implementation Probe
- (void) applicationDidFinishLaunching: (NSNotification *)n
{
  NSRect vis = [[NSScreen mainScreen] visibleFrame];
  NSWindow *w = [[NSWindow alloc] initWithContentRect:
    NSMakeRect(NSMaxX(vis) - 400, NSMinY(vis), 400, 300)
    styleMask: NSBorderlessWindowMask backing: NSBackingStoreBuffered defer: NO];
  NSButton *c = [[NSButton alloc] initWithFrame: NSMakeRect(220, 5, 160, 30)];
  NSButton *b = [[NSButton alloc] initWithFrame: NSMakeRect(20, 220, 160, 30)];
  NSButton *z = [[NSButton alloc] initWithFrame: NSZeroRect];
  Rebuilder *r = [[Rebuilder alloc] initWithFrame: NSMakeRect(20, 120, 160, 60)];

  [b setTitle: @"Button"];
  [b setToolTip: @"Button tip"];
  [[w contentView] addSubview: b];
  [z setTitle: @"Zero"];
  [z setToolTip: @"Zero frame tip"];
  [[w contentView] addSubview: z];
  [z setFrame: NSMakeRect(220, 220, 160, 30)];
  [c setTitle: @"Corner"];
  [c setToolTip: @"Corner tip, long enough to need most of the width a tip window may take"];
  [[w contentView] addSubview: c];
  [r addToolTipRect: [r bounds] owner: @"Rebuilt tip" userData: NULL];
  [[w contentView] addSubview: r];
  [NSTimer scheduledTimerWithTimeInterval: 1.0 target: r
    selector: @selector(rebuild:) userInfo: nil repeats: YES];
  [w setTitle: @"TTProbe"];
  [w makeKeyAndOrderFront: nil];
}
@end

int main(int argc, const char **argv)
{
  CREATE_AUTORELEASE_POOL(pool);
  [NSApplication sharedApplication];
  [NSApp setDelegate: [Probe new]];
  [NSApp run];
  RELEASE(pool);
  return 0;
}
