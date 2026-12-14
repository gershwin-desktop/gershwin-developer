A timer scheduled in several modes, as -performSelector:withObject:afterDelay:inModes: does, is only dropped from a mode when that mode runs, so a program that cancels and reschedules such a timer on every event but never runs one of the modes (a modal panel mode without a modal panel) keeps every cancelled timer and finally logs the "timers scheduled in mode" warning. Reproducer:

```objc
#import <Foundation/Foundation.h>
#import <Foundation/NSDebug.h>

static NSString * const unrunMode = @"UnrunMode";

@interface Pauser : NSObject
- (void) check: (id)ignored;
@end
@implementation Pauser
- (void) check: (id)ignored {}
@end

int main()
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  Pauser *pauser = [[Pauser new] autorelease];
  NSArray *modes = [NSArray arrayWithObjects:
    NSDefaultRunLoopMode, unrunMode, nil];
  int i;

  GSDebugAllocationActive(YES);
  for (i = 1; i <= 1000; i++)
    {
      NSAutoreleasePool *pool = [NSAutoreleasePool new];

      [NSObject cancelPreviousPerformRequestsWithTarget: pauser
        selector: @selector(check:) object: nil];
      [pauser performSelector: @selector(check:) withObject: nil
        afterDelay: 0.15 inModes: modes];
      [[NSRunLoop currentRunLoop] runMode: NSDefaultRunLoopMode
        beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.001]];
      [pool release];
      if (i % 250 == 0)
        {
          fprintf(stderr, "after %4d reschedules: %d NSTimer objects alive\n",
            i, GSDebugAllocationCount([NSTimer class]));
        }
    }
  [arp release];
  return 0;
}
```

master:

```
after  250 reschedules: 251 NSTimer objects alive
after  500 reschedules: 501 NSTimer objects alive
after  750 reschedules: 751 NSTimer objects alive
2026-12-14 19:45:12.261 unrun[4322:4322] WARNING ... there are 1000 timers scheduled in mode UnrunMode of <NSRunLoop: 0x559f788bf248>
after 1000 reschedules: 1001 NSTimer objects alive
```

With the change:

```
after  250 reschedules: 2 NSTimer objects alive
after  500 reschedules: 2 NSTimer objects alive
after  750 reschedules: 2 NSTimer objects alive
after 1000 reschedules: 2 NSTimer objects alive
```

-addTimer:forMode: now drops invalidated timers from the front of the mode's heap before it pushes the new one. Cancelled timers that sit behind a valid one are still only dropped when their mode runs. Tests/base/NSRunLoop/unrunModeTimers.m covers it (201 live timers on master, 2 with the change).

cc @pkgdemon
