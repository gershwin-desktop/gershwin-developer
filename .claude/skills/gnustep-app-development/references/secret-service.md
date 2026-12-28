# Keychain.app and the freedesktop Secret Service

`gershwin-components/Keychain` owns `org.freedesktop.secrets` on the session
bus; without an owner libsecret clients (secret-tool,
git-credential-libsecret ...) lose credentials. User-facing apps live in
`gershwin-components/<AppName>/` with own SYSTEM-domain GNUmakefile and tests
(top-level makefile picks up every first-level GNUmakefile; one linking
`Libraries/` also goes into `LIBRARY_CONSUMERS`).

## Layout

| Dir | Classes |
|---|---|
| `Model/` | `KCCrypto`, `KCSecretSession` (+`KCSecret`), `KCItem`, `KCCollection`, `KCKeyring` (Foundation + libcrypto) |
| `DBus/` | `KCDBusMarshal`, `KCDBusConnection`, `KCSecretService` |
| `UI/` | `KCUI`, `KCPasswordPanel`, `KCItemInspector`, `KCItemEditor`, `KCKeychainWindowController`, `KCAppDelegate` (code-built, AppearanceMetrics vendored) |
| `Resources/` | `org.freedesktop.secrets.service.in`, `README-dbus-activation.txt` |

## Storage

- Binary plist per keyring `<GNUSTEP_USER_LIBRARY>/Keyrings/<name>.keyring`,
  0600 in 0700, atomic rename; `Aliases.plist` (`default`).
- Format `io.github.gershwin-desktop.keyring` v1: Label/Created/Modified clear
  (shown locked); `PBKDF2-HMAC-SHA256` 600k (`KCDefaultKDFIterations`, tests
  lower `kdfIterations`), 16-byte salt; `AES-256-GCM`, 12-byte nonce, 16-byte
  tag; ciphertext = NSKeyedArchiver of items; header fields are GCM AAD.
- `Index`: per item `SHA-256(salt | name | 0 | value)` per attribute so
  `SearchItems` works on a locked keyring without revealing values.
- libcrypto calls that LibreSSL also has: HKDF written with HMAC (no
  `EVP_PKEY_HKDF`).
- Fail hard: unreadable keyring or taken bus name alerts and exits; no plain
  mode.

## D-Bus surface

- Service: OpenSession (`plain`, `dh-ietf1024-sha256-aes128-cbc-pkcs7`),
  CreateCollection (prompt), SearchItems, Unlock (prompt), Lock, GetSecrets,
  ReadAlias, SetAlias, `Collections`, Collection* signals.
- Collection: Delete, SearchItems, CreateItem (replace, unlock-then-create
  prompt), Items/Label/Locked/Created/Modified, Item* signals. Item: Delete,
  GetSecret, SetSecret, properties. Session.Close;
  Prompt.Prompt/Dismiss/Completed; Properties
  Get/GetAll/Set/PropertiesChanged; Introspectable.
- Sessions bound to client, dropped on NameOwnerChanged.
- Left out: LockService/ChangeLock, `org.gnome.keyring.*`, Prompt window-id;
  deletes never prompt.

## DH session garbles

Oakley group 2; HKDF-SHA256 (no salt/info) -> AES-128-CBC PKCS7. Public keys
and shared secret are exactly 128 bytes, LEFT-ZERO-PADDED
(`KCBNToPaddedData`). Test vector must include a secret starting 0x00
(computed independently).

## libdbus on the NSRunLoop

Own wrapper (Menu's `GNUDBusConnection` is app-internal and guesses types):
`dbus_bus_get_private`, filter function, bus fd added with
`addEvent:type:ET_RDESC watcher:forMode:` in each mode, dispatch in watcher.
Marshal SIGNATURE-DRIVEN (`a{sv}`, `(oayays)`, `o`): NSNumber cannot tell `u`
from `b` and libsecret rejects wrong types.

## Prompts must be non-modal

Panels open inside libdbus dispatch (`Prompt.Prompt`); `runModal` re-enters
dispatch (hang/assert). `KCPasswordPanel` is non-modal at
`NSModalPanelWindowLevel`, validates with a block (wrong password keeps it
open), completes via `Completed` (dismissed = YES on cancel/Dismiss). Same for
any GNUstep app answering D-Bus. A `_NET_WM_STATE_MODAL` dialog stacked under
a UTILITY panel is a WM bug (skill gershwin-windowmanager).

## Activation

`Exec=@KEYCHAIN_EXEC@ -KCServiceLaunch YES` (window stays closed). Install in
`$HOME/.local/share/dbus-1/services/` or `/usr/share/dbus-1/services/`
(`/usr/local/share/...` on FreeBSD/OpenBSD). One owner only: remove
gnome-keyring/KWallet activation files of that name (Keychain names the owner
and refuses). Activated services need
`dbus-update-activation-environment` for DISPLAY.
Not present in the sources: PAM auto-unlock, password-change UI (
the model method `changePassword` only). `libssl-dev` is in
`Library/OSSupport/debian.txt`.

## Testing

- `gnustep-tests Model` in `Keychain/Tests` (skill gnustep-testing):
  PBKDF2/HKDF/AES and DH vectors, GCM tamper, item CRUD, locked search, file
  round trip, wrong password, foreign files, aliases, wire encodings.
- End to end: `Tests/Integration/run-secret-service-test.sh` +
  `secret_service_client.py` (dbus-python, GLib), only in an isolated session
  with its OWN bus (deletes `Library/Keyrings`; skill gershwin-ui-testing):

```sh
sudo -u uitestN env DISPLAY=:N DBUS_SESSION_BUS_ADDRESS=<session bus> \
  KC_APP=/path/Keychain.app KC_OUT=<dir> sh Tests/Integration/run-secret-service-test.sh
```

  Covers default collection, plain and DH reads (decrypt checked with
  `openssl enc -d -aes-128-cbc -K <hex> -iv <hex>`), DH create, lock, restart,
  Unlock prompt via DriveUI, libsecret store and lookup after restart.
- No `secret-tool`: python gi, `gi.require_version("Secret","1")`,
  `Secret.password_store_sync(schema, attrs, Secret.COLLECTION_DEFAULT, label,
  password, None)`.
- DriveUI.bundle in `GSAppKitUserBundles` (uitest-session.sh sets it).
- Check owner: `dbus-send --session --print-reply --dest=org.freedesktop.DBus
  / org.freedesktop.DBus.NameHasOwner string:org.freedesktop.secrets`.
- No clear text: `strings <keyring> | grep <secret>` is empty.
