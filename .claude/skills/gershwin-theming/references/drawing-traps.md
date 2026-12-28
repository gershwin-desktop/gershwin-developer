# Traps that silently break a theme

### -colors returns nil unless the bundle ships ThemeColors.clr

`[super colors]` is nil for a theme with no `Resources/ThemeColors.clr`. A
subclass written as

```objc
NSColorList *base = [super colors];
if (base == nil) return base;          /* WRONG: your overrides never ship */
```

silently hands out the stock system colors, and `controlBackgroundColor` comes out the
wrong gray. Build the list unconditionally:

```objc
platinum = [[NSColorList alloc] initWithName: @"System"];   /* name asserted */
/* copy base if it exists, then apply your overrides */
```

`+[NSColor themeDidActivate:]` fills in every key your list omits from the
default list, so a list holding only your overrides is correct and complete.
Cache it in a static: it is rebuilt on every activation otherwise.

A list that comes straight out of the bundle is **not editable** once the
bundle lives in `/System`, and that filling-in then raises
`NSColorListNotEditableException`: the activation is cut short before
`NSSystemColorsDidChangeNotification`, and every application logs the exception
on every theme activation. Hand out a copy that accepts the additions:

```objc
NSColorList *list = [super colors];
if (list == nil || [list isEditable]) return list;
/* copy every key into [[NSColorList alloc] initWithName: [list name]] */
```

### Drawn images have to be registered under the name they already have

To replace `common_SwitchOn`, `common_RadioOff`, `common_3DArrowDown` and
friends with art you draw (`NSCustomImageRep` + `initWithDrawSelector:delegate:`),
register the new image under **the old image's own name**, not the name you
looked it up by - several names resolve to one registered image (`NSSwitch` and
`common_SwitchOff` both land on `GSSwitch`), and anything else is never found:

```objc
NSImage  *old = [NSImage imageNamed: name];
NSString *registered = AUTORELEASE([([old name] ? [old name] : name) copy]);
[old setName: nil];
[image setName: registered];
```

Copy that string. Unregistering is what releases the old image, and the name
belongs to it. Do this from `-activate` (after `[super activate]`): the images
are drawn on demand and only make sense once the theme is current.

This is **one-way** as written. Keep the displaced image (retain it before
taking the name away, which is what releases it) and put it back in
`-deactivate`, or the name points at your drawing for the rest of the process
and the theme after yours shows GNUstep's fallback icons instead of its own.
See gnustep-theme-switching.

### Scroller cells must be named or they die

`cellForScroller*` hands ownership to the theme through
`[self setName:<GSScroller*> forElement: cell temporary: YES]`, which retains.
Create, name, `RELEASE`, return. The cell subclass overrides
`drawWithFrame:inView:`; NSScroller signals pressed with `setHighlighted:`, and
enabled comes from the scroller (`[(NSControl *)view isEnabled]`), not the cell.
The knob and arrows are only drawn when the scroller has something to scroll -
an empty list shows the slot alone, which looks like "my drawing is broken".

### +fontWithName: takes a PostScript name and never fails

`[NSFont fontWithName: @"Chicago Kare" size: 12]` returns the default interface
font, not nil, because that is a *family* name. Nothing warns you. Ask the font
manager instead:

```objc
[[NSFontManager sharedFontManager] fontWithFamily: family traits: 0 weight: 5 size: size];
```

Check availability once against `availableFontFamilies` and memoize it -
resolving a font is on the path of every cell that draws a label, and
re-enumerating fontconfig there is a measurable stall when a menu rebuilds.

GSTheme has no font hook, so a theme that wants its own UI font swizzles the
`NSFont` class methods (`systemFontOfSize:`, `boldSystemFontOfSize:`,
`menuFontOfSize:`, `menuBarFontOfSize:`, `messageFontOfSize:`,
`titleBarFontOfSize:`, `labelFontOfSize:`, `controlContentFontOfSize:`,
`toolTipsFontOfSize:`, `paletteFontOfSize:`) from `+load`. Class methods live on
the metaclass: `class_addMethod(object_getClass(cls), ...)`. Handle `size <= 0`
(means "default size") by taking the original font's `pointSize`.

Every swizzle in a theme needs the inherited-method check first: exchanging a
Method the target class does not implement itself patches the SUPERCLASS for
every class in the process (a stack overflow when a subclass calls super, or a
theme behavior leaking into unrelated classes). See
gnustep-swizzle-inherited-method-audit for the add-first patterns and a gdb
detector that classifies each site as own/inherited/absent.

Bundle the font in `Resources/Fonts` and install it from
`GNUmakefile.postamble`; see the verification section for where fontconfig
looks.

### A theme's copy of libs-gui drawing code misses what libs-gui does

Eau overrides `-[NSTextFieldCell drawInteriorWithFrame:inView:]` with a copy
of libs-gui's code. Neither honoured the truncating line break modes (head,
middle, tail): long text was clipped, not shortened with "...". The fix in
Eau uses NSCell's private `-_shouldShortenStringForRect:size:length:`
and `-_resizeAttributedString:forRect:` (declare them in a local category);
newer libs-gui handles it itself. When a theme
replaces a drawing method, check the original's options (line break mode,
alignment, attributed title) against the copy, and test with a plain theme
(`-GSTheme GNUstep`) to tell theme bugs from libs-gui ones.

## Theme categories that store into libs-gui ivars (NSAlert crash)

libs-gui is compiled WITHOUT ARC. `object_setIvar()` never retains, so a
theme category that stores an object into a libs-gui object's ivar owns
nothing and the class's own `-dealloc`/cleanup releases it once more.

Example (Eau `NSAlert+Eau.m`, `eau_setupPanel`):
a category built its own panel and stored it into NSAlert's `_window`
with `object_setIvar(self, windowIvar, panel)`. `-beginSheetModalForWindow:`
freed it when the first sheet ended; the SECOND alert sheet in the same app
crashes: SIGSEGV in `objc_release` <- `object_dispose` <- `-[NSAlert
dealloc]` (NSAlert.m:1928), GPF in libobjc in dmesg.

- Fix: give the ivar its own reference -
  `object_setIvar(self, windowIvar, objc_retain(panel))` (and
  `objc_release` the old value first if there is one). Match what the
  non-ARC class does with that ivar in `-dealloc` and in its end-of-sheet
  path; read those in libs-gui before storing.
- Reproduce deterministically: open the alert sheet, dismiss it (Return),
  open it again, under gdb; loop it (several alert sheets
  and modal alerts in a row). A SIGPIPE from an NSConnection DO write in the
  same gdb log is unrelated.
- Every crash on the SECOND use of a themed panel/alert points at this
  bug class first: grep the theme for `object_setIvar` and check each for
  a retain.
