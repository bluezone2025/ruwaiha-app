#!/usr/bin/env python3
"""Adds what the Ruwaiha app needs to the android/ and ios/ folders that `flutter create` made.
Safe to run more than once."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# App name under the icon and the app id (bundle id / package name). Defaults are Ruwaiha's; for a test or
# another client run setup like:  APP_NAME="BZ Store" APP_BUNDLE_ID=com.bluezone.storetest bash tool/setup.sh
NAME = os.environ.get('APP_NAME', '').strip() or 'رويحه'
BUNDLE = os.environ.get('APP_BUNDLE_ID', '').strip()


def read(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


def write(p, s):
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


def android_manifest():
    p = os.path.join(ROOT, 'android/app/src/main/AndroidManifest.xml')
    s = read(p)
    if 'android.permission.INTERNET' not in s:
        s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="%s"' % NAME, s, count=1)
    write(p, s)
    print('android manifest: ok')


SIGN_KTS = '''
// Release signing: Codemagic variables first, then android/key.properties (see BUILD.md)
val keyProps: Map<String, String> = rootProject.file("key.properties").let { f ->
    if (f.exists()) f.readLines().filter { it.contains("=") && !it.trimStart().startsWith("#") }
        .associate { it.substringBefore("=").trim() to it.substringAfter("=").trim() }
    else emptyMap()
}
val releaseStore: String? = System.getenv("CM_KEYSTORE_PATH") ?: keyProps["storeFile"]
'''

SIGN_KTS_BLOCK = '''    signingConfigs {
        create("release") {
            if (releaseStore != null) {
                storeFile = file(releaseStore!!)
                storePassword = System.getenv("CM_KEYSTORE_PASSWORD") ?: keyProps["storePassword"]
                keyAlias = System.getenv("CM_KEY_ALIAS") ?: keyProps["keyAlias"]
                keyPassword = System.getenv("CM_KEY_PASSWORD") ?: keyProps["keyPassword"]
            }
        }
    }

'''

SIGN_GROOVY = '''
// Release signing: Codemagic variables first, then android/key.properties (see BUILD.md)
def keyProps = new Properties()
def keyPropsFile = rootProject.file('key.properties')
if (keyPropsFile.exists()) { keyPropsFile.withInputStream { keyProps.load(it) } }
def releaseStore = System.getenv('CM_KEYSTORE_PATH') ?: keyProps.getProperty('storeFile')
'''

SIGN_GROOVY_BLOCK = '''    signingConfigs {
        release {
            if (releaseStore != null) {
                storeFile file(releaseStore)
                storePassword System.getenv('CM_KEYSTORE_PASSWORD') ?: keyProps.getProperty('storePassword')
                keyAlias System.getenv('CM_KEY_ALIAS') ?: keyProps.getProperty('keyAlias')
                keyPassword System.getenv('CM_KEY_PASSWORD') ?: keyProps.getProperty('keyPassword')
            }
        }
    }

'''


def android_gradle():
    kts = os.path.join(ROOT, 'android/app/build.gradle.kts')
    groovy = os.path.join(ROOT, 'android/app/build.gradle')
    if os.path.exists(kts):
        s = read(kts)
        if 'releaseStore' not in s:
            s = s.replace('android {', SIGN_KTS + '\nandroid {\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n', 1)
            s = s.replace('    buildTypes {', SIGN_KTS_BLOCK + '    buildTypes {', 1)
            s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                          'signingConfig = if (releaseStore != null) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', 1)
        write(kts, s)
        print('android signing (kts): ok')
    elif os.path.exists(groovy):
        s = read(groovy)
        if 'releaseStore' not in s:
            s = s.replace('android {', SIGN_GROOVY + '\nandroid {\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n', 1)
            s = s.replace('    buildTypes {', SIGN_GROOVY_BLOCK + '    buildTypes {', 1)
            s = s.replace('signingConfig signingConfigs.debug', 'signingConfig releaseStore != null ? signingConfigs.release : signingConfigs.debug', 1)
        write(groovy, s)
        print('android signing (groovy): ok')
    else:
        print('android gradle file not found', file=sys.stderr)


def ios_plist():
    p = os.path.join(ROOT, 'ios/Runner/Info.plist')
    s = read(p)

    def set_key(s, key, value_xml):
        pat = re.compile(r'<key>%s</key>\s*<[^>]+>[^<]*</[^>]+>|<key>%s</key>\s*<array>.*?</array>' % (key, key), re.S)
        if pat.search(s):
            return pat.sub('<key>%s</key>\n\t%s' % (key, value_xml), s, count=1)
        return s.replace('<dict>', '<dict>\n\t<key>%s</key>\n\t%s' % (key, value_xml), 1)

    s = set_key(s, 'CFBundleDisplayName', '<string>%s</string>' % NAME)
    s = set_key(s, 'CFBundleDevelopmentRegion', '<string>ar</string>')
    s = set_key(s, 'CFBundleLocalizations', '<array>\n\t\t<string>ar</string>\n\t\t<string>en</string>\n\t</array>')
    s = set_key(s, 'ITSAppUsesNonExemptEncryption', '<false/>')
    s = set_key(s, 'LSApplicationQueriesSchemes', '<array>\n\t\t<string>https</string>\n\t\t<string>mailto</string>\n\t\t<string>whatsapp</string>\n\t</array>')
    write(p, s)
    print('ios Info.plist: ok')


def app_id():
    """Puts APP_BUNDLE_ID (when given) into the iOS project and as the Android applicationId."""
    if not BUNDLE:
        print('app id: default (com.ruwaihakw.ruwaiha)')
        return
    if not re.match(r'^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9_]*)+$', BUNDLE):
        print('APP_BUNDLE_ID is not valid (example: com.bluezone.storetest)', file=sys.stderr)
        sys.exit(1)
    pbx = os.path.join(ROOT, 'ios/Runner.xcodeproj/project.pbxproj')
    if os.path.exists(pbx):
        s = read(pbx)
        s = re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]+;',
                   lambda m: 'PRODUCT_BUNDLE_IDENTIFIER = %s;' % (BUNDLE + '.RunnerTests' if 'RunnerTests' in m.group(0) else BUNDLE), s)
        write(pbx, s)
    for g in ['android/app/build.gradle.kts', 'android/app/build.gradle']:
        gp = os.path.join(ROOT, g)
        if os.path.exists(gp):
            s = read(gp)
            s = re.sub(r'applicationId\s*=\s*"[^"]*"', 'applicationId = "%s"' % BUNDLE, s)
            s = re.sub(r'applicationId\s+"[^"]*"', 'applicationId "%s"' % BUNDLE, s)
            write(gp, s)
    print('app id: ' + BUNDLE)


def android_firebase():
    """With android/app/google-services.json (client apps with Firebase): the Google services and
    Crashlytics Gradle plugins. Without the file nothing changes."""
    if not os.path.exists(os.path.join(ROOT, 'android/app/google-services.json')):
        print('android firebase: not used')
        return
    st = os.path.join(ROOT, 'android/settings.gradle.kts')
    app = os.path.join(ROOT, 'android/app/build.gradle.kts')
    if not (os.path.exists(st) and os.path.exists(app)):
        print('android firebase: kts gradle files not found', file=sys.stderr)
        sys.exit(1)
    s = read(st)
    if 'com.google.gms.google-services' not in s:
        s = re.sub(r'(plugins\s*\{)', '\\1\n    id("com.google.gms.google-services") version "4.4.2" apply false\n'
                   '    id("com.google.firebase.crashlytics") version "3.0.2" apply false', s, count=1)
        write(st, s)
    s = read(app)
    if 'com.google.gms.google-services' not in s:
        s = re.sub(r'(plugins\s*\{)', '\\1\n    id("com.google.gms.google-services")\n    id("com.google.firebase.crashlytics")', s, count=1)
        # Dart stack traces need no mapping file; do not upload one at build time
        s += ('\ntasks.matching { it.name.startsWith("uploadCrashlyticsMappingFile") }.configureEach { enabled = false }\n')
        write(app, s)
    print('android firebase: ok')


def ios_extra():
    """iOS deployment target (IOS_DEPLOYMENT_TARGET, default 15.0 as Firebase needs) and, with
    BZ_IOS_PUSH=1, the push notifications entitlement and background mode."""
    target = os.environ.get('IOS_DEPLOYMENT_TARGET', '').strip() or '15.0'
    if not re.match(r'^1[3-9]\.[0-9]$', target):
        print('IOS_DEPLOYMENT_TARGET is not valid (example: 15.0)', file=sys.stderr)
        sys.exit(1)
    pod = os.path.join(ROOT, 'ios/Podfile')
    if os.path.exists(pod):
        s = read(pod)
        s = re.sub(r"^#?\s*platform :ios, '[^']*'", "platform :ios, '%s'" % target, s, count=1, flags=re.M)
        write(pod, s)
    pbx = os.path.join(ROOT, 'ios/Runner.xcodeproj/project.pbxproj')
    if os.path.exists(pbx):
        s = read(pbx)
        s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = %s;' % target, s)
        if os.environ.get('BZ_IOS_PUSH') == '1':
            ent = os.path.join(ROOT, 'ios/Runner/Runner.entitlements')
            write(ent, '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" '
                  '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n'
                  '\t<key>aps-environment</key>\n\t<string>production</string>\n</dict>\n</plist>\n')
            if 'CODE_SIGN_ENTITLEMENTS' not in s:
                s = s.replace('INFOPLIST_FILE = Runner/Info.plist;',
                              'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;\n\t\t\t\tINFOPLIST_FILE = Runner/Info.plist;')
            pl = os.path.join(ROOT, 'ios/Runner/Info.plist')
            p = read(pl)
            if 'remote-notification' not in p:
                p = p.replace('<dict>', '<dict>\n\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>remote-notification</string>\n\t</array>', 1)
                write(pl, p)
            print('ios push: ok')
        write(pbx, s)
    print('ios target: ' + target)


if __name__ == '__main__':
    android_manifest()
    android_gradle()
    ios_plist()
    app_id()
    android_firebase()
    ios_extra()
