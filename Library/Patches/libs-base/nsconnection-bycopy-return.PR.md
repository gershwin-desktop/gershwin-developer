gnustep/libs-base#910 https://github.com/gnustep/libs-base/pull/910 (branch probonopd:fix-nsconnection-bycopy-return)

Title: NSConnection: honor bycopy and byref on returned objects

A method declared to return `(bycopy NSArray *)` still sends its result back over a connection as a proxy: `-[NSConnection _service_forwardForProxy:]` encodes the return value with `-encodeValueOfObjCType:at:` and drops the qualifier, while arguments already go through `-encodeBycopyObject:` / `-encodeByrefObject:` (`cifframe_dissect_call()`). The caller then pays one round trip per message to the result, and a `for ... in` loop over it crashes, because `-countByEnumeratingWithState:objects:count:` cannot pass its C array over the connection.

Reproducer (server and client in one process, two local ports):

```objc
#import <Foundation/Foundation.h>
@protocol P
- (bycopy NSArray*) items;
@end
@interface S : NSObject <P>
@end
@implementation S
- (bycopy NSArray*) items
{
  return [NSArray arrayWithObjects: @"a", @"b", @"c", nil];
}
@end
int main()
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  NSPort *sp = [NSPort port];
  NSConnection *s = [[NSConnection alloc] initWithReceivePort: sp sendPort: nil];
  NSConnection *c;
  id proxy;
  id items;
  [s setRootObject: [[S new] autorelease]];
  c = [[NSConnection alloc] initWithReceivePort: [NSPort port] sendPort: sp];
  proxy = [c rootProxy];
  [proxy setProtocolForProxy: @protocol(P)];
  items = [proxy items];
  printf("items is %s\n", [items isProxy] ? "a proxy" : "a copy");
  for (id o in items)
    {
      printf("%s\n", [o UTF8String]);
    }
  [arp release];
  return 0;
}
```

```
master:            items is a proxy
                   Segmentation fault (exit 139)
with this change:  items is a copy
                   a
                   b
                   c
```

The change encodes a returned object with `-encodeBycopyObject:` or `-encodeByrefObject:` when the return type carries the qualifier, as is done for arguments; unqualified return values are encoded as before. The new test `Tests/base/NSConnection/bycopyReturn.m` checks bycopy, byref and unqualified returns:

```
$ cd Tests && gnustep-tests base/NSConnection base/NSMessagePort base/NSProxy
master:            Failed test: bycopyReturn.m:63 ... a bycopy return value arrives as a copy, not as a proxy
                   106 Passed tests, 1 Failed test
with this change:  107 Passed tests
```

cc @pkgdemon
