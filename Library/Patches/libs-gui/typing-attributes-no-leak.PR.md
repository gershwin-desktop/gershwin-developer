`-[NSCell _nonAutoreleasedTypingAttributes]` returns a retained dictionary with a fresh `NSMutableParagraphStyle`. Three callers never release it: the truncating branch of `-[NSCell _drawText:inFrame:]`, the placeholder path of `-[NSTextFieldCell _drawAttributedString]` and `-[NSSecureTextFieldCell _replacementAttributedString]`. Every draw of such a cell leaks a dictionary and a paragraph style.

The new test `Tests/gui/NSCell/typingAttributesLeaks.m` draws each cell ten times and counts the paragraph styles left over. On master:

```
Failed test: typingAttributesLeaks.m:78 ... truncated text drawing frees its attributes (10 more styles)
Failed test: typingAttributesLeaks.m:85 ... text field placeholder drawing frees its attributes (10 more styles)
Failed test: typingAttributesLeaks.m:90 ... secure text field drawing frees its attributes (10 more styles)
```

With this change:

```
Passed test: typingAttributesLeaks.m:78 ... truncated text drawing frees its attributes (0 more styles)
Passed test: typingAttributesLeaks.m:85 ... text field placeholder drawing frees its attributes (0 more styles)
Passed test: typingAttributesLeaks.m:90 ... secure text field drawing frees its attributes (0 more styles)
```

The rest of the gui test suite gives the same results with and without the change.

This releases the dictionary in all three places, as the other callers already do.

cc @pkgdemon
