#!/usr/bin/env bash
# One-time setup: generates the android/ and ios/ folders with `flutter create`, then applies the
# permissions and settings this app needs. Safe to run again (it never overwrites lib/, test/ or pubspec.yaml).
set -euo pipefail
cd "$(dirname "$0")/.."

command -v flutter >/dev/null || { echo "Flutter SDK not found. Install it from https://docs.flutter.dev/get-started/install"; exit 1; }
command -v python3 >/dev/null || { echo "python3 is needed for this script (it edits the Android/iOS config files)."; exit 1; }

# 1. platform folders. Application ID / bundle ID = $APP_ORG.staff
#    Set your own reverse-domain ID BEFORE the first store upload, e.g.  APP_ORG=com.yourcompany ./tool/bootstrap.sh
APP_ORG="${APP_ORG:-com.staffapp}"
if [ ! -d android ] || [ ! -d ios ]; then
  tmp="$(mktemp -d)"
  cp -r lib test pubspec.yaml analysis_options.yaml "$tmp"/
  flutter create --org "$APP_ORG" --project-name staff --platforms android,ios --description "Staff" .
  rm -rf lib test && cp -r "$tmp"/lib "$tmp"/test . && cp "$tmp"/pubspec.yaml "$tmp"/analysis_options.yaml .
  rm -rf "$tmp"
fi
rm -f test/widget_test.dart

# 2. Android
python3 - <<'PY'
import glob, re, os

# permissions + app name
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p, encoding='utf-8').read()
perms = ['android.permission.INTERNET', 'android.permission.ACCESS_FINE_LOCATION',
         'android.permission.ACCESS_COARSE_LOCATION', 'android.permission.USE_BIOMETRIC']
add = ''.join('    <uses-permission android:name="%s"/>\n' % x for x in perms if x not in s)
if add:
    s = s.replace('<application', add + '    <application', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="Staff"', s, count=1)
# phone-only portrait app; keep the sign-in token out of cloud/device backups
s = s.replace('<activity', '<activity android:screenOrientation="portrait"', 1) if 'screenOrientation' not in s else s
s = re.sub(r'(<application\b)', r'\1 android:allowBackup="false" android:fullBackupContent="false"', s, count=1) if 'allowBackup' not in s else re.sub(r'android:allowBackup="[^"]*"', 'android:allowBackup="false"', s)
open(p, 'w', encoding='utf-8').write(s)

# local_auth needs a FragmentActivity
for f in glob.glob('android/app/src/main/**/MainActivity.kt', recursive=True):
    pkg = re.search(r'^package\s+[\w.]+', open(f, encoding='utf-8').read(), re.M).group(0)
    open(f, 'w', encoding='utf-8').write(
        pkg + '\n\nimport io.flutter.embedding.android.FlutterFragmentActivity\n\nclass MainActivity : FlutterFragmentActivity()\n')

# local_auth's prompt needs an AppCompat theme
for f in glob.glob('android/app/src/main/res/values*/styles.xml'):
    t = open(f, encoding='utf-8').read()
    n = (t.replace('@android:style/Theme.Light.NoTitleBar', 'Theme.AppCompat.Light.NoActionBar')
          .replace('@android:style/Theme.Black.NoTitleBar', 'Theme.AppCompat.NoActionBar'))
    if n != t:
        open(f, 'w', encoding='utf-8').write(n)

# debug builds may talk to a plain-http development server (release builds stay https-only)
os.makedirs('android/app/src/debug', exist_ok=True)
open('android/app/src/debug/AndroidManifest.xml', 'w', encoding='utf-8').write(
    '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <uses-permission android:name="android.permission.INTERNET"/>\n'
    '    <application android:usesCleartextTraffic="true"/>\n'
    '</manifest>\n')

# 3. iOS usage descriptions (the text people see in the permission prompts)
import plistlib
p = 'ios/Runner/Info.plist'
d = plistlib.load(open(p, 'rb'))
d.update({
    'CFBundleDisplayName': 'Staff',
    'ITSAppUsesNonExemptEncryption': False,
    'UISupportedInterfaceOrientations': ['UIInterfaceOrientationPortrait'],
    'UISupportedInterfaceOrientations~ipad': ['UIInterfaceOrientationPortrait'],
    'NSLocationWhenInUseUsageDescription': 'Your location is saved with each punch in and punch out so the office can verify where you work.',
    'NSCameraUsageDescription': 'Take a photo of a medical certificate or a document to send to the office.',
    'NSPhotoLibraryUsageDescription': 'Choose a photo of a medical certificate or a document to send to the office.',
    'NSFaceIDUsageDescription': 'Use Face ID to unlock the app.',
})
plistlib.dump(d, open(p, 'wb'))
PY

# 4. packages, icons, splash
flutter pub get
dart run flutter_launcher_icons
dart run flutter_native_splash:create

cat <<'MSG'

Done. Next:
  flutter analyze && flutter test
  flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000        # Android emulator
  flutter run --dart-define=API_BASE_URL=http://localhost:3000        # iOS simulator
  # web build (GitHub Pages)
  flutter build web --release --base-href "/staff-app/"
  # production build
  flutter build appbundle --release --dart-define=API_BASE_URL=https://your-server.example
MSG
