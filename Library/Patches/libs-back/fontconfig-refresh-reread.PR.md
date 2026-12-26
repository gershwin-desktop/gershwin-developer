`-[NSFontManager refreshAvailableFonts]` rebuilds the font lists from fontconfig, but a running process still holds the configuration it read at start-up, so a font installed after launch is never found, however often the lists are refreshed.

Reproducer (a font is copied into a fontconfig directory, `fc-cache -f` is run on it, then the font manager is refreshed):

```
$ FONTCONFIG_FILE=test.conf ./ft fonts -GSBackend backold
before=0 after=0
$ FONTCONFIG_FILE=test.conf ./ft fonts -GSBackend backnew
before=0 after=1
```

`FCFontEnumerator` now overrides `-refreshFontCache` and calls `FcInitReinitialize()` before the lists are rebuilt. `FcInitBringUptoDate()` does not help here: it only looks at the disk once per rescan interval, 30 seconds by default.

cc @pkgdemon
