+connectionWithRegisteredName:host:usingNameServer: wrote the remote name into the connection it got back from +connectionWithReceivePort:sendPort:, which is nil when no receive port of the send port's class can be created, so the caller crashed instead of getting nil. Reproducer (a port class whose +port returns nil, handed out by a name server):

```objc
#import <Foundation/Foundation.h>

/* A port class that cannot create a receive port of its own. */
@interface NoRecvPort : NSPort
@end
@implementation NoRecvPort
+ (id) port { return nil; }
@end

@interface FixedNameServer : NSPortNameServer
@end
@implementation FixedNameServer
+ (id) allocWithZone: (NSZone*)z { return NSAllocateObject(self, 0, z); }
- (NSPort*) portForName: (NSString*)n onHost: (NSString*)h
{
  return [[[NoRecvPort alloc] init] autorelease];
}
@end

int main()
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  NSConnection *c;

  fprintf(stderr, "looking up a registered name whose port cannot be paired\n");
  c = [NSConnection connectionWithRegisteredName: @"svc" host: nil
                                 usingNameServer: [FixedNameServer new]];
  fprintf(stderr, "result: %s\n", c == nil ? "nil" : "a connection");
  [arp release];
  return 0;
}
```

Built against libgnustep-base from master:

```
looking up a registered name whose port cannot be paired
Segmentation fault (core dumped)
```

With the change:

```
looking up a registered name whose port cannot be paired
result: nil
```

The change only assigns the remote name when a connection was made. Tests/base/NSConnection/nilConnection.m covers it and crashes on master the same way.

cc @pkgdemon
