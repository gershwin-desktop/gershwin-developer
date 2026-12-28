#!/usr/bin/env python3
"""Read-only analysis of a bump of the gershwin-developer pins.

For every repository that has a Pin in Library/Repositories.csv (plus any
repository that has a directory in Library/Patches/):

  * where the local checkout in Sources/ really sits (merge base with
    upstream, ahead/behind, dirty files),
  * pin vs upstream head (date, commits, files),
  * every patch, alone, on a clean tree at the pin and at upstream head
    (the same dry run Library/Scripts/patch.sh uses): applies / already-in /
    FAILS, plus the patches that fail in a cumulative apply,
  * for each patch the upstream commits since the pin on the files it touches,
  * subjects between pin and head that mention things that break or change
    behavior.

Nothing under Sources/ is modified: work happens in `git clone --shared`
copies in the output directory.

Usage:  pin_scan.py OUTDIR [repo ...]
Env:    DEV=<gershwin-developer checkout>   (default: the checkout holding this script)
        SRC=<directory with the checkouts>  (default: $DEV/Library/Sources)
Output: OUTDIR/scan.json and OUTDIR/report.txt (printed as well).
        Keep OUTDIR somewhere durable, not /tmp.
"""
import glob, json, os, re, shutil, subprocess, sys

# the script sits in <repo>/.claude/skills/<skill>/scripts/
DEV = os.environ.get("DEV") or os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../.."))
SRC = os.environ.get("SRC") or DEV + "/Library/Sources"
if len(sys.argv) < 2 or sys.argv[1].startswith("-"):
    sys.exit("usage: pin_scan.py OUTDIR [repo ...]")
OUT = os.path.abspath(sys.argv[1])
ONLY = sys.argv[2:]
os.makedirs(OUT, exist_ok=True)

KEY = re.compile(r"version|archive|coder|encod|decod|ABI|abi\b|break|deprecat|remov|rename|theme|Menu\.app|"
                 r"external|scale|gorm|nib|C11|gnu11|config\.make|soname|storeStrong|eventfd|wayland|"
                 r"decorat|NSSound|dock|attention|child window|API", re.I)


def run(cmd, cwd=None, timeout=1800):
    return subprocess.run(cmd, shell=True, cwd=cwd, capture_output=True, text=True, timeout=timeout)


def out(cmd, cwd=None):
    return run(cmd, cwd).stdout.strip()


def repositories():
    rows = []
    for line in open(DEV + "/Library/Repositories.csv"):
        if line.startswith("#") or line.startswith("Name,") or not line.strip():
            continue
        f = (line.strip().split(",") + ["", "", "", ""])[:4]
        rows.append(dict(name=f[0], url=f[1], pin=f[2], restart=f[3]))
    have = {r["name"] for r in rows}
    for d in sorted(glob.glob(DEV + "/Library/Patches/*/")):
        n = os.path.basename(d.rstrip("/"))
        if n not in have:
            rows.append(dict(name=n, url="", pin="", restart="", note="patches but no CSV row"))
    return [r for r in rows if r["pin"] or os.path.isdir("%s/Library/Patches/%s" % (DEV, r["name"]))]


