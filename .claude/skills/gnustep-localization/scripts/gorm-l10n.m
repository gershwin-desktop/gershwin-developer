/*
 * gorm-l10n extract file.gorm
 *     prints the user-visible strings as a JSON array
 * gorm-l10n apply file.gorm map.plist [fixups.plist key]
 *     applies explicit frames for `key` from fixups.plist, translates in
 *     place, widens what the translation clips (labels, button rows, radio
 *     matrices) and saves; prints FIXED/CLIP/MISSING lines
 *
 * Append -GSTheme Eau so text is measured with the real fonts.  See references/gorm-localization.md.
 */
#import <AppKit/AppKit.h>
#import <unistd.h>
#import <GormCore/GormCore.h>
#import <GormCore/GormDocument.h>
#import <GormCore/GormAbstractDelegate.h>

@interface EditDelegate : GormAbstractDelegate
@end
@implementation EditDelegate
- (BOOL)shouldUpgradeOlderArchive
{
  return YES;
}
@end

static NSMutableOrderedSet *found;
static NSDictionary *map;
static NSMutableSet *missing;
static NSHashTable *visited;
static NSMutableArray *clipped;

static BOOL firstVisit(id o)
{
  if ([visited containsObject:o])
    return NO;
  [visited addObject:o];
  return YES;
}

static BOOL wanted(NSString *s)
{
  if ([s length] == 0)
    return NO;
  return [s rangeOfCharacterFromSet:[NSCharacterSet letterCharacterSet]].location != NSNotFound;
}

// Returns the translation (apply) or records the string (extract).
static NSString *tr(NSString *s)
{
  if (!wanted(s))
    return s;
  if (map == nil) {
    [found addObject:s];
    return s;
  }
  NSString *t = [map objectForKey:s];
  if (t == nil) {
    [missing addObject:s];
    return s;
  }
  return t;
}

static void walkMenu(NSMenu *m)
{
  if (m == nil || !firstVisit(m))
    return;
  [m setTitle:tr([m title])];
  for (NSMenuItem *i in [m itemArray]) {
    [i setTitle:tr([i title])];
    if ([i hasSubmenu])
      walkMenu([i submenu]);
  }
}

static void checkFit(NSView *v, NSString *what)
{
  if (map == nil || ![v respondsToSelector:@selector(cell)])
    return;
  NSCell *c = [(id)v cell];
  if (c == nil)
    return;
  NSSize need = [c cellSize];
  NSRect f = [v frame];
  // Labels that wrap over several lines are sized by their height
  if (f.size.height > need.height * 1.6)
    return;
  if (need.width > f.size.width + 0.5)
    [clipped addObject:v];
}

static void walkView(NSView *v)
{
  if (v == nil || !firstVisit(v))
    return;
  if ([v toolTip])
    [v setToolTip:tr([v toolTip])];
  if ([v isKindOfClass:[NSPopUpButton class]]) {
    walkMenu([(NSPopUpButton *)v menu]);
    [(NSPopUpButton *)v synchronizeTitleAndSelectedItem];
  } else if ([v isKindOfClass:[NSButton class]]) {
    NSButton *b = (NSButton *)v;
    [b setTitle:tr([b title])];
    if ([[b alternateTitle] length])
      [b setAlternateTitle:tr([b alternateTitle])];
    if ([b imagePosition] != NSImageOnly)
      checkFit(b, [b title]);
  } else if ([v isKindOfClass:[NSTextField class]]) {
    NSTextField *t = (NSTextField *)v;
    if (![t isEditable]) {
      [t setStringValue:tr([t stringValue])];
      checkFit(t, [t stringValue]);
    }
    NSString *ph = [[t cell] placeholderString];
    if ([ph length])
      [[t cell] setPlaceholderString:tr(ph)];
  } else if ([v isKindOfClass:[NSBox class]]) {
    [(NSBox *)v setTitle:tr([(NSBox *)v title])];
  } else if ([v isKindOfClass:[NSMatrix class]]) {
    CGFloat need = 0;
    for (NSCell *c in [(NSMatrix *)v cells]) {
      [c setTitle:tr([c title])];
      if ([[c title] length])
        need = MAX(need, [c cellSize].width);
    }
    if (map != nil && need > [(NSMatrix *)v cellSize].width + 0.5)
      [clipped addObject:v];
  } else if ([v isKindOfClass:[NSTabView class]]) {
    for (NSTabViewItem *i in [(NSTabView *)v tabViewItems]) {
      [i setLabel:tr([i label])];
      walkView([i view]);
    }
  } else if ([v isKindOfClass:[NSTableView class]]) {
    for (NSTableColumn *c in [(NSTableView *)v tableColumns])
      [[c headerCell] setStringValue:tr([[c headerCell] stringValue])];
  }
  if (![v isKindOfClass:[NSTabView class]])
    for (NSView *s in [v subviews])
      walkView(s);
}

