NSComboBoxCell: do not leak the item list of a decoded cell

`-[NSComboBoxCell initWithCoder:]` decodes the item list of a non-keyed archive with `decodeValueOfObjCType:at:`, which already returns an object the caller owns, and then sends it `RETAIN()`. `-dealloc` releases it once, so the list and all its items leak for every combo box cell loaded from a non-keyed archive such as a .gorm file. Seen while counting objects left over after closing a window loaded from a .gorm file.

```
$ cd Tests && gnustep-tests gui/NSComboBoxCell/nonKeyedDecodingLeaks.m

without the change:
Passed test:     nonKeyedDecodingLeaks.m:67 ... decoded cell has the item
Failed test:     nonKeyedDecodingLeaks.m:75 ... item list is freed with the decoded cell (deallocs 0)

with the change:
Passed test:     nonKeyedDecodingLeaks.m:67 ... decoded cell has the item
Passed test:     nonKeyedDecodingLeaks.m:75 ... item list is freed with the decoded cell (deallocs 1)
```

The change drops the extra retain and also releases the button cell that archives older than version 2 carry, which is decoded only to be discarded. The keyed branch uses `ASSIGN()` with `decodeObjectForKey:` and is unchanged. The full test suite gives the same results with and without the change apart from the new test. The output above is from master built as 0.32, since master (0.33) cannot load the 0.32 backend installed here; master builds without warnings with the change.

cc @pkgdemon
