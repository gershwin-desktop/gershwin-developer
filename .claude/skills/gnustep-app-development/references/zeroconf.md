# NSNetService / zeroconf debugging

Symptoms: missing or garbled addresses, port 0, resolve error -72000, Linux
and BSD differ.

## Backend

- libs-base uses `--with-zeroconf-api=mdns` (GSMDNSNetServices.m,
  mDNSResponder libdns_sd; NextBSD/FreeBSD) or Avahi (GS_USE_AVAHI,
  GSAvahiNetService.m; Linux). A fix in one is not compiled in the other.
- mdns backend on Avahi's dns_sd compat library returns 0 addresses (record
  queries unimplemented): no cross-check that way.

## Ground truth

- `dns-sd -B _ssh._tcp`, `dns-sd -L <name> _ssh._tcp`,
  `dns-sd -G v4v6 <host>.local`
- `avahi-browse -rt _ssh._tcp`

## Resolve tool

Foundation tool: `initWithDomain:@"local." type:@"_ssh._tcp." name:@"X"`,
delegate, `resolveWithTimeout:5`, run loop ~7 s; per `-addresses` NSData print
length, `sa_family`, port, `inet_ntop`. Expect 16/family 2 (IPv4), 28/family 28
(BSD) or 10 (Linux) for IPv6, port set.
`netServiceDidResolveAddress:` fires per address: refresh each time.

## Reading broken output

- `<00000000 c0a8000a 00000000 00000000>` (len/family/port 0, address right):
  sockaddr built in storage whose lifetime ended; optimizer drops the stores.
- IPv6 `0021:00db:..` for `2001:0db8:..`: `%x` lost leading zeros.
- len 128 entries, one address only, 127.0.0.1 for local services, -72000 for
  types ending ".": old Avahi backend.
- Current libs-base source has both backend bugs fixed; if you see them, check
  the installed build.

## App trap

`+dictionaryFromTXTRecordData:` yields NSNull for valueless keys and an
empty-key entry for an empty record; check class before `bytes`/`initWithData:`
(see NetworkBrowser TXTRecordFormatter).

## Verify

Same services on both systems, compare address sets (order may differ). Use
2001:db8::/32 in anything public, never real IPv6 addresses.
