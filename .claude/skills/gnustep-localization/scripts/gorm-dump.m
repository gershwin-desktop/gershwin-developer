/*
 * Prints the view tree of every window/panel in a .gorm (class, frame,
 * title). Read-only: nothing is saved. Owner outlets that the stub class
 * does not declare only produce warnings on stderr.
 *
 *   gorm-dump path/to/Foo.gorm [OwnerClassName]
 */
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static void dump(NSView *v, int depth)
{
  NSString *t = [v respondsToSelector:@selector(title)] ? [(id)v title] : @"";

  printf("%*s%s %s '%s'%s\n", depth * 2, "", [NSStringFromClass([v class]) UTF8String],
         [NSStringFromRect([v frame]) UTF8String], [[t description] UTF8String],
         [v isHidden] ? " hidden" : "");
  for (NSView *s in [v subviews])
    dump(s, depth + 1);
}

int main(int argc, char **argv)
{
  @autoreleasepool {
    if (argc < 2) {
      fprintf(stderr, "usage: %s file.gorm [OwnerClass]\n", argv[0]);
      return 2;
    }
    [NSApplication sharedApplication];
    // The owner's class usually lives in the app; register an empty stand-in
    // so the nib's File's Owner resolves.
    NSString *ownerName = argc > 2 ? [NSString stringWithUTF8String:argv[2]] : @"NSObject";
    Class ownerClass = NSClassFromString(ownerName);
    if (ownerClass == Nil) {
      ownerClass = objc_allocateClassPair([NSObject class], [ownerName UTF8String], 0);
      objc_registerClassPair(ownerClass);
    }
    id owner = [ownerClass new];
    NSMutableArray *top = [NSMutableArray array];
    NSDictionary *table = @{NSNibOwner : owner, NSNibTopLevelObjects : top};

    if (![NSBundle loadNibFile:[NSString stringWithUTF8String:argv[1]]
             externalNameTable:table
                      withZone:NSDefaultMallocZone()]) {
      fprintf(stderr, "cannot load %s\n", argv[1]);
      return 1;
    }
    for (id o in top) {
      if ([o isKindOfClass:[NSWindow class]]) {
        printf("%s '%s' %s\n", [NSStringFromClass([o class]) UTF8String], [[o title] UTF8String],
               [NSStringFromRect([o frame]) UTF8String]);
        dump([o contentView], 1);
      } else {
        printf("top-level %s\n", [NSStringFromClass([o class]) UTF8String]);
      }
    }
  }
  return 0;
}
