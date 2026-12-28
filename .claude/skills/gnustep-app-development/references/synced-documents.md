# Offline-capable synced documents

Example: `gershwin-components/Todo` (`TD*`). One gist holds all lists, one
Markdown file per list. Applies to any remote text store fetched and patched
over HTTP. Code-built UI traps (unbounded NSTextView, drag reorder never
arming, `setFrame:` bypassing `setFrameSize:`): skill gershwin-ui-design.

## Classes (Foundation only, tested)

| Class | Role |
|---|---|
| `TDTask`, `TDList` | one subtask level, done, important, due, notes |
| `TDMarkdownCodec` | list <-> Markdown; also parses the "add task" field |
| `TDLineMerge` | 3-way line merge |
| `TDGistClient` | GET/PATCH `api.github.com/gists/<id>` |
| `TDGistTransport` protocol, `TDURLConnectionTransport` | only network code |
| `TDStore` | cache in `$HOME/Library/Todo`, pull, merge, push |
| `TDPreferences` | token, gist id |

## File format is the contract

People edit the gist in a browser: document the format in the codec header and
always write a readable file.

```
# List name
- [ ] Buy milk
- [x] Pay rent !important @2030-01-15
    Note: indented 4 past the owning marker, until next marker or blank line.
  - [ ] Sub-item (indent 2, one level)
```

`!important` and `@YYYY-MM-DD`: anywhere in the title, whitespace-separated,
any order, stripped from the stored title. `#` heading optional and ignored
(name = file name). The add field uses the same parser.

## Merge: never lose a line

`+mergeBase:local:remote:conflict:` with base = last pulled text, local =
base plus user edits, remote = fresh pull. LCS of base against each side:
one-sided change wins; a base range changed differently on both is wrapped in
`<<<<<<< local` / `=======` / `>>>>>>> remote`. Never pick silently; record
`conflictedListNames` for the UI.

## Sync policy

- Write every edit to the cache at once; persist list order separately (a
  reorder touches no file).
- Pull merges, never overwrites.
- Push: compare gist `updated_at` with the value from last pull; if moved,
  re-pull and merge; PATCH only changed files (unmentioned files stay).
- Keep sync off the main thread (`NSOperation`, apply results on main),
  before adding automatic sync. Todo still calls
  `pullWithError:`/`pushWithError:` (synchronous NSURLConnection) from
  `TDMainWindowController` on the main thread, so a slow server freezes the
  window.

## Testing without network

```objc
@protocol TDGistTransport <NSObject>
- (NSData *)sendSynchronousRequest:(NSURLRequest *)request
                 returningResponse:(NSHTTPURLResponse **)response
                             error:(NSError **)error;
@end
```

Inject it into the client's initializer. A fake records the last request and
(`TDFakeTransport`, t_TDGistClient.m) returns canned status/body: assert method, URL, `Authorization: token ...`,
PATCH JSON, and parsing of success, non-200, bad JSON.

Suite: `gnustep-tests Model` in `Tests/` (TestInfo, preamble, generated
GNUmakefile; skill gnustep-testing). End to end with DriveUI in an isolated
session: add list, add task, check, star, drag reorder; cache file shows new
order. Real gist sync needs a token.

## Token

Token and gist id are plain text in the app's defaults (`TDPreferences`);
intended home is Keychain.app ([secret-service.md](secret-service.md)).
Never log the token or put it in a test.
