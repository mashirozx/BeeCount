"""Fail closed on the final signed APK, not the source manifest or Gradle settings."""
import argparse
import hashlib
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile


def require(condition, reason):
    if not condition:
        raise SystemExit(reason)


def verify(apk, version, code, fingerprint):
    require(re.fullmatch('[0-9a-f]{64}', fingerprint), 'Missing or invalid certificate fingerprint')
    cert = subprocess.check_output(['apksigner', 'verify', '--print-certs', apk], text=True)
    signers = re.findall(r'^Signer #\d+ certificate SHA-256 digest: (\w+)$', cert, re.M)
    require(signers == [fingerprint], 'Unexpected APK signer')
    package = 'eu.mashiro.beecount'
    badging = subprocess.check_output(['aapt', 'dump', 'badging', apk], text=True)
    require(f"package: name='{package}' versionCode='{code}' versionName='{version}'" in badging,
            'Wrong package name or version')
    with ZipFile(apk) as archive:
        abis = {name.split('/')[1] for name in archive.namelist() if name.startswith('lib/') and name.endswith('.so')}
        require(abis == {'arm64-v8a'}, 'Expected only ARM64 libraries')
    xml = subprocess.check_output(['aapt', 'dump', 'xmltree', apk, 'AndroidManifest.xml'], text=True)
    providers = re.findall(r'^\s*E: provider\b', xml, re.M)
    attrs = re.findall(r'android:authorities\([^)]*\)="([^"]+)"', xml)
    authorities = [a for attr in attrs for a in attr.split(';')]
    require(len(attrs) == len(providers) and package + '.fileprovider' in authorities and
            all(a.startswith(package + '.') for a in authorities) and 'android:sharedUserId' not in xml,
            'Unexpected provider authority or shared UID')
    require('android.permission.REQUEST_INSTALL_PACKAGES' in xml, 'Missing in-app installer permission')
    print(f'{package} {version} ({code}), ARM64, {len(authorities)} authorities; signature verified')
    return hashlib.sha256(apk.read_bytes()).hexdigest()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('apk', type=Path)
    parser.add_argument('version')
    parser.add_argument('code', type=int)
    parser.add_argument('certificate')
    args = parser.parse_args()
    digest = verify(args.apk, args.version, args.code, args.certificate)
    args.apk.with_suffix('.apk.sha256').write_text(f'{digest}  {args.apk.name}\n')
