Title: NSColorList: do not read every color list file for the System list

`+[NSColor initialize]` asks `NSColorList` for the System list, so every application finds and unarchives every `.clr` file in all `Library/Colors` directories while it starts, although only the System list is needed then. With a single 58 KB list in `~/Library/Colors`:

```
$ valgrind --tool=callgrind TextEdit.app/TextEdit -GSTheme GNUstep   # launch to idle
before: 664.7M instructions, of them 82.5M in +[NSColorList _loadAvailableColorLists:]
after:  580.7M instructions, _loadAvailableColorLists: not called
```

The System lookup is now answered without scanning; the files are read the first time `+availableColorLists`, `+colorListNamed:` with another name, or `-writeToFile:` needs them. `+availableColorLists` still returns all lists.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-gui/pull/1080 (branch probonopd:fix-colorlists-on-demand)
