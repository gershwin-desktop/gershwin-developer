# gsspell-vends-english.patch

Why: `NSSpellChecker` asks for the first entry of `NSLanguages`, which is
`English` for the C and C.UTF-8 locales and for any session whose locale
libs-base cannot resolve further (LoginWindow clears the environment on
Linux). The installed `GSspell.service` only vended `AmericanEnglish`, so
the services cache had no `English` entry in `BySpell`: no service path and
no port, and Check Spelling logged "Failed to contact spell checker for
language 'English'".

Upstream makes the other aspell languages available through a bundle that
GSspell writes into the user's Services directory on its first run. But
GSspell is only started for a language that is already in `BySpell`, so for
`English` that first run never happens.

The patch lists `English` next to `AmericanEnglish` in `GSspellInfo.plist`,
so the installed bundle vends it from the start; aspell's `en` dictionary
(`GSLanguageFromLocale(@"en")` is `English`) serves it. GSspell's user
bundle now leaves out every language the installed bundle already vends,
read from its own info dictionary instead of a hard-coded `AmericanEnglish`,
so no language is vended twice.

Requires aspell at configure time and an English dictionary, both in every
`Library/OSSupport` list (`libaspell-dev` and `aspell-en` on Debian) except
NextBSD's, which has no aspell package. There GSspell is built without a
dictionary and Check Spelling cannot check anything.
