# Media playback with FFmpeg and libao

Example: `gershwin-components/Player` (`StreamPlayer.m`, `PlayerSession.m`,
`PlayerMediaInfo.m`, `RadioManager.m`, `Tests/Unit/`).

## Architecture

- One player per stream on its own `NSThread`; delegate calls via
  `performSelectorOnMainThread:...modes:` including ModalPanel and
  EventTracking modes. No libdispatch.
- Generation counter bumped per open, carried by every main-thread message,
  stale ones dropped (else the previous file's end skips the next).
- Transport logic (playlist, next/previous, auto-advance, skip broken) in a
  model class behind protocol `MediaPlayback`; the fake reports outcomes
  synchronously from `-playURL:` (real code must survive callbacks before
  return).
- Never share a player between features (they steal the delegate).
  `ao_initialize()` once per process (`+initialize`), no per-instance
  `ao_shutdown()`.

## Opening without blocking

- `avformat_open_input` + `find_stream_info` take seconds: do them on the
  playback thread, report to delegate.
- Freeze on stop/switch: `interrupt_callback` cannot interrupt the
  `getaddrinfo` in FFmpeg tcp.c (10-40 s on slow DNS), and `-close` joins.
  Fix: per-attempt object with `cancelled` as callback opaque; open into a
  local `AVFormatContext`; commit to ivars under `@synchronized(self)` only if
  not cancelled. `-stop` cancels under the same lock and does not join if
  nothing committed; the orphan thread frees its context and touches no ivars.
- Self-join deadlock: failure paths in the opening code must not call
  `-close`. Split into `stop` + `freeStream`, call `freeStream` only.
  Regression: a file with no audio/video (tiny `.srt`) reports failure and
  `-close` returns.

## Timing

- `ao_play` paces only with a device. Without one (CI, video-only, busy)
  decoding runs at CPU speed and tracks "end" at once: pace by
  `CLOCK_MONOTONIC`, report `currentTime` from it, wait for the clock before
  end-of-track. `usesAudioDevice = NO` for tests.
- Seek on the playback thread (`av_seek_frame(..., AVSEEK_FLAG_BACKWARD)` +
  `avcodec_flush_buffers`); main only records the target.
- Paused thread waits on `NSCondition`; signal under its lock.

## Fades

- Fade gain separate from volume, per sample; smoothstep, interpolated within
  each audio frame (else audible steps).
- Radio switch: fade old to 0 (~1 s), close later on a timer; new starts at 0
  and fades in on `streamPlayerDidStartPlaying:`. Needs two `ao_open_live`
  devices (ALSA dmix, which Gershwin Sound preferences configure).
- Pause/stop: state changes at once, media after the fade
  (`performSelector:afterDelay:inModes:`); cancel on resume, stop, new track.
- No fade-in at track start (softens the attack); only live streams fade in.
- Playlist cross-fade: a factory makes a second player; outgoing gets
  `setDelegate:nil`, fades, closed on timer. A 0.25 s timer (only while
  playing; it retains the session) starts the next `fadeDuration` early.
- Quit: return `NSTerminateLater`, hide windows, ramp on 20 ms timer,
  `replyToApplicationShouldTerminate:YES`.

## Video

- Choppy (bursts, frames dropped) is usually ordering, not speed: one thread
  demuxes and writes; Matroska packs ~0.25 s of audio (laced E-AC3) per
  packet, so pictures arrive late and "one pending frame" drops all but one.
  Fix: small queues of decoded sound and pictures (`av_frame_clone`), emit in
  time order (`StreamPlayerNextOutput`, pure, unit-tested); give VA-API
  `extra_hw_frames`.
- Measure first: `time ffmpeg -f null` (decode); small C bench of
  `av_hwframe_transfer_data` + `sws_scale` (a few ms at 1440x1080 P010).
- Frames really drawn: `sudo perf probe -x <binary> -a 'd=0x<addr>'` with
  the `nm` address of `_i_VideoRenderView__drawRect_` (local `t` symbols are
  not found by name); `sudo perf stat -e probe_Player:d -p <pid> -- sleep 5`;
  delete with `perf probe -d`. `perf record` on deliver/main/draw shows
  bursts with sound-block gaps.
- Silent measuring with a real device: separate HOME with copies of
  `.asoundrc`, `.libao`, `defaults write Player PlayerMuted YES`. libao `null`
  does not block (numbers meaningless). Xvfb shows no real Xorg draw cost; ask
  before using the logged-in desktop.
- Device clock = sound written, not heard: pictures lead by ~30 ms through
  dmix (10 ms chunks), under the ~125 ms noticeable limit; not compensated.
- Draw with `[NSBitmapImageRep drawInRect:]`; an NSImage wrapper caches the
  first frame.
- Frames arrive outside events: `setNeedsDisplay:YES` +
  `[window displayIfNeeded]`; drop while one is pending, do not queue.
- A hidden NSOpenGLView still covers video: [opengl-views.md](opengl-views.md).
- Full screen: `setLevel:`+`setFrame:` leaves titlebar, menu bar and Dock on
  top. Send `_NET_WM_STATE` add/remove `_NET_WM_STATE_FULLSCREEN` for the X
  id (`[GSServerForWindow(w) windowDevice:[w windowNumber]]`, display from
  `serverDevice`); the Gershwin WM handles decorations and restore.

## Tags and cover art

- libs-av `commonMetadata` differs between distros. Read with libavformat:
  format `metadata`, then each stream's (Ogg/Opus); cover art = stream with
  `AV_DISPOSITION_ATTACHED_PIC` (`attached_pic.data/size`). Skip stream URLs
  (probing blocks).
- Test media: hand-write a WAV (RIFF/fmt/data LE) with `LIST`/`INFO` `INAM`
  title, `IART` artist, `IPRD` album, `IGNR` genre.

## App plumbing

- `-application:openFiles:` runs during `finishLaunching`, before
  `applicationDidFinishLaunching:`: build UI in `applicationWillFinishLaunching:`.
- File arguments stop at the first `-option`: `App file -GSScaleFactor 1.1`,
  not the reverse.
- "Cannot be played" alert once per user action, not per broken file.
- Position slider `setContinuous:NO` (seek restarts decoding).
