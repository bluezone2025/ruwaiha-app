#!/usr/bin/env python3
"""Uploads an Android App Bundle to Google Play (a testing track) with a Play service account.
Usage: play_upload.py <service-account.json> <package name> <file.aab> [track: internal|alpha|beta]
Google needs the first version of an app to be uploaded by hand in Play Console; after that this works.
The new release is left as a draft, so nothing reaches users until someone presses release in Play Console."""
import sys

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/'
UPLOAD = 'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/'


def main():
    key, pkg, aab = sys.argv[1], sys.argv[2], sys.argv[3]
    track = (sys.argv[4] if len(sys.argv) > 4 else 'internal').strip() or 'internal'
    if track not in ('internal', 'alpha', 'beta'):
        track = 'internal'
    cred = service_account.Credentials.from_service_account_file(key, scopes=['https://www.googleapis.com/auth/androidpublisher'])
    cred.refresh(Request())
    h = {'Authorization': 'Bearer ' + cred.token}

    r = requests.post(API + pkg + '/edits', headers=h, json={}, timeout=60)
    if r.status_code != 200:
        sys.exit('Google Play: could not start an edit (HTTP %d): %s' % (r.status_code, r.text[:300]))
    edit = r.json()['id']
    with open(aab, 'rb') as f:
        r = requests.post(UPLOAD + pkg + '/edits/' + edit + '/bundles?uploadType=media',
                          headers=dict(h, **{'Content-Type': 'application/octet-stream'}), data=f, timeout=900)
    if r.status_code != 200:
        sys.exit('Google Play: upload refused (HTTP %d): %s' % (r.status_code, r.text[:300]))
    code = r.json()['versionCode']
    r = requests.put(API + pkg + '/edits/' + edit + '/tracks/' + track, headers=h, timeout=60,
                     json={'track': track, 'releases': [{'versionCodes': [str(code)], 'status': 'draft'}]})
    if r.status_code != 200:
        sys.exit('Google Play: track update refused (HTTP %d): %s' % (r.status_code, r.text[:300]))
    r = requests.post(API + pkg + '/edits/' + edit + ':commit', headers=h, timeout=60)
    if r.status_code != 200:
        sys.exit('Google Play: commit refused (HTTP %d): %s' % (r.status_code, r.text[:300]))
    print('Google Play: version %s uploaded to the %s track as a draft' % (code, track))


if __name__ == '__main__':
    main()