static CGFloat needWidth(NSView *v)
{
  if ([v isKindOfClass:[NSMatrix class]]) {
    CGFloat need = 0;
    for (NSCell *c in [(NSMatrix *)v cells])
      if ([[c title] length])
        need = MAX(need, [c cellSize].width);
    return ceil(need);
  }
  return ceil([[(id)v cell] cellSize].width);
}

static BOOL freeRect(NSView *v, NSRect r, NSArray *ignore);

// Radio groups widen their cells, growing to the right
static BOOL fitMatrix(NSMatrix *m)
{
  NSSize cs = [m cellSize];
  CGFloat delta = needWidth(m) + 2 - cs.width;
  NSRect g = [m frame];
  g.size.width += delta * [m numberOfColumns];
  if (!freeRect(m, g, nil))
    return NO;
  cs.width += delta;
  [m setCellSize:cs];
  [m setFrame:g];
  return YES;
}

static BOOL freeRect(NSView *v, NSRect r, NSArray *ignore)
{
  NSView *sup = [v superview];
  NSRect b = [sup bounds];
  if (NSMinX(r) < 4 || NSMaxX(r) > NSMaxX(b) - 4)
    return NO;
  for (NSView *s in [sup subviews]) {
    if (s == v || [ignore containsObject:s])
      continue;
    if (NSIntersectsRect(NSInsetRect([s frame], 1, 1), r))
      return NO;
  }
  return YES;
}

static BOOL isPushButton(NSView *v)
{
  return [v isKindOfClass:[NSButton class]] && ![v isKindOfClass:[NSPopUpButton class]] &&
         [[(NSButton *)v cell] isBordered] && [v frame].size.height >= 20;
}

// Push buttons in one row: widen the ones that need it and pack the row
// again, anchored at the side of the window it sits nearer to.
static BOOL fitRow(NSView *v)
{
  NSView *sup = [v superview];
  NSMutableArray *row = [NSMutableArray array];
  for (NSView *s in [sup subviews])
    if (isPushButton(s) && fabs(NSMidY([s frame]) - NSMidY([v frame])) < 2)
      [row addObject:s];
  [row sortUsingComparator:^NSComparisonResult(NSView *a, NSView *b) {
    return NSMinX([a frame]) < NSMinX([b frame]) ? NSOrderedAscending : NSOrderedDescending;
  }];
  CGFloat left = NSMinX([[row firstObject] frame]);
  CGFloat right = NSMaxX([[row lastObject] frame]);
  NSMutableArray *gaps = [NSMutableArray array];
  for (NSUInteger i = 1; i < [row count]; i++)
    [gaps addObject:@(NSMinX([row[i] frame]) - NSMaxX([row[i - 1] frame]))];
  // Buttons of a row keep one width, the widest one needs
  CGFloat w = 0;
  BOOL same = YES;
  for (NSView *b in row) {
    w = MAX(w, MAX(needWidth(b) + 2, [b frame].size.width));
    if (fabs([b frame].size.width - [[row firstObject] frame].size.width) > 0.5)
      same = NO;
  }
  CGFloat total = 0;
  NSMutableArray *widths = [NSMutableArray array];
  for (NSView *b in row) {
    CGFloat bw = same ? w : MAX(needWidth(b) + 2, [b frame].size.width);
    [widths addObject:@(bw)];
    total += bw;
  }
  for (NSNumber *g in gaps)
    total += [g doubleValue];
  BOOL anchorRight = (NSMaxX([sup bounds]) - right) < left;
  CGFloat x = anchorRight ? right - total : left;
  NSMutableArray *frames = [NSMutableArray array];
  for (NSUInteger i = 0; i < [row count]; i++) {
    NSRect f = [row[i] frame];
    f.origin.x = x;
    f.size.width = [widths[i] doubleValue];
    [frames addObject:[NSValue valueWithRect:f]];
    x += f.size.width + (i < [gaps count] ? [gaps[i] doubleValue] : 0);
  }
  for (NSUInteger i = 0; i < [row count]; i++)
    if (!freeRect(row[i], [frames[i] rectValue], row))
      return NO;
  for (NSUInteger i = 0; i < [row count]; i++) {
    [row[i] setFrame:[frames[i] rectValue]];
    [clipped removeObject:row[i]];
  }
  return YES;
}

