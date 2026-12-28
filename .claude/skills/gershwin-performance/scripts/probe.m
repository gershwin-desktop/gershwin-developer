#import <AppKit/AppKit.h>
#import "X11AppSupport.h"
#include <X11/Xlib.h>
#include <sys/time.h>
/* K icons, each asking "visible window for my pid?" then "window titled like me?" */
int main(int argc, char **argv)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int K = atoi(argv[1]);
    BOOL snapshot = (argc > 2 && strcmp(argv[2], "snapshot") == 0);
    GWX11WindowManager *wm = [GWX11WindowManager sharedManager];
    Display *dpy = [wm openDisplay];
    unsigned long seq0 = XNextRequest(dpy);
    struct timeval t0, t1; gettimeofday(&t0, NULL);
    int hits = 0;
#ifdef HAVE_SNAPSHOT
    GWX11ClientSnapshot *snap = snapshot ? [wm clientSnapshot] : nil;
#endif
    for (int i = 0; i < K; i++) {
        pid_t pid = (pid_t)(100000 + i);
        NSString *name = [NSString stringWithFormat:@"icon%d", i];
#ifdef HAVE_SNAPSHOT
        if (snapshot) {
            hits += [snap hasVisibleWindowsForPID:pid] ? 1 : 0;
            hits += [[snap windowsMatchingName:name] count];
            continue;
        }
#endif
        hits += [wm hasWindowsForPID:pid] ? 1 : 0;
        hits += [[wm windowsMatchingName:name] count];
    }
    gettimeofday(&t1, NULL);
    printf("mode=%s icons=%d hits=%d requests=%lu ms=%.1f\n", snapshot ? "snapshot" : "old", K, hits,
           XNextRequest(dpy) - seq0,
           (t1.tv_sec - t0.tv_sec) * 1000.0 + (t1.tv_usec - t0.tv_usec) / 1000.0);
    [pool drain];
    return 0;
}
