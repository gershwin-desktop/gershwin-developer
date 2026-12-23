Title: NSColorList: do not read every color list file for the System list

This is part of an effort to make GNUstep applications launch faster.

`+[NSColor initialize]` asks `NSColorList` for the System list, so every application finds and unarchives every `.clr` file in all `Library/Colors` directories while it starts, although only the System list is needed then. With a single 58 KB list in the user's `Library/Colors`, for a tool that only calls `[NSApplication sharedApplication]` (callgrind):

```
master:   399.8M instructions, of them 81.8M in +[NSColorList _loadAvailableColorLists:]
this PR:  317.7M instructions
```

A lookup of the System list now reads at most the first `System.clr` of the standard directories and puts it where the full load puts it, between the list of the theme and the default list. The other files are read the first time `+availableColorLists`, `+colorListNamed:` with another name, or `-writeToFile:` needs them, and that load keeps the System list that was already handed out.

The new test covers a stored System list, themes with and without colors, a change of theme and `+availableColorLists`:

```
gui/NSColorList/systemList.m
master:                       13 passed
previous version of this PR:   7 passed, 6 failed
this PR:                      13 passed
```

One difference remains: when `NSColorList` is asked for "System" before `NSColor` is used at all, and other color lists are stored but no `System.clr`, that first lookup returns nil, where master returns the default list.

cc @pkgdemon

