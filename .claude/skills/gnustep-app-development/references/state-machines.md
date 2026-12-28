# Explicit state machines

Make every mode (tool gesture, edit session, caret blink, dialog or indicator
with states, playback, connection, download, file operation, mount, wizard) an
explicit machine once there is a third state, an async step or a UI that must
reflect progress; not for a single obvious BOOL. BOOL flags (`_opening`,
`_pausePending`) allow impossible combinations and a forgotten one leaves the
UI lying ("Pause"/"Live" for a file still opening; late end-of-track leaving
"Paused").

Write the transition table (state-by-event matrix, cell = target, own row =
ignore/internal, one section per machine) in `docs/state-machines.md` or the
feature spec, and a test enumerating ALL state x event pairs so a new state or
event fails the build until decided.

## Rules

- States are situations a user can tell apart; no state nothing behaves
  differently in (merged seek, unreported buffering). Secondary facts (pending
  seek, last error) are state data.
- Events, not setters: user commands and backend reports go to one
  `-handle:`; state names and events are constants in one place.
- Illegal events ignored explicitly (debug log), so shortcuts and menus need no
  checks.
- Decide from own state only, never by querying a backend on another thread.
- Transitions on main only; workers post events tagged with a generation
  counter, stale ones dropped (replaces scattered timer cancels).
- Cancel the old state's pending effects in one place, on every transition.
- No run loop spinning inside a transition (alerts, runModal, sync DO): commit
  state, then render and notify, defer alerts.
- The machine owns state; no parallel BOOLs in views. UI = pure function:
  `ViewStateMake(state, inputs)` + one `-render`; `validateMenuItem:` reads the
  same view state; titles computed, never hand-set.
- Foundation-only, returning effects to run: headless test walks the table
  (incl. stale generations, late events) and the view state mapping.

## Table-driven class (shape; adapt names)

```objc
StateMachine *m = [StateMachine machineWithName: @"Caret"
  states: @[Hidden, On, Off] events: @[Begin, Tick, End] initialState: Hidden];
[m addTransitionFrom: On on: Tick to: Off action: ^(id ctx) { ... }];
[m addTransitionFrom: X on: E when: @"text not empty"   /* printed in table */
               guard: ^BOOL(id ctx) { ... } to: Y action: nil];
[m ignoreEvents: @[Tick] inStates: @[Hidden] because: @"nothing shown"];
[m setEntryAction: ^(id ctx) { ... } forState: On];   /* and setExitAction: */
StateEventOutcome o = [m fireEvent: Tick context: ctx];
```

- Outcomes: Transitioned, Declined (all guards failed), Ignored, Illegal
  (undeclared: logged, never raised), Queued (fired inside an action).
- Order exit, transition, entry; `-state` is already the target in actions.
- Run to completion: nested events queue. Self transition = internal (no
  exit/entry). Guards tried in definition order.
- Definition errors (unknown state/event, transition over an ignored pair)
  raise at once.
- `targetOfEvent:fromState:context:` reports the target without moving (nil if
  undeclared), for owners keeping the value themselves (undo restores it).
- `tableDescription` (Markdown), `graphvizDescription`, `unconsideredPairs`,
  `illegalEventCount`.

## Test

`PASS([[m unconsideredPairs] count] == 0, "every pair decided");` plus one PASS
per transition row (seen red first) and an undo/redo case when the state is a
document value. Every pair is a transition or an ignore with a reason. Give
each table section its assertion id.
