# Composer architecture

ARC code (test tools are MRC).

- `Model/` pure Foundation: CPChord (+CPScale), CPModel (note, clip,
  control/sysex events, chord events, track, project, plist), CPMusicTools
  (quantize, harmonize, chord detection, progressions, roman numerals, circle
  helpers), CPMIDIFile (SMF and .syx).
- `Engine/` ObjC++/C: CPAudioEngine (VST3 hosting via the SDK), CPRtCore
  (lock-free audio thread), CPAudioOut (ALSA on Linux, sndio on OpenBSD, OSS
  elsewhere; no JACK dependency; `CP_AUDIO_BACKEND` overrides), CPMidiIn/Out/
  Net/Mon (ALSA sequencer and/or raw BSD nodes, `CP_MIDI_BACKENDS`; UDP and
  RTP-MIDI; monitor ring), CPPluginEditor (X11 embedding of plug-in editors,
  IRunLoop from an NSTimer pump).
- `UI/` code-built AppKit: arrange view with chord lane, track list, transport,
  piano roll (controller and SysEx lanes), step sequencer, Harmony panel, MIDI
  browser, MIDI setup and monitor, CPClipboard (pasteboard types in CPModel.h).
- `Agent/` AI agent control over a local Unix socket.
- Core idea: the chord track (`project.chordEvents`) drives composing. Track
  `followMode` Off/Conform/Block/Arpeggio/Bass;
  `-[CPTrack renderedNotesInProject:]` is the single flatten function the engine
  plays.
- Keyboard shortcuts live only in `UI/CPShortcuts.m`; every edit is one undo step.

## Pitfalls

- Plug-ins (e.g. FMRack, VintageRack) may leave embedded editor windows
  (`GSVSTEmbedWindow`) alive in NSApp after `removed()`; their table views then
  draw freed data sources (SIGSEGV). Teardown must close NSApp windows whose X
  parent is the host window.
- Plug-ins with duplicate ObjC class names are refused
  (`Engine/PLUGIN-ISOLATION.md`).
- Some plug-ins expose no MIDI mapping, so CC and pitch bend do nothing there.
  VST3 has no CC events: they go through IMidiMapping parameters; SysEx is a
  DataEvent.
- "Bogus attempt to resign key window" floods come with open plug-in editors
  (cause unknown). "NSTimer ignoring exception ... pumpTick:" is the editor pump.
- JackClient log lines come from an ALSA `default` device routed through a JACK
  plugin, not from Composer.
- `NSAlert` has no accessory view here: use CPPromptPanel.
- The desktop theme quits an app when it thinks the last window closed:
  `applicationShouldTerminateAfterLastWindowClosed:` answers from the document
  list.
