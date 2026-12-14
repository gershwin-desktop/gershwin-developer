After a size is typed into the Font panel's size field, the field's editor is the panel's first responder, so the `changeFont:` that Set sends goes to that editor and never reaches the document: the selected text keeps its old size.

Reproducer (links against AppKit only; the "typing" is done on the field editor, the click on Set with `performClick:`):

```objc
#import <AppKit/AppKit.h>

static NSView *findView(NSView *view, BOOL (^test)(NSView *))
{
  NSEnumerator *e = [[view subviews] objectEnumerator];
  NSView *sub, *found;

  if (test(view))
    {
      return view;
    }
  while ((sub = [e nextObject]) != nil)
    {
      if ((found = findView(sub, test)) != nil)
        {
          return found;
        }
    }
  return nil;
}

@interface DocumentText : NSTextView
@end

@implementation DocumentText
- (void) changeFont: (id)sender
{
  fprintf(stderr, "document text view received changeFont:\n");
  [super changeFont: sender];
}
@end

int main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  NSApplication *app = [NSApplication sharedApplication];
  NSWindow *doc = [[NSWindow alloc]
    initWithContentRect: NSMakeRect(50, 300, 300, 100)
              styleMask: NSTitledWindowMask
                backing: NSBackingStoreBuffered
                  defer: NO];
  DocumentText *text = [[DocumentText alloc]
    initWithFrame: NSMakeRect(0, 0, 300, 100)];
  NSFontPanel *panel = [NSFontPanel sharedFontPanel];
  NSFont *font = [NSFont systemFontOfSize: 12];
  NSButton *set;
  NSTextField *size;
  NSText *editor;

  [app finishLaunching];
  [app activateIgnoringOtherApps: YES];
  [doc setContentView: text];
  [text setString: @"Hello"];
  [text setFont: font];
  [doc makeKeyAndOrderFront: nil];
  [doc makeFirstResponder: text];
  [text setSelectedRange: NSMakeRange(0, 5)];
  [[NSFontManager sharedFontManager] setSelectedFont: font isMultiple: NO];
  [panel setPanelFont: font isMultiple: NO];
  [panel orderFront: nil];
  [panel makeKeyWindow];
  [[NSRunLoop currentRunLoop]
    runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.5]];

  size = (NSTextField *)findView([panel contentView], ^BOOL (NSView *v)
    { return [v isKindOfClass: [NSTextField class]]
        && [(NSTextField *)v delegate] == panel; });
  set = (NSButton *)findView([panel contentView], ^BOOL (NSView *v)
    { return [v isKindOfClass: [NSButton class]]
        && sel_isEqual([(NSButton *)v action], @selector(ok:)); });

  [panel makeFirstResponder: size];
  editor = [size currentEditor];
  [editor selectAll: nil];
  [editor insertText: @"24"];
  fprintf(stderr, "key window: %s, main window: %s\n",
    [[[app keyWindow] className] UTF8String],
    [[[app mainWindow] className] UTF8String]);
  fprintf(stderr, "size before Set: %g\n", [font pointSize]);

  [set performClick: nil];

  fprintf(stderr, "size of the selected text after Set: %g\n",
    [[[text textStorage] attribute: NSFontAttributeName
                           atIndex: 0
                    effectiveRange: NULL] pointSize]);
  RELEASE(pool);
  return 0;
}
```

Built with `clang -fblocks $(gnustep-config --objc-flags) fp.m -o fp $(gnustep-config --gui-libs)` and run with `xvfb-run -a ./fp -GSTheme GNUstep -GSScaleFactor 1`.

master:

```
key window: NSFontPanel, main window: NSWindow
size before Set: 12
size of the selected text after Set: 12
```

with this change:

```
key window: NSFontPanel, main window: NSWindow
size before Set: 12
document text view received changeFont:
size of the selected text after Set: 24
```

`-[NSFontPanel ok:]` now ends the editing of the size field (`makeFirstResponder:` the panel) before asking the font manager to send the change, so the typed size is kept and the message travels on to the main window.

cc @pkgdemon
