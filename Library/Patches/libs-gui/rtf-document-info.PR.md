RTF files lose their title, author, subject, keywords, comment, company and copyright when an application reads and writes them: the reader skips the `\info` group and the writer never emits one.

Reproducer (AppKit only):

```objc
#import <AppKit/AppKit.h>

int main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];

  [NSApplication sharedApplication];
  NSAttributedString *text = [[NSAttributedString alloc]
    initWithString: @"Body text"];
  NSDictionary *info = [NSDictionary dictionaryWithObjectsAndKeys:
    @"A Title", NSTitleDocumentAttribute,
    @"Jane Doe", NSAuthorDocumentAttribute,
    [NSArray arrayWithObjects: @"rtf", @"info", nil],
      NSKeywordsDocumentAttribute,
    nil];
  NSData *rtf = [text RTFFromRange: NSMakeRange(0, [text length])
                documentAttributes: info];
  NSString *source = @"{\\rtf1\\ansi{\\info{\\title A Title}"
    @"{\\author Jane Doe}{\\keywords rtf, info}}Body text}";
  NSDictionary *readInfo = nil;
  NSAttributedString *read = [[NSAttributedString alloc]
    initWithRTF: [source dataUsingEncoding: NSASCIIStringEncoding]
    documentAttributes: &readInfo];

  fprintf(stderr, "converter bundle: %s\n", [[[NSBundle bundleForClass:
    NSClassFromString(@"RTFConsumer")] bundlePath] UTF8String]);
  fprintf(stderr, "written RTF:\n%s\n", (const char *)[[[NSString alloc]
    initWithData: rtf encoding: NSASCIIStringEncoding] UTF8String]);
  fprintf(stderr, "read text: \"%s\"\n", [[read string] UTF8String]);
  fprintf(stderr, "read title: %s\n", [[[readInfo objectForKey:
    NSTitleDocumentAttribute] description] UTF8String]);
  fprintf(stderr, "read author: %s\n", [[[readInfo objectForKey:
    NSAuthorDocumentAttribute] description] UTF8String]);
  fprintf(stderr, "read keywords: %s\n", [[[readInfo objectForKey:
    NSKeywordsDocumentAttribute] description] UTF8String]);
  RELEASE(pool);
  return 0;
}
```

Built with `clang $(gnustep-config --objc-flags) rtf.m -o rtf $(gnustep-config --gui-libs)`, run with `xvfb-run -a ./rtf -GSTheme GNUstep -GSScaleFactor 1`, once with the RTFConverter bundle built from master and once with the one from this change (each copied in turn into the user's Bundles/TextConverters directory under a distinct name; the first line shows which one loaded).

master:

```
converter bundle: <user library>/Bundles/TextConverters/RTFConverterTest.bundle
written RTF:
{\rtf1\ansi\ansicpg1252\cocoartf102Body text}
read text: "Body text"
read title: (null)
read author: (null)
read keywords: (null)
```

with this change:

```
converter bundle: <user library>/Bundles/TextConverters/RTFConverterTest.bundle
written RTF:
{\rtf1\ansi\ansicpg1252\cocoartf102{\info{\title A Title}{\author Jane Doe}{\keywords rtf, info}}
Body text}
read text: "Body text"
read title: A Title
read author: Jane Doe
read keywords: (rtf, info)
```

The reader now stores the text of `\title`, `\subject`, `\author`, `\keywords` (as an array), `\doccomm`, `\company` and `\copyright` groups in the matching `NS*DocumentAttribute` and keeps it out of the document text, the writer writes them back, and `\readonlydoc` maps to `NSReadOnlyDocumentAttribute`. The new test `Tests/gui/NSAttributedString/rtfDocumentInfo.m` fails 10 of its 12 checks on master and passes all 12 with the change (`gnustep-tests`, run with `-GSTheme GNUstep -GSScaleFactor 1`).

This touches the same functions as #1043 (`GSRTFgenericRTFcommand` and the producer's `documentAttributes`) but not the same attributes: #1043 persists margins, paper size, view settings and paragraph spacing, not the info group. The two textually conflict, so this should be rebased once #1043 is merged.

cc @pkgdemon
