A clip view that copies on scroll copies the part of the document that stays in view and marks the rest for display. The rest was computed from the copied rectangle moved by the scrolled distance, but the bounds of a clip view are in the document's coordinates: the copied part is the same rectangle before and after the scroll (the intersection of the old and the new bounds). Moving it once more made the marked strip twice as deep as the strip that came into view, so a scroll by three rows drew six, and on the side the view came from nothing was marked that needed it.

Example: bounds 0..100, scrolled to 30..130. The copied part is 30..100; what came into view is 100..130. The code marked 70..130.

With this change the strips around the copied rectangle are computed from the rectangle itself. `Tests/gui/NSClipView/scrollRedraw.m` scrolls a document of gray bands in a window, checks the rectangle the document is asked to draw and reads the pixels back, for a flipped and an unflipped document, for a scroll in each direction, a scroll farther than the view and two scrolls before one display. Under Xvfb:

```
before:   8 Passed, 4 Failed
          Failed test: scrollRedraw.m:119 ... scrolling down draws the strip that came into view
          Failed test: scrollRedraw.m:126 ... scrolling up draws the strip that came into view
          Failed test: scrollRedraw.m:133 ... scrolling sideways draws the strip that came into view
          Failed test: scrollRedraw.m:154 ... a document that is not flipped draws the strip that came into view
with fix: 12 Passed, 0 Failed
```
