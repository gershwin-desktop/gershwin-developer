/*
 * Template: open a .gorm with Gorm's own document class, change it in code,
 * save it back in place. Copy this file, replace the body of edit(), build
 * and run (see references/gorm-editing.md). Work on a copy of the .gorm, not the original.
 *
 *   gorm-edit path/to/Foo.gorm
 */
#import <AppKit/AppKit.h>
#import <GormCore/GormCore.h>
#import <GormCore/GormDocument.h>
#import <GormCore/GormAbstractDelegate.h>

// GormCore expects NSApp's delegate to be a Gorm app delegate.
@interface EditDelegate : GormAbstractDelegate
@end
@implementation EditDelegate
@end

static id findView(NSView *v, Class cls, NSString *title)
{
  if ([v isKindOfClass:cls] &&
      (title == nil || ([v respondsToSelector:@selector(title)] && [[(id)v title] isEqualToString:title])))
    return v;
  for (NSView *s in [v subviews]) {
    id r = findView(s, cls, title);
    if (r)
      return r;
  }
  return nil;
}

static NSWindow *firstWindow(GormDocument *doc)
{
  for (id o in [doc objects])
    if ([o isKindOfClass:[NSWindow class]])
      return o;
  return nil;
}

// Remove a view with its connections (outlets pointing at it, its target/
// action) and the document's name for it.
static void removeView(GormDocument *doc, NSView *v)
{
  [doc detachObject:v];
  [v removeFromSuperview];
}

/* ---- the actual change; return NO to abort without saving ---- */
static BOOL edit(GormDocument *doc)
{
  NSWindow *win = firstWindow(doc);
  NSButton *button = findView([win contentView], [NSButton class], @"Some checkbox title");

  if (button == nil) {
    NSLog(@"button not found");
    return NO;
  }
  removeView(doc, button);
  return YES;
}

int main(int argc, char **argv)
{
  @autoreleasepool {
    if (argc != 2) {
      fprintf(stderr, "usage: %s file.gorm\n", argv[0]);
      return 2;
    }
    [NSApplication sharedApplication];
    [NSApp setDelegate:[EditDelegate new]];

    NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]];
    NSError *err = nil;
    // Not NSDocumentController: without Gorm.app's Info.plist it knows no
    // document types and returns nil without an error.
    GormDocument *doc = [[GormDocument alloc] initWithContentsOfURL:url
                                                             ofType:@"GSGormFileType"
                                                              error:&err];
    if (doc == nil) {
      NSLog(@"open failed: %@", err);
      return 1;
    }
    if (!edit(doc))
      return 1;
    if (![doc writeToURL:url ofType:@"GSGormFileType" error:&err]) {
      NSLog(@"save failed: %@", err);
      return 1;
    }
    NSLog(@"saved %@", url);
  }
  return 0;
}
