Since #674 the typesetter breaks before every East Asian glyph, but it does not know which of them may not start or end a line, so a line can begin with an ideographic full stop, a closing bracket or a small kana and end with an opening bracket, and it never breaks between an ideograph and the Latin text next to it (it breaks before the preceding ideograph instead).

The program below lays out each string in a container a few characters wide (measured in hiragana widths) and prints the lines, separated by `|`:

```objc
#import <AppKit/AppKit.h>

static CGFloat em;

static NSLayoutManager *
layout(NSString *text, CGFloat width)
{
  NSFont *font = [NSFont userFontOfSize: 12.0];
  NSTextStorage *ts = [[NSTextStorage alloc] initWithString: text
    attributes: [NSDictionary dictionaryWithObject: font
                                            forKey: NSFontAttributeName]];
  NSLayoutManager *lm = [NSLayoutManager new];
  NSTextContainer *tc = [[NSTextContainer alloc] initWithContainerSize:
    NSMakeSize(width, 10000)];

  [tc setLineFragmentPadding: 0.0];
  [ts addLayoutManager: lm];
  [lm addTextContainer: tc];
  [lm glyphRangeForTextContainer: tc];
  return lm;
}

static void
show(NSString *text, CGFloat chars)
{
  NSLayoutManager *lm = layout(text, em * chars);
  NSMutableArray *lines = [NSMutableArray array];
  NSUInteger i = 0;
  NSUInteger n;

  n = [lm numberOfGlyphs];
  while (i < n)
    {
      NSRange r;

      [lm lineFragmentRectForGlyphAtIndex: i effectiveRange: &r];
      [lines addObject: [text substringWithRange:
        [lm characterRangeForGlyphRange: r actualGlyphRange: NULL]]];
      i = NSMaxRange(r);
    }
  printf("%-16s -> %s\n", [text UTF8String],
    [[lines componentsJoinedByString: @" | "] UTF8String]);
}

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];

  [NSApplication sharedApplication];
  {
    NSLayoutManager *lm = layout(@"ああああああああ", 10000);

    em = NSWidth([lm usedRectForTextContainer:
      [[lm textContainers] objectAtIndex: 0]]) / 8.0;
  }
  show(@"ああああ。ああ", 4.5);
  show(@"あああ「ああ", 4.5);
  show(@"あああッああ", 3.5);
  show(@"ああああabcdef", 4.1);
  [pool release];
  return 0;
}
```

master:

```
ああああ。ああ -> ああああ | 。ああ
あああ「ああ -> あああ「 | ああ
あああッああ -> あああ | ッああ
ああああabcdef -> あああ | あab | cde | f
```

with this change:

```
ああああ。ああ -> あああ | あ。ああ
あああ「ああ -> あああ | 「ああ
あああッああ -> ああ | あッあ | あ
ああああabcdef -> ああああ | abc | def
```


The new test `Tests/gui/GSHorizontalTypesetter/kinsoku.m`, run as `cd Tests && xvfb-run -a gnustep-tests gui/GSHorizontalTypesetter/kinsoku.m`, against current master:

```
Failed test:  kinsoku.m:82 ... a line does not start with an ideographic full stop
Failed test:  kinsoku.m:86 ... a line does not start with the glyph that follows an opening bracket
Failed test:  kinsoku.m:88 ... an opening bracket moves to the next line
Failed test:  kinsoku.m:92 ... a line does not start with a small kana
Failed test:  kinsoku.m:96 ... a line breaks between an ideograph and Latin text after it
```

and with this change:

```
Passed test:  kinsoku.m:82 ... a line does not start with an ideographic full stop
Passed test:  kinsoku.m:86 ... a line does not start with the glyph that follows an opening bracket
Passed test:  kinsoku.m:88 ... an opening bracket moves to the next line
Passed test:  kinsoku.m:92 ... a line does not start with a small kana
Passed test:  kinsoku.m:96 ... a line breaks between an ideograph and Latin text after it
```

The change adds two small tables, characters that may not start a line and characters that may not end one (JIS X 4051 / UAX #14 classes), and `-breakLineByWordWrappingBefore:` skips a break position they forbid and looks further back, as it already does for non-breaking positions; the other tests in `gui/GSHorizontalTypesetter` are unchanged. The CJK ideograph range check from #674 is left as it is, except that fullwidth forms (U+FF01-FF60) now count as East Asian too.

cc @pkgdemon