// A label grows to the right; an input field right of it gives up the room.
static BOOL fitLabel(NSView *v)
{
  NSRect f = [v frame];
  CGFloat delta = needWidth(v) + 2 - f.size.width;
  BOOL rightAligned = [v isKindOfClass:[NSTextField class]] &&
                      [(NSTextField *)v alignment] == NSRightTextAlignment;
  NSRect g = f;
  g.size.width += delta;
  if (rightAligned)
    g.origin.x -= delta;
  if (freeRect(v, g, nil)) {
    [v setFrame:g];
    return YES;
  }
  // The other direction
  g = f;
  g.size.width += delta;
  if (!rightAligned)
    g.origin.x -= delta;
  if (freeRect(v, g, nil)) {
    [v setFrame:g];
    return YES;
  }
  // Take the room from an input field right next to it
  g = f;
  g.size.width += delta;
  for (NSView *s in [[v superview] subviews]) {
    if (s == v || ![s isKindOfClass:[NSTextField class]] || ![(NSTextField *)s isEditable])
      continue;
    NSRect sf = [s frame];
    if (NSIntersectsRect(sf, g) && NSMinX(sf) >= NSMaxX(f) - 1 && sf.size.width - delta >= 60) {
      sf.origin.x += delta;
      sf.size.width -= delta;
      if (freeRect(v, g, @[ s ])) {
        [s setFrame:sf];
        [v setFrame:g];
        return YES;
      }
    }
  }
  return NO;
}

static void fit(void)
{
  for (NSView *v in [clipped copy]) {
    if (![clipped containsObject:v])
      continue;
    BOOL ok = [v isKindOfClass:[NSMatrix class]] ? fitMatrix((NSMatrix *)v)
              : isPushButton(v) ? fitRow(v) : fitLabel(v);
    if (ok) {
      [clipped removeObject:v];
      printf("FIXED '%s' -> %s\n", [([v isKindOfClass:[NSButton class]] ? [(id)v title] : [(id)v stringValue]) UTF8String],
             [NSStringFromRect([v frame]) UTF8String]);
    }
  }
  for (NSView *v in clipped) {
    NSString *t = [v isKindOfClass:[NSButton class]] ? [(id)v title]
                  : [v isKindOfClass:[NSMatrix class]] ? [[[(NSMatrix *)v cells] valueForKey:@"title"] componentsJoinedByString:@"|"]
                  : [(id)v stringValue];
    printf("CLIP %s '%s' need %.0f have %.0f at %s in %s\n", [NSStringFromClass([v class]) UTF8String],
           [t UTF8String], needWidth(v), [v frame].size.width, [NSStringFromRect([v frame]) UTF8String],
           [NSStringFromRect([[v superview] bounds]) UTF8String]);
  }
}

static NSView *findAt(NSView *v, NSString *cls, NSPoint p)
{
  if ([NSStringFromClass([v class]) isEqualToString:cls] &&
      fabs([v frame].origin.x - p.x) < 0.6 && fabs([v frame].origin.y - p.y) < 0.6)
    return v;
  for (NSView *s in [v subviews]) {
    NSView *r = findAt(s, cls, p);
    if (r)
      return r;
  }
  if ([v isKindOfClass:[NSTabView class]])
    for (NSTabViewItem *i in [(NSTabView *)v tabViewItems]) {
      NSView *r = findAt([i view], cls, p);
      if (r)
        return r;
    }
  return nil;
}

