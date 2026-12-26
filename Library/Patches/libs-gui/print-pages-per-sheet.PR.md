Printing with "Pages per Sheet" greater than one puts the pages in places that overlap or fall off the paper (four per sheet run past the right edge and print two pages on top of each other).

The new test prints views to PDF and records where each page lands on the 612x792 page box (the page rects transformed through the CTM), with and without margins, one or several pages per sheet, and with a partly filled last sheet. It checks that every print operation runs, how many sheets are begun and ended, and the position of every page. It also prints to PostScript with margins and checks that the document and page bounding boxes agree and enclose every page. On master 43 checks pass and 21 fail, page positions and bounding boxes, for example:

```
Failed test:     nup.m:153 ... nup 4, 4 pages, margins 0 0 0 0: pages in place: {x = 0; y = 396; width = 306; height = 396} {x = 306; y = 792; width = 306; height = 396} {x = 306; y = 792; width = 306...
Failed test:     nup.m:153 ... nup 6, 6 pages, margins 0 0 0 0: pages in place: {x = 270.353; y = -1.65543e-14; width = 170.824; height = 132} {x = 99.5294; y = 132; width = 170.824; height = 132} {x ...
```

With the change all 64 pass. The test was run on Xvfb with `-GSTheme GNUstep -GSScaleFactor 1` and skips only where no GUI backend and display are available.

NSPrintOperation now picks the grid of columns and rows (and whether the sheet is turned) that shows the pages largest, and places each page in its cell of the sheet, instead of NSView doing a fixed two-row placement in -beginPageInRect:atPlacement:. It overlaps in NSPrintOperation.m with the margin handling in #1036 and will need a trivial rebase whichever of the two lands second.

cc @pkgdemon
