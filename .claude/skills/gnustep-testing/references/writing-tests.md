# Writing tests

A test is a plain `main()` returning 0 with `#import "Testing.h"`. Results print to stderr as `Passed test:`/`Failed test:` and the exit status is 0 regardless (unless `FAILFAST` is defined), so grep the output.

| Macro | Use |
|---|---|
| `PASS(expr, "fmt", ...)` | boolean; catches exceptions and fails |
| `PASS_EQUAL(obj, expect, ...)` | `-isEqual:`, logs both |
| `PASS_MATCH(obj, regex, ...)` | regex against `-description` |
| `PASS_RUNS(code, ...)` | must not raise |
| `PASS_EXCEPTION(code, name, ...)` | must raise |
| `START_SET(n)`/`END_SET(n)` | group |
| `NEED(testMacro)` | abort the set on failure |
| `SKIP("why")` | skip the rest of a set |
| `EQ/LE/GE/LT/GT` | float comparison |

`NEED` takes a test macro: `NEED(PASS(cond, "msg"))`. `NEED(cond)` checks the previous test's result and the guard never fires.

```objc
/* t_Foo.m - ObjectTesting coverage for Foo. Headless. */
#import <Foundation/Foundation.h>
#import "Testing.h"
#include "../../Where/Foo.m"     /* unit under test, only this one */

int main(void)
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  {
    PASS(actual == expected, "behavior description");
  }
  [arp release];
  return 0;
}
```
Follow the project's header convention for new files.

## Tests that discriminate

- Tests written to describe correct behavior tend to take the path that already works; expected numbers being right proves nothing.
- The fixture can make a test pass for an unrelated reason (two bars centered on each other made a geometry refusal come from a "point on outline" guard). When a test passes with the fix removed, suspect the fixture first and ask what other path gives the same observable.
- Report which new assertions discriminate and which pass either way; keep the latter as documentation only.
- For symmetric case pairs, break the code and see which one actually fails.
- When refactoring preconditions out of a mutating method, the order decides which of two conditions wins: write the mixed case explicitly, comment which must win and why, and make the fixture assert its ordering assumption.

## Fixtures

- Commas in `PASS(...)` arguments break the macro; put literals in a local first.
- Blocks cannot capture C arrays; wrap in `NSData`.
- If a setter deduplicates or normalizes, seed intentional duplicates through the low-level API.
- Seed explicit byte sequences for a big-endian format and compare byte for byte; use `ntohl`/`htonl` (`<arpa/inet.h>`), static helpers do not cross translation units.
- Temp files: unique name with tag and `getpid()`, remove before and after.
- `NSContainsRect(r, zeroSizeRect)` is always NO; use `NSPointInRect` for a point.
- A color in a calibrated RGB space has no `-whiteComponent`; read `redComponent` for gray.
- An uncaught "unrecognized selector" exception is the normal RED for a missing method.