// Explicit frames for dialogs that the automatic fitting cannot lay out:
// [{class, at = "{x, y}" (original origin), frame, mask?, cellWidth?}],
// a class "window" entry sets the first window's content size.
static void applyFixups(GormDocument *doc, NSArray *fixups)
{
  // Look everything up first: moved views must not be found again
  NSMutableArray *targets = [NSMutableArray array];
  for (NSDictionary *f in fixups) {
    id target = nil;
    for (id o in [doc objects]) {
      if ([[f objectForKey:@"class"] isEqualToString:@"window"]) {
        if ([o isKindOfClass:[NSWindow class]] && [[o title] isEqualToString:[f objectForKey:@"title"]])
          target = o;
      } else if ([o isKindOfClass:[NSWindow class]]) {
        target = findAt([o contentView], [f objectForKey:@"class"], NSPointFromString([f objectForKey:@"at"]));
      } else if ([o isKindOfClass:[NSView class]]) {
        target = findAt(o, [f objectForKey:@"class"], NSPointFromString([f objectForKey:@"at"]));
      }
      if (target)
        break;
    }
    if (target == nil) {
      printf("FIXUP NOT FOUND %s\n", [[f description] UTF8String]);
      exit(1);
    }
    [targets addObject:target];
  }
  for (NSUInteger i = 0; i < [fixups count]; i++) {
    NSDictionary *f = fixups[i];
    id t = targets[i];
    if ([t isKindOfClass:[NSWindow class]]) {
      [t setContentSize:NSSizeFromString([f objectForKey:@"size"])];
      continue;
    }
    if ([f objectForKey:@"mask"])
      [t setAutoresizingMask:[[f objectForKey:@"mask"] intValue]];
    if ([f objectForKey:@"cellWidth"]) {
      NSSize cs = [t cellSize];
      cs.width = [[f objectForKey:@"cellWidth"] doubleValue];
      [t setCellSize:cs];
    }
    [t setFrame:NSRectFromString([f objectForKey:@"frame"])];
  }
}

static void walk(GormDocument *doc)
{
  for (id o in [doc objects]) {
    if ([o isKindOfClass:[NSWindow class]]) {
      if (!firstVisit(o))
        continue;
      [o setTitle:tr([o title])];
      walkView([o contentView]);
    } else if ([o isKindOfClass:[NSMenu class]]) {
      walkMenu(o);
    } else if ([o isKindOfClass:[NSView class]]) {
      walkView(o);
    }
  }
}

int main(int argc, char **argv)
{
  @autoreleasepool {
    if (argc < 3) {
      fprintf(stderr, "usage: %s extract|apply file.gorm [map.plist]\n", argv[0]);
      return 2;
    }
    BOOL apply = strcmp(argv[1], "apply") == 0;
    [NSApplication sharedApplication];
    [NSApp setDelegate:[EditDelegate new]];
    found = [NSMutableOrderedSet new];
    visited = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    clipped = [NSMutableArray new];
    missing = [NSMutableSet new];
    if (apply) {
      map = [NSDictionary dictionaryWithContentsOfFile:[NSString stringWithUTF8String:argv[3]]];
      if (map == nil) {
        fprintf(stderr, "cannot read map\n");
        return 1;
      }
    }
    NSURL *url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[2]]];
    NSError *err = nil;
    GormDocument *doc = [[GormDocument alloc] initWithContentsOfURL:url
                                                             ofType:@"GSGormFileType"
                                                              error:&err];
    if (doc == nil) {
      NSLog(@"open failed: %@", err);
      return 1;
    }
    if (apply && argc > 4 && argv[4][0] != '-') {
      NSDictionary *all = [NSDictionary dictionaryWithContentsOfFile:[NSString stringWithUTF8String:argv[4]]];
      NSArray *fx = [all objectForKey:[[NSString stringWithUTF8String:argv[2]] lastPathComponent]];
      if (fx == nil)
        fx = [all objectForKey:[NSString stringWithUTF8String:argv[5]]];
      if (fx)
        applyFixups(doc, fx);
    }
    walk(doc);
    if (apply)
      fit();
    if (!apply) {
      NSData *d = [NSJSONSerialization dataWithJSONObject:[found array] options:NSJSONWritingPrettyPrinted error:NULL];
      fwrite([d bytes], 1, [d length], stdout);
      fflush(stdout);
      // GormCore crashes tearing the document down; nothing is left to do.
      _exit(0);
    }
    for (NSString *s in missing)
      printf("MISSING '%s'\n", [s UTF8String]);
    if (![doc writeToURL:url ofType:@"GSGormFileType" error:&err]) {
      NSLog(@"save failed: %@", err);
      return 1;
    }
    fflush(stdout);
    _exit(0);
  }
  return 0;
}
