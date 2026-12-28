# make-strings.py MAP.json LANG [--keys]
# Run in the project directory. Collects every _(@"...") and
# NSLocalizedString(@"...") key (adjacent literals concatenated) from *.m
# and writes LANG.lproj/Localizable.strings from MAP.json (English -> target),
# leaving out keys whose translation equals the key. --keys only prints the
# keys as JSON (to merge with the gorm extraction for the translator).
import re,glob,json,sys
lit=r'@?"((?:[^"\\]|\\.)*)"'
pat=re.compile(r'(?:NSLocalizedString|\b_)\(\s*((?:'+lit+r'\s*)+)')
keys=[]
for f in sorted(glob.glob('**/*.m',recursive=True)):
    if 'Tests' in f: continue
    for m in pat.finditer(open(f).read()):
        k=bytes(''.join(re.findall(lit,m.group(1))),'utf-8').decode('unicode_escape')
        if k not in keys: keys.append(k)
if '--keys' in sys.argv:
    print(json.dumps(keys,ensure_ascii=False,indent=1)); sys.exit(0)
tr=json.load(open(sys.argv[1]))
lang=sys.argv[2]
def esc(s):
    out=''
    for ch in s:
        if ch=='"': out+='\\"'
        elif ch=='\\': out+='\\\\'
        elif ch=='\n': out+='\\n'
        elif ord(ch)>127: out+='\\U%04x'%ord(ch)
        else: out+=ch
    return out
lines=['/* Strings the code sets itself; the .gorm panels are translated in the\n   '+lang+'.lproj .gorm copies. */\n']
miss=[k for k in keys if k not in tr]
for k in sorted(keys, key=str.lower):
    if k in tr and tr[k]!=k:
        lines.append('"%s" = "%s";'%(esc(k),esc(tr[k])))
import os; os.makedirs(lang+'.lproj',exist_ok=True)
open(lang+'.lproj/Localizable.strings','w').write('\n'.join(lines)+'\n')
print('missing',miss)
