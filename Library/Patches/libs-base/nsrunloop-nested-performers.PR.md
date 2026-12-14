-[NSRunLoop _checkPerformers:] takes every pending performer out of all modes before it fires the first one, so a performer that runs a nested run loop (a modal panel, a menu) keeps the performers scheduled behind it from firing until it returns, even in the mode the nested loop runs. Reproducer: second() is scheduled in both modes and queued behind first(), which runs a nested loop in NestedMode.

```objc
#import <Foundation/Foundation.h>

static NSString * const nestedMode = @"NestedMode";
static int step = 0;

@interface Job : NSObject
- (void) first: (id)arg;
- (void) second: (id)arg;
@end

@implementation Job
- (void) first: (id)arg
{
  fprintf(stderr, "%d: first() starts, runs a nested run loop in %s\n",
    ++step, [nestedMode UTF8String]);
  [[NSRunLoop currentRunLoop] runMode: nestedMode
    beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.3]];
  fprintf(stderr, "%d: first() ends\n", ++step);
}

- (void) second: (id)arg
{
  fprintf(stderr, "%d: second() runs\n", ++step);
}
@end

int main()
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  NSRunLoop *run = [NSRunLoop currentRunLoop];
  Job *job = [Job new];
  NSTimer *keep = [NSTimer timerWithTimeInterval: 1000 target: job
    selector: @selector(second:) userInfo: nil repeats: YES];

  [run addTimer: keep forMode: nestedMode];
  [run performSelector: @selector(first:) target: job argument: nil order: 0
    modes: [NSArray arrayWithObject: NSDefaultRunLoopMode]];
  [run performSelector: @selector(second:) target: job argument: nil order: 1
    modes: [NSArray arrayWithObjects: NSDefaultRunLoopMode, nestedMode, nil]];
  [run runMode: NSDefaultRunLoopMode
    beforeDate: [NSDate dateWithTimeIntervalSinceNow: 1.0]];
  [arp release];
  return 0;
}
```

master:

```
1: first() starts, runs a nested run loop in NestedMode
2: first() ends
3: second() runs
```

With the change second() runs inside the nested loop, as it was scheduled to:

```
1: first() starts, runs a nested run loop in NestedMode
2: second() runs
3: first() ends
```

Each performer now stays registered until it is about to fire, and one that was fired or cancelled meanwhile is skipped; performers queued while firing still wait for the next pass. Tests/base/NSRunLoop/nestedPerformers.m covers three cases (fired in the nested loop and only once, not scheduled in the nested mode so it waits, cancelled by an earlier performer so it never fires); the other Tests/base/NSRunLoop tests give the same results with and without the change.

cc @pkgdemon
