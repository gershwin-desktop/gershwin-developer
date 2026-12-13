# monospace-default-fixed-pitch.patch

Equivalent of upstream libs-back PR #172 (merged), which asks fontconfig
for the monospace family; our pin predates it. Drop this patch when the
pin moves past #172.

Difference from upstream: when fontconfig matches no font, upstream
falls back to its list of font names, while this patch raises.
