Title: x11: open the input method on the first key event

Every application opens the X input method while it starts. `XOpenIM` parses the locale's Compose file and needs several round trips to the X server, although many applications never take text input and none needs it before the first key event:

```
$ valgrind --tool=callgrind TextEdit.app/TextEdit -GSTheme GNUstep   # launch to idle
before: 663.5M instructions
after:  606.6M instructions
```

The input method is now opened just before the first key event is filtered, or when a text conversation becomes active, and the window that already has the focus gets its input context then. Dead keys work from the first key: typing `dead_acute e` into a new TextEdit window gives `é`.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-back/pull/274 (branch probonopd:fix-xim-open-on-first-key)
