Load a second URL on the same host instead of returning the first one's data

`-[NSData dataWithContentsOfURL:]` returns the data of the previously loaded URL for any other URL on the same host. We saw this downloading several filter lists from one server: every list came back as a copy of the first. `GSHTTPURLHandle` caches its handles by scheme, host and port so that a connection can be reused, and `+cachedHandleForURL:` hands out the handle with the new URL set but with its earlier load still marked as succeeded, so `-resourceDataUsingCache:` returns the old data without making a request.

The new test `Tests/base/NSURLHandle/test02.m` loads `/200`, then `/404`, then `/200` from the StatusServer helper. On master:

```
Passed test:       test02.m:35 ... the first URL on a host gets its data
Failed test:       test02.m:40 ... a second URL on the same host is loaded, not given the first one's data
Passed test:       test02.m:44 ... the first URL again gets its data
```

With this change all three pass (run twice each); the existing NSURLHandle tests still pass.

When the cached handle last loaded a different URL, its load is now ended with `-endLoadInBackground`, which keeps an idle connection for reuse, so the new URL is loaded.

cc @pkgdemon
