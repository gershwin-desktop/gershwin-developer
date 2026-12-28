# Control surfaces (Arturia KeyLab, MiniLab)

## labsupport

`ThirdParty/labsupport/` is a git submodule (URL in `.gitmodules`; BSD-2-Clause,
C99, no I/O), pinned by commit and compiled via `ThirdParty/labsupport.make`.
After cloning: `git submodule update --init`. `sh Tests/check-submodule.sh`
checks pin and local edits; `git archive HEAD` leaves it out. Extend it upstream
first (vectors in `tests/vectors*.txt`, `make test`), then move the pin as
described in `ThirdParty/README.md`; never edit the submodule for Composer alone.
Its Java twin lacks transport/MMC/lamps/mode hints (verify).

## Layers

`UI/CPCommandCenter` (named commands, `CPRemoteCommandTarget`, teaching titles)
<- `UI/CPControlSurface` (pure mapping logic, no MIDI)
<- `UI/CPControlSurfaceManager` (finds devices via labsupport port roles, opens
ports, hotplug polling, display refresh at most 10 Hz and only on change).
`CPDocument+Remote.m` is the target; everything starts itself via
`+load`/notifications.

## Engine contracts

- `CPMidiInSetTap`: per source; consumes control-port messages so they never
  reach instruments. The keys port keeps feeding the armed track.
- `CPMidiOutSendTo`: display data goes only to the named destination, never to
  synths.
- Tests must exclude real devices: filter by port name.

## MiniLab 3 (verify on hardware)

- Needs DAW mode (Shift+Pad 3). Transport is Shift+Pads 4-8 on the MCU/HUI port;
  decode both Mackie and HUI (the device defaults to HUI after connecting). The
  transport format was inferred: capture the port with `aseqdump -p <client:port>`
  to confirm.
- Lamps and KeyLab assignments are unverified on real units. BSD raw MIDI nodes
  lack product names (would need a USB id lookup). Fader moves are deliberately
  not undoable.

## Tests

`sh Tests/control-surface/run.sh` (a throwaway ALSA sequencer client fakes a
MiniLab 3 against the whole chain; settings go to its own directory),
`Tests/midi-io/test.c`, `t_CommandCenter`, `t_ControlSurface`.
