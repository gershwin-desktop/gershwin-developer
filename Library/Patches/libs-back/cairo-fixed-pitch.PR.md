With the cairo backend, `-[NSFont isFixedPitch]` returns NO for every font, monospaced ones included, because `CairoFontInfo` never sets `isFixedPitch`. The other backends (xlib, winlib, xdps) do. Code that relies on the flag, such as tab stops measured in character widths, then treats a monospaced font as proportional.

```objc
#import <AppKit/AppKit.h>

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  NSFont *f;

  [NSApplication sharedApplication];
  f = [NSFont userFixedPitchFontOfSize: 12];
  printf("%s isFixedPitch=%d\n", [[f fontName] UTF8String], [f isFixedPitch]);
  f = [NSFont userFontOfSize: 12];
  printf("%s isFixedPitch=%d\n", [[f fontName] UTF8String], [f isFixedPitch]);
  [pool release];
  return 0;
}
```

master:

```
NimbusMonoPS-Regular isFixedPitch=0
Inter-Medium isFixedPitch=0
```

with this change:

```
NimbusMonoPS-Regular isFixedPitch=1
Inter-Medium isFixedPitch=0
```

The flag now comes from `FT_IS_FIXED_WIDTH` of the FreeType face behind the scaled font.

cc @pkgdemon
