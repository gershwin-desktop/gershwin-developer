Title: Load the FFmpeg movie support from a bundle on first use

Every GUI application loads FFmpeg, libao and libsndfile at startup because libgnustep-gui links them directly, even though only NSMovieView and the NSSound bundles use them. On Debian 13 (FFmpeg 7.1) this pulls about 100 extra shared libraries into each process, and the dynamic linker spends most of its startup time resolving symbols across them.

```
$ ldd Source/obj/libgnustep-gui.so.0.33.0 | wc -l    # master
166
$ ldd Source/obj/libgnustep-gui.so.0.33.0 | wc -l    # this branch
60

# an empty main() linked with -lgnustep-gui -lgnustep-base -lobjc, mean of 40 runs
# (same change applied to 0.32)
before: 36.0 ms   after: 16.0 ms
```

This builds GSMovieView, GSAudioPlayer and GSAVUtils as an AVCodec.nsmovie bundle in Tools/movie, like the .nssound bundles in Tools/sound. NSMovieView and NSMovie load it from Library/Bundles the first time they need it. With the bundle installed, `[[NSMovieView alloc] initWithFrame:]` still returns a GSMovieView and plays an H.264/AAC test clip; libavcodec is mapped only after that first use. The configure check no longer leaves the movie libraries in LIBS.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-gui/pull/1079 (branch probonopd:fix-movie-codecs-on-demand)
