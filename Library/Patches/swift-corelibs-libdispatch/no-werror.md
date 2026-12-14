# no-werror.patch

Why: libdispatch builds with `-Werror`, so every compiler release that adds
a warning stops the whole desktop build (clang 23 on Arch and Manjaro with
`-Wunused-but-set-global`, Artix with `-Wsign-conversion`). The patch keeps
the warnings but does not turn them into errors.

Kept local: upstream develops libdispatch and wants new warnings to fail
its own CI; we only build it. The specific warning from clang 23 was fixed
upstream in swiftlang/swift-corelibs-libdispatch#952.
