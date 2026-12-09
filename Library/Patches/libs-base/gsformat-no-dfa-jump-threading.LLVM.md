# LLVM: DFAJumpThreading drops the address of a label in a computed goto table

Found while chasing "unable to contact GDNC server" on Windows: gdnc crashed
at start with a jump to address 1. Reduced, not yet reported
upstream; this is the text for the report.

## What happens

`GSPrivateFormat` in GNUstep libs-base `Source/GSFormat.m` (derived from
glibc's vfprintf) dispatches with computed gotos:

    static const void *const step4_jumps[31] = { &&do2_form_unknown, ...,
        &&do2_form_integer, &&do2_form_unsigned, ... };
    ...
    goto *step4_jumps[CHAR_CLASS (spec)];

Compiled with clang 23.1.5 at -O2 (x86_64-w64-mingw32; llvm-mingw
20261104 and MSYS2 clang 23.1.5-1 give the same), entry 16 of
`step4_jumps` (`&&do2_form_unsigned`) is emitted as the constant 1 with no
relocation. Any format with `%u` therefore jumps to address 1. With
`-mllvm -enable-dfa-jump-thread=false` the entry is the label address, and so
it is with clang 22.1.8, where the pass is off by default; clang 22.1.8 with
`-mllvm -enable-dfa-jump-thread=true` shows the same bug.

## How to see it

    clang --target=x86_64-w64-mingw32 -x objective-c -fobjc-runtime=gnustep-2.0 \
        -fblocks -O2 -c GSFormat.m -o GSFormat.o      # plus libs-base's include paths
    llvm-objdump -s -j .rdata GSFormat.o              # step4_jumps + 16*8: 01 00 00 00 00 00 00 00

`-mllvm -opt-bisect-limit=N` pins it to pass 1264 of 2019,
`dfa-jump-threading on GSPrivateFormat`: limit 1263 keeps the address, 1264
loses it.

## Expected

A block whose address is taken by a global (a `blockaddress` constant) must
not be deleted or have its uses replaced when the pass has threaded its
predecessors around it.

## What the pass does (reduced test case, 66 lines)

`gsformat-no-dfa-jump-threading.reduced.ll` is the IR of `GSPrivateFormat`
before the pass, reduced with llvm-reduce 23.1.5 from the real function. It has
a global table of `blockaddress` constants and an `indirectbr` listing all the
blocks the table points to, with one block (`%8`) that ends in a `switch` on a
phi, which is what DFA jump threading looks for.

    opt -passes=dfa-jump-threading -enable-dfa-jump-thread=true reduced.ll -S

After the pass the table still contains `blockaddress(@GSPrivateFormat, %8)`,
but the `indirectbr` now lists the cloned block `%9` where it listed `%8`, and
`%8` has "No predecessors!". The edge from the `indirectbr` was redirected to
the clone although the original block is address-taken through the global
table, so it is still reachable by the jump. The next pass that removes
unreachable blocks deletes `%8` and rewrites its address to 1:

    opt -passes='dfa-jump-threading,simplifycfg' -enable-dfa-jump-thread=true reduced.ll -S
    ... [ptr blockaddress(...), ..., ptr inttoptr (i32 1 to ptr), ...]

`simplifycfg` alone leaves the table intact, as does leaving the pass out. In
clang 23 the pass is on by default, so plain `-O2` is enough for the real file.

The pass should not rewire an edge of an `indirectbr` to a clone (or should
keep the original block as a destination), because a block whose address is
taken can be entered through the table.

## Where things stand

Our workaround is `gsformat-no-dfa-jump-threading.patch`. Not yet reported
upstream. To reproduce with the tools used here: llvm-mingw 20261104 (LLVM
23.1.5) for clang, and MSYS2's `mingw-w64-ucrt-x86_64-llvm-tools` for `opt` and
`llvm-reduce`; the pre-pass IR comes from
`-mllvm -print-before=dfa-jump-threading -print-module-scope -filter-print-funcs=GSPrivateFormat`
under `opt -passes='default<O2>' -enable-dfa-jump-thread=true`.
