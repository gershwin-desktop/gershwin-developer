# spell-checker-unavailable-alert.patch

Why: when no spell checker can be started for the language `NSSpellChecker`
asks for, libs-gui only logged "Failed to contact spell checker for language
..." and Check Spelling did nothing visible. That happens when no service
vends the language (no dictionary for it was installed), and on the Windows
bundle, which ships GSspell without the aspell dictionaries: GSspell finds no
dictionary, registers no language and exits.

Every such failure ends in `-_launchSpellCheckerForLanguage:` getting no
proxy, so the patch shows an alert there, "Spelling Unavailable", naming the
language and saying that a spell checker for it needs to be installed. It is
shown once per language and process, because continuous checking asks for
the server again on every change to the text. It is not shown when the user
turned spell checking off with `GSDisableSpellCheckerServer`, which returns
before this point.
