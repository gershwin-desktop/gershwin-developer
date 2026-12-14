With the C or C.UTF-8 locale (or any locale libs-base cannot resolve further) the first entry of `NSLanguages` is `English`, so `NSSpellChecker` asks for the language "English", but the installed `GSspell.service` only vends `AmericanEnglish`: the services cache has no entry for it, and `GSspell`, which would write a user bundle for the other aspell languages, is only ever started for a language the cache already knows.

Reproducer (aspell and its English dictionary installed, fresh user, `make_services` run after installing the service, Xvfb):

```objc
#import <AppKit/AppKit.h>
int main(int c, char **v)
{
  NSAutoreleasePool *p = [NSAutoreleasePool new];
  NSSpellChecker *sc;

  [NSApplication sharedApplication];
  sc = [NSSpellChecker sharedSpellChecker];
  NSLog(@"first misspelled range %@",
    NSStringFromRange([sc checkSpellingOfString: @"helo wrld" startingAt: 0]));
  return 0;
}
```

`./spell -NSLanguages "(English)"` against current master:

```
language English
Service to start: (null)
Port: (null)
Failed to contact spell checker for language 'English'
Failed to get the spellserver
first misspelled range {location=0, length=0}
```

and with this change:

```
language English
Set proxy
first misspelled range {location=0, length=4}
```

`GSspellInfo.plist` now lists `English` next to `AmericanEnglish` (aspell's `en` dictionary serves it), and `-synchronizeLanguages` leaves every language the installed service already vends out of the user bundle, read from its own info dictionary instead of a hard-coded `AmericanEnglish`, so no language is vended twice (the user bundle written in the run above vends only AustraliaEnglish, BritainEnglish and CanadaEnglish). An alternative would be to make `NSSpellChecker` map `English` to `AmericanEnglish`.

cc @pkgdemon

