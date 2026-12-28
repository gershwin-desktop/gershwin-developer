# Portable architecture for GNUstep apps

For new code, and for reviewing or refactoring existing code. Build portable
Objective-C applications (Linux, FreeBSD, OpenBSD, NetBSD, other BSDs; macOS
only when explicitly required), not macOS applications that happen to compile
on GNUstep. The core must not depend on Apple-only frameworks, Apple-only
runtime behavior, private Cocoa APIs or Apple platform services. Portability
is a design constraint from the start, not a later porting pass.

## Decision order for any dependency

1. Foundation/AppKit solution: use it.
2. Portable OpenStep/Cocoa pattern: prefer it.
3. POSIX facility: use it where appropriate, behind a small abstraction when
   it is not part of the application's domain.
4. Otherwise define a protocol/interface and inject it.
5. A platform API that is genuinely unavoidable goes behind an adapter.
6. Merely convenient: do not add it.

Before using a newer API, check: implemented by GNUstep, consistently on all
target platforms, available with the target compiler/runtime, actually
needed, no portable Foundation alternative. Verify availability against the
target versions. If a direct method call solves it, do not add a
notification or callback framework.

Safe foundations: collections, strings/data, notifications, delegates,
KVC/KVO, `NSOperation`/`NSOperationQueue`, `NSThread`, `NSLock` and
conditions, `NSUndoManager`, `NSDocument`, standard file and URL APIs.
Keep paths and environment assumptions portable.

## Concurrency: no GCD

Do not make GCD/libdispatch (`dispatch_async`, `dispatch_sync`, queues,
groups, semaphores, `dispatch_once`) a dependency of portable code, nor use
it as threading abstraction, scheduler, main-thread dispatcher,
synchronization layer or event loop. The reason is portability: its
availability, integration and behavior cannot be assumed on every GNUstep
target. The same applies to `DispatchQueue`, Swift concurrency, Combine and
SwiftUI. Such code may exist only in an explicitly macOS-specific adapter.

Do not swap in an arbitrary replacement; identify the requirement:

| Requirement | Use |
|---|---|
| Independent concurrent work | `NSOperationQueue` |
| Cancellable task with a lifecycle | `NSOperation` subclass |
| Wait for another task | operation dependencies |
| Protect shared state | Foundation/POSIX synchronization |
| Notify another object | delegate, notification, callback |
| Return a result asynchronously | delegate or completion block |
| Update the GUI | the GUI framework's main-thread mechanism |

- `dispatch_async(dispatch_get_main_queue(), ...)` is not the universal
  answer. Make result delivery explicit (worker -> result -> controller
  callback -> views): the boundary says what happened and no consumer needs
  to know about a queue. Isolate any special GUI-thread scheduling in a
  small adapter (for example `performSelectorOnMainThread:`).
- Workers do I/O, parsing and processing; only the GUI thread touches AppKit
  objects. Do not pass AppKit objects into operations because one platform
  happens to tolerate it, and do not rely on accidental thread safety.
- Blocks only when the target compiler/runtime supports them; a delegate
  protocol (`didFinishWithResult:`, `didFailWithError:`) is the most
  compatible.

Review questions: could `NSOperation` express this? Is
`dispatch_get_main_queue()` replaceable by a callback or delegate? Is AppKit
touched from a worker? Are primitives portable? Are cancellation and
dependencies explicit? Testable without a particular event system?

## Communication between objects

Choose by relationship, not by API fashion:
- User command: target-action; keep action methods small; no platform event
  handling embedded in views.
- One-to-one customization or lifecycle: delegation (not notifications when
  one delegate suffices).
- Several independent listeners: `NSNotificationCenter`.
- Direct ownership: direct method call.
- Property observation: KVO where genuinely useful; conventional properties,
  no undocumented runtime behavior, test manual KVO carefully.

## Structure

- Controllers coordinate views, models, services and child controllers. They
  do not do raw networking or parsing and are not the dumping ground for
  every responsibility.
- Models never manipulate windows; views never persist data.
- `NSDocument` is the boundary for per-document state; do not use global
  state instead. Inject shared document dependencies into child controllers.
- Avoid giant application delegates, global mutable state, hidden singletons
  and unnecessary KVO.
- Extract focused helpers (delegates, service clients, parsers, formatters,
  importers, preferences controllers); no generic utility grab bags, no
  unnecessary inheritance.
- Services hide network, filesystem, parsing and protocols; they report
  results and errors and never present GUI.
- Inject dependencies (`initWithService:`) instead of reaching for global
  singletons; this helps testing and keeps platform lookup in one place.
- Platform-specific code sits behind one interface with per-platform
  adapters; no platform conditionals scattered through business logic.
- No synchronous expensive work on the GUI thread.
- Do not assume GNUstep looks or behaves exactly like macOS.

## Lifecycles need state machines

Objects that open, run, pause, fail and end use an explicit state machine
with a written transition table, and the UI renders from the state. Rules
and a table-driven class: skill gnustep-app-development (state machines).

## Coordinates are y-up: anchor forms to the top

The origin is bottom-left. A subview with no autoresizing mask stays glued to
the bottom when its window or tab view grows.

- `NSViewMinYMargin` (flexible bottom margin): keeps the distance from the
  top. Use for every row of a top-down form.
- `NSViewMaxYMargin` (flexible top margin): keeps the distance from the
  bottom. Use for a status or command strip above a bottom bar.
- Wide fields and pop-ups add `NSViewWidthSizable`. Never leave a form
  control `NSViewNotSizable`.
- Building in code: start Y at `NSHeight(superview) - margin` and decrement
  per row; give every control in the row `NSViewMinYMargin`; the bottom bar
  is `NSViewWidthSizable` with no Y mask.
- Take each tab's content height from `[tabView contentRect]`, not a
  placeholder frame, or rows land below the visible area.

Full layout, verification (DriveUI) and window manager resize traps: skill
gershwin-ui-design.
