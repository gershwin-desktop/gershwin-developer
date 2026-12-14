Printing with "Pages per Sheet" greater than one puts the pages in places that overlap or fall off the paper (four per sheet run past the right edge and print two pages on top of each other).

The new test prints a view of N pages to PDF with NSPrintPagesPerSheet = N and records where each page lands on the 612x792 page box (the page rects transformed through the CTM). On master:

```
$ cd Tests && gnustep-tests gui/NSPrintOperation/nup.m
Failed test:  nup.m:93 ... nup 4: every page lies on the 612x792 sheet: {x = 0; y = 396; width = 306; height = 396} {x = 306; y = 792; width = 306; height = 396} {x = 306; y = 792; width = 306; height = 396} {x = 612; y = 79...
Failed test:  nup.m:94 ... nup 4: pages on one sheet do not overlap
Failed test:  nup.m:93 ... nup 6: every page lies on the 612x792 sheet: {x = 270.353; y = -1.65543e-14; width = 170.824; height = 132} {x = 99.5294; y = 132; ...
Failed test:  nup.m:94 ... nup 6: pages on one sheet do not overlap
Failed test:  nup.m:93 ... nup 8: every page lies on the 612x792 sheet: ...
Failed test:  nup.m:94 ... nup 8: pages on one sheet do not overlap
      6 Passed tests
      6 Failed tests
```

With the change all 12 pass, for example 4 per sheet:

```
Passed test:  nup.m:93 ... nup 4: every page lies on the 612x792 sheet: {x = 0; y = 396; width = 306; height = 396} {x = 306; y = 396; width = 306; height = 396} {x = 0; y = 0; width = 306; height = 396} {x = 306; y = 0; width = 306; height = 396}
```

NSPrintOperation now picks the grid of columns and rows (and whether the sheet is turned) that shows the pages largest, and places each page in its cell of the sheet, instead of NSView doing a fixed two-row placement in -beginPageInRect:atPlacement:. The test skips itself where the PDF operation (ghostscript) is unavailable, and was run on Xvfb with `-GSTheme GNUstep -GSScaleFactor 1`. It overlaps in NSPrintOperation.m with the margin handling in #1036 and will need a trivial rebase whichever of the two lands second.

cc @pkgdemon
