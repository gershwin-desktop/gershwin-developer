Typing the absolute path of a file into the name field of an NSOpenPanel does not show the folder the file is in and does not select the file, so OK cannot choose it. `controlTextDidChange:` passes the whole path to `-setDirectory:`, which is only meaningful for a folder.

New test, `cd Tests && gnustep-tests gui/NSOpenPanel/typedPath.m` under Xvfb. Without the change:

```
Failed test:  typedPath.m:123 ... typing the path of a file selects the file
Failed test:  typedPath.m:128 ... typing the start of a file name after a folder selects the file
Failed test:  typedPath.m:133 ... typing the path of a file in another folder selects the file
Failed test:  typedPath.m:135 ... typing the path of a file shows the folder it is in
Failed test:  typedPath.m:137 ... the file whose path was typed is opened
Failed test:  typedPath.m:150 ... correcting an invalid path opens the file
Failed test:  typedPath.m:157 ... typing a path after browsing into a subfolder selects the file
Failed test:  typedPath.m:159 ... typing a path after browsing opens the file in the typed folder
Failed test:  typedPath.m:164 ... typing a path opens the file of that name in the typed folder
      9 Failed tests
```

With it, all 13 tests in the file pass.

The change shows the folder part of the typed path (only if the browser does not show it already, so the selection survives each key) and selects the file by the remaining name; a path to a folder is shown as before. If the folder does not exist or the browser cannot show it, the selection is cleared and OK is disabled.

cc @pkgdemon
