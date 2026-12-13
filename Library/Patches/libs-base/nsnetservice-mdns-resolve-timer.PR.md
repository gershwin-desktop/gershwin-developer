With the mDNS (mDNSResponder) backend, every NSNetService that has been resolved and then stopped keeps a timer that polls a freed DNSServiceRef every 0.3 seconds for the life of the process. Each poll makes the dns_sd client stub syslog `DNSServiceRefSockFD called with NULL DNSServiceRef`; a daemon that resolves a handful of peers writes dozens of these lines a second, and `-stop` can crash with `GSAutoreleasedMemory(instance) does not recognize setFireDate:`.

```objc
#import <Foundation/Foundation.h>

@interface Probe : NSObject <NSNetServiceBrowserDelegate, NSNetServiceDelegate>
{
  NSMutableArray *services;
}
@end

@implementation Probe
- (id) init
{
  if ((self = [super init]) != nil)
    {
      services = [NSMutableArray new];
    }
  return self;
}
- (void) netServiceBrowser: (NSNetServiceBrowser *)b
	    didFindService: (NSNetService *)s
		moreComing: (BOOL)more
{
  [services addObject: s];
  [s setDelegate: self];
  [s resolveWithTimeout: 5.0];
}
- (void) netServiceDidResolveAddress: (NSNetService *)s
{
  printf("resolved %s\n", [[s name] UTF8String]);
  [s stop];
}
@end

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  Probe *probe = [Probe new];
  NSNetServiceBrowser *browser = [NSNetServiceBrowser new];

  [browser setDelegate: probe];
  [browser searchForServicesOfType: @"_apple-midi._udp." inDomain: @"local."];
  [[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 15.0]];
  [pool drain];
  return 0;
}
```

With one `_apple-midi._udp` service on the network, counting the syslog lines the program causes while it runs (`syslog -w 0 | grep -c 'NULL DNSServiceRef'`):

```
before:  resolved ThinkPad    47 lines
after:   resolved ThinkPad    0 lines
```

The resolve callback set `service->timer` to a new, unscheduled, autoreleased timer and left the scheduled one running unreferenced. This frees the finished resolve and lets the scheduled timer poll the address query, so `-stop` invalidates the timer that is actually running; a failure to start the query is reported through `-netService:didNotResolve:`.

cc @pkgdemon
