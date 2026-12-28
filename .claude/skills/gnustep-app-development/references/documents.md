# NSDocument-based apps

Source: `/Developer/Library/Sources/libs-gui/Source/NSDocument*.m`.

## Files do not open

Cause: no `NSTypes` in `<App>Info.plist` (File > Open shows nothing, launch
files ignored). `CFBundleDocumentTypes` is only a fallback.

```xml
<key>NSTypes</key>
<array><dict>
  <key>NSName</key>            <string>com.example.myproject</string>
  <key>NSHumanReadableName</key><string>My Project</string>
  <key>NSUnixExtensions</key>  <array><string>myproj</string></array>
  <key>NSRole</key>            <string>Editor</string>
  <key>NSDocumentClass</key>   <string>MyDocument</string>
</dict></array>
```

- `NSName` must equal the type in `writableTypesForSaveOperation:`, else
  `+isNativeType:` fails: "Not a writable type or no URL given."
- Launch files arrive as `-GSFilePath <path>` (what `openapp` passes), handled
  before `applicationDidFinishLaunching:`.

## Two windows at launch

A declared type makes `finishLaunching` open an untitled document itself. If
the delegate creates its own: return NO from
`applicationShouldOpenUntitledFile:` and create one only when
`[[dc documents] count] == 0`.

## Save grayed out

`saveDocument:` is enabled only when `isDocumentEdited`. Own dirty tracking
must call `updateChangeCount: NSChangeDone` per edit and `NSChangeCleared`
after a successful write (also gives the close/quit prompt).

## Wrong document

- Delegate-forwarded actions use `currentDocument` through one helper (nil =
  no document), never `documents[0]`.
- `currentDocument` is nil when the main window belongs to no document (a
  plain `NSWindow` panel such as a mixer or preferences becomes main on
  click). Then walk `[NSApp orderedWindows]` (front to back, omits NSPanels)
  and take the first whose `-documentForWindow:` is your class. Test with a
  second window key and main above the document window.

## Title stays the app name (code-built window)

`NSWindowController` syncs titles only if `isWindowLoaded` (set by nib
loading). Override `-isWindowLoaded { return _window != nil; }`, call
`synchronizeWindowTitleWithDocumentName` after `setWindow:`, do not
`setTitle:`. GNUstep shows `name  --  /folder`.

## Empty window after reading

`readFromURL:ofType:error:` runs before window controllers exist. Push model
into views/engines at the end of `makeWindowControllers`.

## Report lands on the previous window

`NSRunAlertPanel`, `-[NSAlert runModal]`, `-[NSSavePanel runModal]` have no
owner and `keyWindow` is still the old document. Use a sheet on the opened
document's window after `showWindows`; defer with
`performSelector:withObject:afterDelay:0` if not yet visible. Follow-up
panels use the same window. Window-less (scripted) opens keep app-modal.

## Sheet buttons ignore clicks

Cause: waiting with `[[NSRunLoop currentRunLoop] runMode:beforeDate:]` runs
sources/timers only; X events are never dequeued (gdb shows the run loop
under your wait method). Fix: use the didEnd/completion form, or for a custom
panel `beginSheet:` + `runModalForWindow:` + `endSheet:`, or pump:

```objc
while (!done) {
  NSEvent *e = [NSApp nextEventMatchingMask: NSAnyEventMask
    untilDate: [NSDate dateWithTimeIntervalSinceNow: 0.05]
    inMode: NSDefaultRunLoopMode dequeue: YES];
  if (e != nil) { [NSApp sendEvent: e]; }
}
```

Keep `done` in an object, not a `__block` local passed by address.
`-performClick:` tests pass despite the bug; post
`NSLeftMouseDown`/`Up` at the button center with `postEvent:atStart:NO` and
assert the sheet ended.

## Crash recovery (example: VideoEdit `Model/VERecoveryStore.m`)

- One record per open document in `Application Support/<App>/Recovery`, never
  next to or over the project; named by `globallyUniqueString`, atomic write;
  holds model, original path (nil if untitled), `getpid()`.
- Write ~2 s after each edit (cancel + `performSelector:afterDelay:`); remove
  on successful save and in `-close` (saved or discarded).
- At launch offer only records whose pid is dead (`kill(pid,0)` = ESRCH;
  EPERM means alive). Restore: set model, `setFileURL:` original, adopt record
  id, mark edited.
- Check once in the app delegate, not in `makeWindowControllers` (runs on
  every open).
- Verify: edit, wait, `kill -9`, relaunch.

## Testing (ObjectTesting)

- Give the tool the app's generated plist: `<tool>_HAS_RESOURCE_BUNDLE = yes`,
  `<tool>_RESOURCE_FILES = ../../App.app/Resources/Info-gnustep.plist` (plus
  window resources). Then `openDocumentWithContentsOfURL:display:error:`,
  `typeFromFileExtension:`, `saveDocument:` behave as in the app. Without it
  saving pops a modal error and hangs; run under `timeout -s KILL`.
- Menu enabling: `[document validateMenuItem: item]` on a fresh item.
- `afterDelay:` work runs only if the test spins `runUntilDate:`.

## Inspect a running app (gdb ObjC parser often unavailable)

```sh
gdb -q -batch -p $PID \
 -ex 'set $dc=(void*)objc_msgSend((void*)objc_getClass("NSDocumentController"),(void*)sel_registerName("sharedDocumentController"))' \
 -ex 'set $d=(void*)objc_msgSend($dc,(void*)sel_registerName("currentDocument"))' \
 -ex 'set $n=(void*)objc_msgSend($d,(void*)sel_registerName("displayName"))' \
 -ex 'print (char*)objc_msgSend($n,(void*)sel_registerName("UTF8String"))'
```

## Menu item does nothing

Check the enabled column of `drive_ui menu` first (validation). An enabled
item can also have no action connected; model/command tests miss that. Test
Save end to end (real menu item or key equivalent, then check the file
changed).

## Document format

Use `NSPropertyListBinaryFormat_v1_0`: the XML writer prints doubles as text
and loses precision (reopened document compares unequal).
