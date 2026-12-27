An unsaved document is marked by a dot in the close button of its window. The backend already tells the window manager (`GSDocumentEditedFlag` in `_GNUSTEP_WM_ATTR`), but nothing told the backend whether the window manager shows it, so the title always got a "*" in front as well.

gershwin-windowmanager lists `_GNUSTEP_WM_DOCUMENT_EDITED` in `_NET_SUPPORTED` when it draws the dot. With the patch the backend leaves the title alone then; under any other window manager the "*" stays.

Not proposed upstream: the atom is only known to gershwin-windowmanager.
