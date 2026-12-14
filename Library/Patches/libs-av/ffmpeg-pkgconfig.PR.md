GNUmakefile.preamble enables the FFmpeg and FluidSynth code (`AVFOUNDATION_HAVE_FFMPEG`, `AVFOUNDATION_HAVE_FLUIDSYNTH`) only if `pkg-config --cflags` prints something. On systems where the headers are in the default include path (Arch, the BSDs, a distribution package without a multiarch directory) it prints nothing, so AVURLAsset is built without FFmpeg and no metadata is read, with no warning.

To reproduce, use `.pc` files with an empty `Cflags:` (the headers of the installed FFmpeg are found by the compiler anyway), build, and ask an `AVURLAsset` for the metadata of an MP3 with title and artist tags:

```
$ for l in avformat avcodec avutil; do printf 'Name: lib%s\nDescription: x\nVersion: 61.7.103\nLibs: -l%s\nCflags:\n' $l $l > pc/lib$l.pc; done
$ ffmpeg -f lavfi -i sine=frequency=440:duration=2 -metadata title="Sine" -metadata artist="Test" t.mp3
$ PKG_CONFIG_PATH=$PWD/pc make
```

asset.m, built with `clang $(gnustep-config --objc-flags) asset.m -o asset -lAVFoundation $(gnustep-config --base-libs)`:

```objc
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  AVURLAsset *a = [[AVURLAsset alloc] initWithURL:
    [NSURL fileURLWithPath: [NSString stringWithUTF8String: argv[1]]]
    options: nil];
  AVMetadataItem *i;
  NSEnumerator *e = [[a commonMetadata] objectEnumerator];

  printf("%lu metadata items\n", (unsigned long)[[a commonMetadata] count]);
  while ((i = [e nextObject]) != nil)
    {
      printf("  %s = %s\n", [[i key] UTF8String],
        [[[i value] description] UTF8String]);
    }
  [pool release];
  return 0;
}
```

```
$ ./asset t.mp3
```

master:

```
1 metadata items
  fileSize = 16558
```

with the change:

```
4 metadata items
  fileSize = 16558
  title = Sine
  artist = Test
  software = Lavf61.7.103
```

The change asks `pkg-config --exists` whether the libraries are present, so an empty `--cflags` no longer turns the backends off.

cc @pkgdemon
