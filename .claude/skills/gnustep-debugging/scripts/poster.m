/*
 * poster [count] - flood gdnc with 4 KB distributed notifications
 * (deliverImmediately) so a client that stopped reading fills its socket.
 * An unpatched gdnc can crash from this, so run it only as an isolated test
 * user (uitestN) against that user's gdnc:
 *   sudo -u <test-user> env HOME=<home> GNUSTEP_USER_ROOT=<home>/.GNUstep \
 *     sh -c '. /System/Library/Makefiles/GNUstep.sh; cd /tmp; timeout 60 ./poster 200'
 * Build: clang $(gnustep-config --objc-flags) poster.m -o poster $(gnustep-config --base-libs)
 */
#import <Foundation/Foundation.h>

int main(int argc, char **argv)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  int count = argc > 1 ? atoi(argv[1]) : 100;
  NSDistributedNotificationCenter *dnc = [NSDistributedNotificationCenter defaultCenter];
  NSString *pad = [@"" stringByPaddingToLength: 4000 withString: @"x" startingAtIndex: 0];
  NSDictionary *info = [NSDictionary dictionaryWithObject: pad forKey: @"pad"];
  int i;
  for (i = 0; i < count; i++)
    {
      [dnc postNotificationName: @"GSDebugFloodNotification"
                         object: nil
                       userInfo: info
             deliverImmediately: YES];
    }
  printf("posted %d\n", count);
  [pool release];
  return 0;
}
