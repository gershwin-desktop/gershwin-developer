# Editing a .gorm without Gorm.app

A `.gorm` is a directory: `objects.gorm` (binary archive of the object graph),
`data.classes` (text list of classes, outlets, actions), `data.info`. Only
`data.classes` is safe to edit as text. To change objects, load the document
with Gorm's own `GormDocument` in a small tool, change it in code and save; this
keeps connections, names and archive format as Gorm writes them.

- `scripts/gorm-dump.m` (read-only): every window's view tree (class, frame,
  title, hidden). Use before (find the target, plan) and after (verify).
- `scripts/gorm-edit.m`: opens, runs `edit()`, saves in place. Copy it and
  replace the body of `edit()`.

## Build

Find where Gorm is installed (`GormCore.framework`, `libGormCore`,
`libInterfaceBuilder`, `libGormObjCHeaderParser`) and set `GORM` to that
domain's `Library` directory. Do not move or reinstall it.

```sh
. /System/Library/Makefiles/GNUstep.sh
cp $S/scripts/gorm-edit.m $W/edit.m     # then edit edit()
clang $(gnustep-config --objc-flags) $S/scripts/gorm-dump.m -o $W/gorm-dump \
  $(gnustep-config --gui-libs)
clang $(gnustep-config --objc-flags) \
  -I$GORM/Frameworks/GormCore.framework/Headers/.. \
  $W/edit.m -o $W/gorm-edit $(gnustep-config --gui-libs) \
  -L$GORM/Libraries -lGormCore -lInterfaceBuilder -lGormObjCHeaderParser
```

- `-lGormCore` alone fails (`undefined reference to IBObjectPboardType`,
  `OCHeaderParser`).
- The include path ends in `Headers/..` so `<GormCore/GormDocument.h>`
  resolves; InterfaceBuilder headers are in `Headers/InterfaceBuilder/` of the
  domain.

## Run

```sh
cp -r path/to/Foo.gorm $W/work.gorm        # never edit the original first
DISPLAY=<display> $W/gorm-dump $W/work.gorm OwnerClass
DISPLAY=<display> $W/gorm-edit $W/work.gorm
DISPLAY=<display> $W/gorm-dump $W/work.gorm OwnerClass
```

An X display is needed but nothing is shown; use a private one. `OwnerClass` is
the File's Owner class; the dumper registers an empty stand-in, and warnings
about unknown outlets are expected.

## How the edit tool works, and dead ends

- Open with `[[GormDocument alloc] initWithContentsOfURL:url
  ofType:@"GSGormFileType" error:&err]`, save with `writeToURL:ofType:error:`.
- Not `NSDocumentController`: without Gorm.app's Info.plist it knows no types
  and returns nil with a nil error.
- `NSApp`'s delegate must be a `GormAbstractDelegate` subclass before loading.
- `[doc objects]` gives the top-level objects; walk `subviews` to find views.
- Remove a view: `[doc detachObject:v]; [v removeFromSuperview];`.
  `detachObject:` drops its connections and its name.
- Change frames with `setFrame:` on the live view, following gershwin-ui-design
  (after removing one of two controls in a box, center the other).
- Other `IBDocuments.h` methods (untried, verify): `attachObject:toParent:`,
  `setName:forObject:`, `addConnector:`, `removeConnector:`.
- `make_gorm` decompile/compile is not an editing path: array contents are only
  implicit, string values missing, object numbers repeat. Use it only to peek.

## Clean data.classes by hand

`detachObject:` removes connections, but the owner class still declares the
outlet and action, and `[[doc classManager] removeOutlet:fromClassNamed:]` /
`removeAction:...` do not reliably update the owner class entry. Edit the text:

- remove the outlet from `<OwnerClass> = { Outlets = (...) }`, the action from
  its `Actions` and from `FirstResponder`'s `Actions` (mind the trailing comma);
- grep all `*.gorm/data.classes` for stale copies of the class entry;
- remove the ivar/IBOutlet and action method from `.h`/`.m` and every use of the
  setting behind it (defaults key, accessors, callers).

## Verify and ship

1. `gorm-dump` shows the intended tree, whole-point frames, nothing left over.
2. `strings objects.gorm | grep -i <removed title or outlet>` is empty;
   `data.info` normally unchanged.
3. Copy back only `objects.gorm` (and the edited `data.classes`); `git diff
   --stat` shows a binary change.
4. Rebuild and compare checksums of the source `objects.gorm` and the one in the
   built bundle. Root-owned leftovers from a `sudo make install` in the build
   tree make the resource copy fail with "Permission denied" (localized
   messages escape a `grep warning|error`): remove that build output and
   rebuild.
5. Load the real UI (DriveUI) to confirm the controller works.

## Salvaging from a gorm (read-only)

`strings -n 3 Foo.gorm/objects.gorm | sort -u` shows titles and placeholders;
`data.classes` lists classes with outlets and actions.
