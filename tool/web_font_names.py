# Give every font of the web build a name that changes with each build (MaterialIcons-Regular.<run>.otf),
# and point FontManifest.json at the new names. The platform's simulator keeps fonts in the browser cache,
# so an old font without the newest icons was kept after an update and new icons showed as empty spaces.
# ASCII only.
import json, os, sys

web = sys.argv[1]
tag = sys.argv[2]
man = os.path.join(web, 'assets', 'FontManifest.json')
data = json.load(open(man))
n = 0
for fam in data:
    for f in fam.get('fonts', []):
        a = f.get('asset', '')
        src = os.path.join(web, 'assets', a)
        if not a or not os.path.isfile(src):
            continue
        base, ext = os.path.splitext(a)
        new = base + '.' + tag + ext
        os.rename(src, os.path.join(web, 'assets', new))
        f['asset'] = new
        n += 1
json.dump(data, open(man, 'w'))
print('renamed fonts:', n)
