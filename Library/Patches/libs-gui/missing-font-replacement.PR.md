On a system without Helvetica, `+[NSFont fontWithName:size:]` replaces it with the system font, but only after some role font, such as the system font, has been requested. When Helvetica, Courier or one of their variants is the first font asked for, the result is nil, because the table that names the system font has not been filled yet. Usually the application icon window hides this by asking for the system font at launch; with #930 and `GSSuppressAppIcon` set, there is no such window, so this should go in before #930.

The new test uses a font enumerator with a single font, so it needs neither a backend nor a system without Helvetica:

```
gui/NSFont/replacement.m, master:
Failed test:       replacement.m:66 ... a missing Helvetica is replaced when it is the first font requested
Failed test:       replacement.m:69 ... a missing Helvetica-Bold and Courier are replaced
Passed test:       replacement.m:71 ... other missing fonts are not replaced
Passed test:       replacement.m:73 ... the system font is found afterwards

with this change: 4 passed
```

`init_font_roles()` now does its own check and locking and is also called from `-_replacementFontName`, the other place that reads the table.

cc @pkgdemon
