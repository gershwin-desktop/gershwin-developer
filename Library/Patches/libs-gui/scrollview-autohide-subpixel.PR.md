Resizing a window that holds an autohiding scroll view with a table view can overflow the stack. The table keeps its column widths as floats, so after `sizeLastColumnToFit` it is a few millionths of a point wider than the clip view (269.090911865 against 269.090903259); `-_autohideScrollers` compares exactly, takes that for overflow and shows a scroller, which narrows the clip view, the table resizes itself to fit, the scroller goes away again, and this repeats until the stack is gone. It was seen at `GSScaleFactor` 1.1, where the clip view's width is not a whole number.

Reproducer (AppKit only):

```objc
#import <AppKit/AppKit.h>

@interface Source : NSObject <NSTableViewDataSource>
@end
@implementation Source
- (NSInteger) numberOfRowsInTableView: (NSTableView *)t { return 4; }
- (id) tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r
{
  return @"row";
}
@end

int main(void)
{
  NSApplication *app = [NSApplication sharedApplication];
  NSWindow *win = [[NSWindow alloc]
    initWithContentRect: NSMakeRect(50, 100, 300, 150)
              styleMask: NSTitledWindowMask | NSResizableWindowMask
                backing: NSBackingStoreBuffered
                  defer: NO];
  NSScrollView *scroll = [[NSScrollView alloc]
    initWithFrame: [[win contentView] bounds]];
  NSTableView *table = [[NSTableView alloc] initWithFrame: NSZeroRect];
  NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"];

  [app finishLaunching];
  [col setWidth: 100];
  [table addTableColumn: col];
  [table setDataSource: [Source new]];
  [scroll setHasVerticalScroller: YES];
  [scroll setHasHorizontalScroller: YES];
  [scroll setAutohidesScrollers: YES];
  [scroll setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  [scroll setDocumentView: table];
  [table sizeLastColumnToFit];
  [[win contentView] addSubview: scroll];
  [win orderFront: nil];
  [[NSRunLoop currentRunLoop]
    runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.05]];

  fprintf(stderr, "resizing the window to 300.37 x 150.5\n");
  [win setFrame: NSMakeRect(50, 100, 300.37, 150.5) display: YES];
  fprintf(stderr, "clip view %.3f wide, table %.3f wide\n",
    [[scroll contentView] bounds].size.width, [table frame].size.width);
  return 0;
}
```

Built with `clang $(gnustep-config --objc-flags) scroll.m -o scroll $(gnustep-config --gui-libs)` and run with `xvfb-run -a ./scroll -GSTheme GNUstep -GSScaleFactor 1.1`.

master:

```
resizing the window to 300.37 x 150.5
Segmentation fault (exit status 139)
```

with this change:

```
resizing the window to 300.37 x 150.5
clip view 272.727 wide, table 272.727 wide
```

`-_autohideScrollers` now counts overflow of less than a thousandth of a point as fitting, the same tolerance `-[NSTableView superviewFrameChanged:]` already uses when it compares the table width with the clip width. The deeper cause, `NSTableColumn` storing its width as `float`, is not changed here because that alters the ivar layout and the archive format. `Tests/gui/NSScrollView/autohidesScrollers.m` gets a check for a document 0.00001 larger than the scroll view: it fails on master and passes with the change.

cc @pkgdemon
