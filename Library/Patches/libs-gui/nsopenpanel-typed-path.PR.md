With `gpbs --auto` the server exits as soon as its list of connections is empty, but a connection was only added to that list once it became the owner of a pasteboard. If the last owner quits while another application is still connected and only reads the pasteboard, gpbs exits under it.

Reproducer (private Xvfb, a tool that reads `[[NSPasteboard generalPasteboard] stringForType:]` and keeps running, and a second tool that sets a string and exits):

```
gpbs --auto --no-fork &
reader &          # connected, owns nothing
writer            # sets a string and exits
```

Before: gpbs is dead after the writer has exited. After: gpbs is still running while the reader is connected.

The change adds every connection accepted in `-connection:shouldMakeNewConnection:` to the tracked connections, so the server stays up as long as any client uses it.

cc @pkgdemon