def scan(r):
    n = r["name"]
    info = dict(r)
    shared = "%s/%s" % (SRC, n)
    if not os.path.isdir(shared + "/.git"):
        info["error"] = "no checkout in Sources"
        return info
    info["local_head"] = out("git rev-parse --short HEAD", shared)
    info["local_branch"] = out("git branch --show-current", shared)
    info["local_dirty"] = len(out("git status --short", shared).splitlines())
    info["remotes"] = sorted({" ".join(l.split()[:2]) for l in out("git remote -v", shared).splitlines()})
    c = "%s/%s" % (OUT, n)
    shutil.rmtree(c, ignore_errors=True)
    run("git clone -q --shared --no-checkout %s %s" % (shared, c))
    run("git remote add up %s" % r["url"], c)
    f = run("git fetch -q up", c)
    if f.returncode != 0:
        info["error"] = "fetch failed: " + f.stderr[-200:]
        return info
    run("git remote set-head up -a", c)
    up = out("git symbolic-ref -q --short refs/remotes/up/HEAD", c) or "up/master"
    info["up"] = up
    info["up_head"] = out("git rev-parse --short %s" % up, c)
    info["up_date"] = out("git log -1 --format=%%cs %s" % up, c)
    head = out("git rev-parse HEAD", shared)
    mb = out("git merge-base %s %s" % (head, up), c)
    info["local_base"] = out("git log -1 --format='%%h %%cs' %s" % mb, c)
    info["local_behind_up"] = out("git rev-list --count %s..%s" % (mb, up), c)
    pin = r["pin"]
    if pin:
        info["pin_date"] = out("git log -1 --format=%%cs %s" % pin, c)
        info["pin_to_up"] = out("git rev-list --count %s..%s" % (pin, up), c)
        info["pin_to_up_files"] = out("git diff --shortstat %s %s" % (pin, up), c)
        info["pin_is_ancestor_of_local"] = run("git merge-base --is-ancestor %s %s" % (pin, head), c).returncode == 0
        info["local_vs_pin"] = out("git rev-list --count %s..%s" % (pin, head), c) + " local-only, merge-base with pin " + \
            out("git log -1 --format='%%h %%cs' %s" % out("git merge-base %s %s" % (head, pin), c), c)
        info["flagged"] = [l for l in out("git log --no-merges --format='%%h %%cs %%s' %s..%s" % (pin, up), c).splitlines() if KEY.search(l)][:40]
    info["local_only"] = out("git log --format='%%h %%cs %%an %%s' %s..%s | head -10" % (up, head), c).splitlines()
    patches = sorted(glob.glob("%s/Library/Patches/%s/*.patch" % (DEV, n)))
    info["patches"] = {}
    for tag, ref in ([("pin", pin)] if pin else []) + [("head", up)]:
        for p in patches:
            run("git checkout -q -f %s && git clean -fdq" % ref, c)     # clean: leftover new files give false FAILS
            b = os.path.basename(p)
            rev = run("patch -p1 -R -f --dry-run -t -i %s" % p, c).returncode == 0
            fwd = run("patch -p1 -N --dry-run -t -i %s" % p, c)
            st = "already-in" if rev else ("applies" if fwd.returncode == 0 else "FAILS")
            d = info["patches"].setdefault(b, {})
            d[tag] = st
            if st == "FAILS":
                d[tag + "_why"] = " | ".join(l for l in (fwd.stdout + fwd.stderr).splitlines() if "FAILED" in l or "can't find" in l)[:300]
        run("git checkout -q -f %s && git clean -fdq" % ref, c)
        cum = []
        for p in patches:                                                # all in patch.sh order
            if run("patch -p1 -R -f --dry-run -t -i %s" % p, c).returncode == 0:
                continue
            if run("patch -p1 -N -t -i %s" % p, c).returncode != 0:
                cum.append(os.path.basename(p))
            run("find . -name '*.rej' -delete; find . -name '*.orig' -delete", c)
        info["cumulative_fail_" + tag] = cum
    for p in patches:                                                    # overlap with upstream work
        b = os.path.basename(p)
        files = [x for x in re.findall(r"^\+\+\+ b/(\S+)", open(p, errors="replace").read(), re.M) if "Tests/" not in x]
        since = pin or up
        subj = []
        for fl in files:
            subj += out("git log --no-merges --format='%%h %%cs %%an: %%s' %s..%s -- %s" % (since, up, fl), c).splitlines()
        seen, uniq = set(), []
        for s in subj:
            if s.split()[0] not in seen:
                seen.add(s.split()[0]); uniq.append(s)
        info["patches"][b]["files"] = files
        info["patches"][b]["upstream_commits"] = uniq[:6]
        info["patches"][b]["upstream_count"] = len(uniq)
        info["patches"][b]["purpose"] = out("git log -1 --format=%%s -- Library/Patches/%s/%s" % (n, b), DEV)[:140]
    run("git checkout -q -f %s && git clean -fdq" % up, c)
    return info


def report(res):
    L = []
    L.append("# state (pin / local checkout / upstream head)")
    for n, i in res.items():
        if "error" in i:
            L.append("%-28s %s" % (n, i["error"])); continue
        L.append("%-28s pin %-8s %s | local %s on %s, dirty %s, base %s (%s behind head) | head %s %s | pin..head %s commits, %s" % (
            n, i["pin"] or "-", i.get("pin_date", ""), i["local_head"], i["local_branch"], i["local_dirty"],
            i["local_base"], i["local_behind_up"], i["up_head"], i["up_date"], i.get("pin_to_up", "-"), i.get("pin_to_up_files", "")))
        if i.get("local_only"):
            L.append("    local-only vs upstream: " + "; ".join(x[:70] for x in i["local_only"][:4]))
    L.append("")
    L.append("# patches (pin / head)")
    tot = dict(applies=0, FAILS=0)
    for n, i in res.items():
        for b, p in i.get("patches", {}).items():
            L.append("%-28s %-48s pin:%-10s head:%-10s upstream-commits-on-files:%s" % (n, b, p.get("pin", "-"), p.get("head"), p.get("upstream_count")))
            if p.get("head") == "FAILS":
                L.append("      why: %s" % p.get("head_why", ""))
            if p.get("head") in ("FAILS", "already-in") or p.get("upstream_count", 0) >= 4:
                for u in p.get("upstream_commits", [])[:4]:
                    L.append("      upstream: " + u[:130])
        if i.get("cumulative_fail_head"):
            L.append("%-28s cumulative failures at head: %s" % (n, ", ".join(i["cumulative_fail_head"])))
    L.append("")
    L.append("# flagged upstream subjects (pin..head)")
    for n, i in res.items():
        if i.get("flagged"):
            L.append("== " + n)
            L += ["   " + x[:140] for x in i["flagged"][:25]]
    return "\n".join(L)


if __name__ == "__main__":
    res = {}
    for r in repositories():
        if ONLY and r["name"] not in ONLY:
            continue
        res[r["name"]] = scan(r)
        json.dump(res, open(OUT + "/scan.json", "w"), indent=1)
        print(r["name"], res[r["name"]].get("pin_to_up", res[r["name"]].get("error")), flush=True)
    text = report(res)
    open(OUT + "/report.txt", "w").write(text)
    print(text)
