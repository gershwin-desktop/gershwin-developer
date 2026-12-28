# Making swizzles and method overrides reversible

## The activation flag

`+load` swizzles run when the bundle is loaded and never come back out. Each
swizzled method therefore has to ask whether its theme is the one in charge and
otherwise chain to the implementation it replaced:

```objc
- (void) eau_keyDown: (NSEvent *)event
{
  if (!EauThemeIsActive())
    {
      [self eau_keyDown: event];   /* after the exchange this IS the original */
      return;
    }
  ...
}
```

For a `method_setImplementation` swizzle with a saved C function pointer the
same guard calls through that pointer instead.

Keep the flag in a **file of its own** (`EauActivation.m`: a `static BOOL`, a
getter, and a setter called only from `-activate`/`-deactivate`). The
ObjectTesting tools under `Tests/` link one category source at a time without
the theme class, so a flag defined in the principal class' `.m` breaks every
test tool with `undefined reference to EauThemeIsActive`. Those tools then link
the flag file alongside the category under test.

What does **not** need the guard:

- Theme methods on the principal class (`drawButton:...`,
  `standardWindowButton:...`, `keyForKeyEquivalent:`). They are only ever
  called on the active theme.
- `-_override<Class>Method_<selector>` methods. GSTheme installs and removes
  those with the activation - see the next section for the one way that fails.

Watch for guarded code that calls a method only the theme defines:
`[[GSTheme theme] tableHeaderFontOfSize: 0]` under another theme is an
unrecognised selector, not a wrong font.

## GSTheme's override mechanism cannot undo itself

`-_override<Class>Method_<selector>` is the sanctioned way to replace a method
of a foreign class while a theme is active, and it looks reversible: `-activate`
installs, `-deactivate` puts the previous implementation back. The catch is
**when** "the previous implementation" is read - in `-[GSTheme initWithBundle:]`,
once per theme instance:

```objc
mth->old = [mth->cls instanceMethodForSelector: mth->sel];
class_addMethod(mth->cls, mth->sel, mth->imp, types);
mth->mth = class_getInstanceMethod(mth->cls, mth->sel);
```

`+[GSTheme loadThemeNamed:]` builds a **fresh instance on every call**,
including a call for the theme that is already current - which is exactly what
the Themes preference pane's Apply button does
(`[GSTheme setTheme: [GSTheme loadThemeNamed: name]]`). That instance records
the *theme's own* implementations as the ones to restore, and from then on the
overrides can never be taken out: the next theme keeps drawing with the old
theme's cells.

Fix it in the theme. Snapshot the untouched implementations once, before the
first instance exists, and restore from that snapshot in `-deactivate` after
`[super deactivate]`:

```objc
/* -[Eau initWithBundle:] calls this ahead of [super initWithBundle:], which is
 * where GSTheme first patches these classes. */
void EauRecordOriginalOverriddenMethods(void)
{
  Method *methods = class_copyMethodList([Eau class], &count);
  /* parse "_override" <ClassName> "Method_" <selector> exactly as GSTheme does,
   * then: */
  original = [cls instanceMethodForSelector: sel];   /* record cls, sel, IMP */
}
```

### Do not pre-add the method yourself

The obvious-looking `class_addMethod(cls, sel, original, types)` in that
snapshot, to give the class a method of its own to patch later, is a trap. For
a selector the class only **inherits** - `-[NSButtonCell image]` lives on
`NSCell` - it changes which `Method` the later bookkeeping lands on, and the
override ends up installed on `NSCell` instead of `NSButtonCell`. Then
`[super image]` from a category on `NSButtonCell` resolves back to the theme's
own implementation and recurses until the stack ends. Symptom: an instant
`signal=11` with a backtrace that is one pair of theme addresses repeated to
the end.

Let GSTheme do the `class_addMethod`, and restore only a method the class
**owns**:

```objc
Method m = class_getInstanceMethod(cls, sel);
if (!class_respondsToSelector(cls, sel)
    || m == class_getInstanceMethod(class_getSuperclass(cls), sel))
  continue;                       /* inherited: writing to it hits every subclass */
if (method_getImplementation(m) != original)
  method_setImplementation(m, original);
```
