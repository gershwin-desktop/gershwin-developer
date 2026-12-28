# Info.plist and the About panel

Use when `orderFrontStandardAboutPanel:` shows "Unknown", no author or no URL.

## gnustep-make wiring

- `<AppName>Info.plist` next to the GNUmakefile is merged into
  `Resources/Info-gnustep.plist` automatically (wildcard in
  Instance/rules.make). Do not list it in `_RESOURCE_FILES`.
- Not auto-merged, so silently useless: `AppName-info.plist` (casing),
  `Info.plist` / `Info-gnustep.plist` in `_RESOURCE_FILES` (dead resource plus
  makefile warning), invented variables `<AppName>_INFOPLIST_FILE` /
  `_INFO_PLIST`.
- Merge is `plmerge <base> <AppName>Info.plist`, last wins: your keys override
  generated ones. `NSPrincipalClass` must match
  `<AppName>_PRINCIPAL_CLASS` (e.g. `MenuApplication`, `LoginWindow`);
  writing `NSApplication` silently breaks a custom subclass.
- Write XML plists. Old-style `{ }` also parses (ported apps) but turns
  numbers into strings.
- `Resources/<lang>.lproj/Info-gnustep.plist` wins at runtime
  (`-localizedInfoDictionary`).
- Never edit the generated plist; `make clean && make` after editing the
  source (regeneration is stamp-driven).

## Keys GSInfoPanel reads

Options dictionary first, then bundle info. Set the first key of each chain.

| Field | Key chain |
|---|---|
| Name | `ApplicationName` -> `NSHumanReadableShortName` -> `CFBundleName` -> process name |
| Description | `ApplicationDescription` (optional) |
| Icon | `ApplicationIcon` -> `NSApplicationIcon` -> app icon |
| Release | `ApplicationRelease` -> `ApplicationVersion` -> `NSAppVersion` -> `CFBundleVersion` -> "Unknown" |
| Full version (parentheses) | `FullVersionID` -> `Version` -> `NSBuildVersion` |
| Authors | `Authors` (array, or one string) -> "Unknown" |
| URL | `URL` |
| Copyright | `Copyright` -> `NSHumanReadableCopyright` -> "Copyright Information Not Available" |
| License line | `CopyrightDescription` |

- `CFBundleShortVersionString` is not read; keep it equal to
  `CFBundleVersion` for Cocoa compatibility.
- gnustep-make generates `ApplicationRelease` as the build date; leave it.
- `License` key does nothing. Full license text goes in a COPYING resource.

## Values

- `Authors`: `<string>Author Name &lt;address&gt;</string>` (XML-escape).
- `NSHumanReadableCopyright`: `Copyright (c) YEAR Author Name`; no trailing
  period, no "All rights reserved." on BSD-licensed work.
- `CopyrightDescription`: license kind matching the SPDX headers, e.g.
  "Released under the BSD 2-Clause License"; dual license uses the `OR` form.
- `URL`: `git remote get-url origin | sed 's/\.git$//'` (strip `.git`).

## Template keys (XML plist)

`CFBundleName`, `CFBundleDisplayName`, `ApplicationName`,
`ApplicationDescription`, `CFBundleIdentifier`
(`io.github.gershwin-desktop.<App>`), `CFBundleExecutable`,
`CFBundleVersion`, `CFBundleShortVersionString`, `CFBundlePackageType`
(`APPL`), `CFBundleIconFile`, `NSPrincipalClass`, `Authors`, `URL`,
`NSHumanReadableCopyright`, `CopyrightDescription`.

## Verify

```sh
grep -A1 "<key>URL</key>" MyApp.app/Resources/Info-gnustep.plist
plutil -p MyApp.app/Resources/Info-gnustep.plist   # if available
```

Then open the About panel and check name, release, authors, URL, copyright
(DriveUI, skill gershwin-ui-testing).
