# inter-bold.patch

Why: our UI font is Inter, but the bold system font has no user default of
its own, so the fontconfig and Art enumerators fell back to their fixed name
lists and ended at `Helvetica-Bold`, which is not installed. Every bold UI
title then came out in the regular weight. The patch puts `Inter` and
`Inter-Bold` at the top of those lists.

Kept local: it hardcodes the name of the font we ship, which is a choice of
this desktop, not of GNUstep. Upstream solved the general problem since our
pin: gnustep/libs-back#172 and #174 derive the bold font from the system
font family. Check bold titles once the libs-back pin moves past those
and drop this patch then.
