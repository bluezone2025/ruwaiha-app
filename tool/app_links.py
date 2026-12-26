#!/usr/bin/env python3
"""BZ_APP_LINKS: add the store's domain to the Android app, so its product / section links open in the app.

Usage: python3 tool/app_links.py store.com
Adds to the main activity an auto-verified intent filter for https://store.com (and www.) with the website's
paths /<id>/product, /<id>/category, /<id>/sub_category, and turns Flutter's own route deep linking off
(lib/links.dart opens the pages). Android checks https://store.com/.well-known/assetlinks.json (served by the store).
"""
import re
import sys

host = (sys.argv[1] if len(sys.argv) > 1 else '').strip().lower()
if not re.fullmatch(r'[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+', host):
    sys.exit('app_links: not a domain: %r' % host)
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p, encoding='utf-8').read()
if 'BZ_APP_LINKS' in s:
    print('app_links: already there')
    sys.exit(0)
hosts = [host] if host.startswith('www.') else [host, 'www.' + host]
data = ''.join(
    '                <data android:scheme="https" android:host="%s" android:pathPattern="/.*/%s"/>\n' % (h, k)
    for h in hosts for k in ('product', 'category', 'sub_category'))
block = ('            <!-- BZ_APP_LINKS: the store\'s links open in the app -->\n'
         '            <meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>\n'
         '            <intent-filter android:autoVerify="true">\n'
         '                <action android:name="android.intent.action.VIEW"/>\n'
         '                <category android:name="android.intent.category.DEFAULT"/>\n'
         '                <category android:name="android.intent.category.BROWSABLE"/>\n'
         + data +
         '            </intent-filter>\n')
j = s.find('</activity>')
if j < 0:
    sys.exit('app_links: no </activity> in the manifest')
i = s.rfind('\n', 0, j) + 1  # the start of that line
s = s[:i] + block + s[i:]
open(p, 'w', encoding='utf-8').write(s)
print('app_links: https://%s opens the app' % ', '.join(hosts))
