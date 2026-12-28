# Triage and the compatibility layer

## Triage

- Grep Mac-only frameworks/APIs (table below).
- Nib vs code UI: nibs load; bundle needs them plus `NSMainNibFile`.
- Vendored libraries: note layout (upstream assumes sibling dirs).
- `.lproj`: GNUstep uses full English names (`English.lproj`).
- AppleScript: `NSScriptCommand` is an empty class.

Buckets: direct GNUstep equivalent (substitute); compiles but dead (dock
tiles, AppleScript, security-scoped bookmarks: inert stub); does not compile
(category, or drop the file if unreachable).

## The layer

`Compatibility.h/.m` (e.g. `GSCompatibility`), header force-included so
upstream files stay untouched:

```make
ADDITIONAL_OBJCFLAGS += -include GSCompatibility.h
```

Stubs must be safe if never called and not crash if called: return `nil`,
`YES` or `self`, never raise.

| Mac-only API | Stub |
|---|---|
| `NSApplication -dockTile` | `nil` |
| `NSURL start/stopAccessingSecurityScopedResource` | `YES` / no-op |
| `NSScriptCommand` methods (`initWithCommandDescription:`, `directParameter`, `evaluatedArguments`, `suspendExecution`) | inert, or drop file |
| `NSColorSpace +sRGBColorSpace` | `[NSColorSpace deviceRGBColorSpace]` |
| `NSWorkspace` / LaunchServices (partial) | stub or substitute |

`NSColor +colorWithColorSpace:components:count:` and
`applicationShouldTerminateAfterLastWindowClosed:` exist: verify, do not
assume.

If upstream wraps code that works on GNUstep in `#ifdef __APPLE__`, removing
the guard beats re-implementing it.
