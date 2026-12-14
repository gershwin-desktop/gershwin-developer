This is stacked on #1073 (the Find panel translation); its commit rides along until that is merged and the diff collapses to the last commit.

The Find panel is laid out for the English titles, so a longer title is cut off by its button or label; even the English "Replace with:" needs one point more than its label has. Test `Tests/gui/NSTextView/findPanelFit.m` (German, `cd Tests && xvfb-run -a gnustep-tests gui/NSTextView/findPanelFit.m`) with only the translation applied:

```
Alle ersetzen is 80 wide and needs 93
Ersetzen is 63 wide and needs 69
Ersetzen & suchen is 102 wide and needs 130
Weiter is 66 wide and needs 73
Ersetzen durch: is 80 wide and needs 96
Groß/klein ignorieren is 98 wide and needs 143
Passed test:  findPanelFit.m:85 ... the titles of the find panel were checked
Failed test:  findPanelFit.m:86 ... no title of the find panel is wider than its control
```

and with this change:

```
Passed test:  findPanelFit.m:85 ... the titles of the find panel were checked
Passed test:  findPanelFit.m:86 ... no title of the find panel is wider than its control
```

After loading the panel, `-[GSTextFinder _fitPanelToTitles]` sizes the labels, buttons, the two boxes and the fields to the width their titles need, keeps their order, and widens the panel (top left corner fixed) when the controls no longer fit. I did not compare the result by eye in other themes, only by the control widths above.

cc @pkgdemon
