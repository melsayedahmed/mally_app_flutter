"""After an iPhone build is uploaded: wait until App Store Connect has processed it, give it to the
TestFlight group whose public link people install from, and send it to Beta App Review (Apple reviews
the first build of each version; later builds of an approved version usually go out at once).

Prints the group's public TestFlight link on the last line (empty if the group has none).

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH (the .p8), BUNDLE_ID, BUILD_NAME (1.0.0),
BUILD_NUMBER (the run number), TESTFLIGHT_GROUP (the external group's name), WHAT_TO_TEST.
Only the standard library and the openssl command (both on GitHub's runners)."""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = 'https://api.appstoreconnect.apple.com/v1'


def b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b'=').decode()


def der_to_raw(der: bytes) -> bytes:
    """openssl's ECDSA signature (DER: SEQUENCE { r INTEGER, s INTEGER }) as JWT wants it: r || s, 32 bytes each."""
    assert der[0] == 0x30
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    out = b''
    for _ in range(2):
        assert der[i] == 0x02
        n = der[i + 1]
        out += der[i + 2:i + 2 + n].lstrip(b'\x00').rjust(32, b'\x00')
        i += 2 + n
    return out


def token() -> str:
    now = int(time.time())
    head = b64(json.dumps({'alg': 'ES256', 'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'}).encode())
    body = b64(json.dumps({'iss': os.environ['ASC_ISSUER_ID'], 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'}).encode())
    signed = f'{head}.{body}'.encode()
    der = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', os.environ['ASC_KEY_PATH']], input=signed, capture_output=True, check=True).stdout
    return f'{head}.{body}.{b64(der_to_raw(der))}'


def call(method: str, path: str, query: dict | None = None, data: dict | None = None):
    url = API + path + ('?' + urllib.parse.urlencode(query) if query else '')
    req = urllib.request.Request(url, method=method, data=None if data is None else json.dumps(data).encode())
    req.add_header('Authorization', 'Bearer ' + token())
    req.add_header('Content-Type', 'application/json')
    try:
        with urllib.request.urlopen(req, timeout=60) as res:
            raw = res.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors='replace')
        raise RuntimeError(f'{method} {path}: {e.code} {detail[:600]}') from None


def log(msg: str):
    print(msg, file=sys.stderr, flush=True)


def main():
    bundle = os.environ['BUNDLE_ID']
    name, number = os.environ['BUILD_NAME'], os.environ['BUILD_NUMBER']
    group_name = os.environ.get('TESTFLIGHT_GROUP') or 'Public'

    apps = call('GET', '/apps', {'filter[bundleId]': bundle})['data']
    if not apps:
        raise SystemExit(f'::error::No app with bundle id {bundle} in App Store Connect (create it once: My Apps → +).')
    app = apps[0]['id']

    # Processing usually takes 5–20 minutes.
    build = None
    deadline = time.time() + 60 * 60
    while time.time() < deadline:
        found = call('GET', '/builds', {'filter[app]': app, 'filter[version]': number, 'filter[preReleaseVersion.version]': name, 'limit': 1})['data']
        state = found[0]['attributes'].get('processingState') if found else 'not there yet'
        log(f'build {name} ({number}): {state}')
        if found and state == 'VALID':
            build = found[0]['id']
            break
        if found and state in ('FAILED', 'INVALID'):
            raise SystemExit(f'::error::App Store Connect could not process build {number}: {state}')
        time.sleep(60)
    if build is None:
        raise SystemExit('::error::The build was not processed within an hour.')

    what = (os.environ.get('WHAT_TO_TEST') or '').strip()[:3900]
    if what:
        try:
            locs = call('GET', f'/builds/{build}/betaBuildLocalizations')['data']
            if locs:
                call('PATCH', f'/betaBuildLocalizations/{locs[0]["id"]}', data={'data': {'type': 'betaBuildLocalizations', 'id': locs[0]['id'], 'attributes': {'whatsNew': what}}})
            else:
                call('POST', '/betaBuildLocalizations', data={'data': {'type': 'betaBuildLocalizations', 'attributes': {'locale': 'en-US', 'whatsNew': what}, 'relationships': {'build': {'data': {'type': 'builds', 'id': build}}}}})
        except RuntimeError as e:
            log(f'what to test not set: {e}')

    groups = call('GET', '/betaGroups', {'filter[app]': app, 'filter[name]': group_name})['data']
    if not groups:
        raise SystemExit(f'::error::No TestFlight group named "{group_name}" (App Store Connect → the app → TestFlight → External Testing → +).')
    group = groups[0]
    call('POST', f'/betaGroups/{group["id"]}/relationships/builds', data={'data': [{'type': 'builds', 'id': build}]})
    log(f'build given to "{group_name}"')

    if not group['attributes'].get('isInternalGroup'):
        try:
            call('POST', '/betaAppReviewSubmissions', data={'data': {'type': 'betaAppReviewSubmissions', 'relationships': {'build': {'data': {'type': 'builds', 'id': build}}}}})
            log('sent to Beta App Review')
        except RuntimeError as e:
            log(f'Beta App Review: {e}')  # Already submitted, or approved with its version.

    link = group['attributes'].get('publicLink') if group['attributes'].get('publicLinkEnabled') else None
    print(link or '')


if __name__ == '__main__':
    main()
