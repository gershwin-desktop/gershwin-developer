The Find panel is loaded from a panel file that exists in English and Spanish only, so in a German, French or Italian session its buttons, labels and box titles stay English.

New test `Tests/gui/NSTextView/findPanelLocalization.m` (sets the user language to German and shows the panel), after `make install`, `cd Tests && xvfb-run -a gnustep-tests gui/NSTextView/findPanelLocalization.m`, against current master:

```
Passed test:  findPanelLocalization.m:90 ... the find panel is shown
Failed test:  findPanelLocalization.m:92 ... the Next button is translated into the user's language (Next)
Failed test:  findPanelLocalization.m:95 ... the Previous button is translated into the user's language (Previous)
```

and with this change:

```
Passed test:  findPanelLocalization.m:90 ... the find panel is shown
Passed test:  findPanelLocalization.m:92 ... the Next button is translated into the user's language (Weiter)
Passed test:  findPanelLocalization.m:95 ... the Previous button is translated into the user's language (Zurück)
```

The titles of the panel and of its controls are now looked up in a new `GSFindPanel.strings` table, added for German, French and Italian and installed with the other localized resources (the other languages fall back to the English title, as for any missing key); the two French messages "Not found" and "%d replaced" that were still untranslated are filled in as well. The longer translated titles do not fit the controls of the English layout yet, which is a separate layout change and not part of this PR.

cc @pkgdemon
