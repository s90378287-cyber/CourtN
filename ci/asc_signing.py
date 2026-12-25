#!/usr/bin/env python3
"""TestFlight 업로드 대체 서명 (CI 전용, .github/workflows/testflight.yml).

Xcode 자동 서명(클라우드 서명)이 서명 없는 아카이브의 내보내기를 거절할 때만 쓴다.
App Store Connect API 로 임시 배포 인증서(IOS_DISTRIBUTION)와 App Store 프로파일(IOS_APP_STORE)을
만들고, 업로드가 끝나면 둘 다 지운다. App Store · TestFlight 에 이미 올라간 빌드는 Apple 이 다시 서명하므로
인증서를 지워도 영향이 없다.

  create  --out DIR   인증서 · 키 · p12 · 프로파일을 DIR 에 만들고 state.json 에 ID 를 적는다
  cleanup --out DIR   state.json 의 프로파일 · 인증서를 지운다 (없으면 아무것도 안 함)

API 키는 환경 변수로만 받는다: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH(.p8 경로).
p12 비밀번호는 환경 변수 P12_PASSWORD. 비밀 값은 출력하지 않는다.
필요 패키지: cryptography
"""

import argparse
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, rsa
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

API = "https://api.appstoreconnect.apple.com/v1"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token() -> str:
    key_id = os.environ["ASC_KEY_ID"]
    issuer = os.environ["ASC_ISSUER_ID"]
    with open(os.environ["ASC_KEY_PATH"], "rb") as f:
        key = serialization.load_pem_private_key(f.read(), password=None)
    now = int(time.time())
    header = b64url(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}).encode())
    payload = b64url(json.dumps({"iss": issuer, "iat": now, "exp": now + 15 * 60, "aud": "appstoreconnect-v1"}).encode())
    signing_input = f"{header}.{payload}".encode()
    der = key.sign(signing_input, ec.ECDSA(hashes.SHA256()))
    r, s = decode_dss_signature(der)
    return f"{header}.{payload}.{b64url(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"


def call(method: str, path: str, body=None):
    request = urllib.request.Request(
        API + path,
        method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        raw = error.read()
        try:
            return error.code, json.loads(raw)
        except ValueError:
            return error.code, {"errors": [{"detail": raw.decode(errors="replace")[:500]}]}


def describe(result) -> str:
    return "; ".join(
        f"{e.get('code', '')}: {e.get('title', '')} {e.get('detail', '')}".strip()
        for e in result.get("errors", [])
    ) or json.dumps(result)[:500]


def save_state(out: str, state: dict) -> None:
    with open(os.path.join(out, "state.json"), "w") as f:
        json.dump(state, f)


def create(out: str, bundle_identifier: str, name: str) -> None:
    os.makedirs(out, exist_ok=True)
    state: dict = {}
    save_state(out, state)

    # 1) 번들 ID 리소스
    status, result = call("GET", "/bundleIds?" + urllib.parse.urlencode({
        "filter[identifier]": bundle_identifier, "limit": "200",
    }))
    if status != 200:
        sys.exit(f"bundleIds 조회 실패 ({status}): {describe(result)}")
    matches = [b for b in result.get("data", []) if b["attributes"]["identifier"] == bundle_identifier]
    if not matches:
        sys.exit(f"App ID {bundle_identifier} 를 찾지 못했어요")
    bundle_id = matches[0]["id"]

    # 2) 키 · CSR → 배포 인증서
    private_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = (
        x509.CertificateSigningRequestBuilder()
        .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, name)]))
        .sign(private_key, hashes.SHA256())
    )
    csr_pem = csr.public_bytes(serialization.Encoding.PEM).decode()
    certificate = None
    for certificate_type in ("IOS_DISTRIBUTION", "DISTRIBUTION"):
        status, result = call("POST", "/certificates", {"data": {
            "type": "certificates",
            "attributes": {"certificateType": certificate_type, "csrContent": csr_pem},
        }})
        if status == 201:
            certificate = result["data"]
            print(f"certificate created: {certificate_type} {certificate['id']}")
            break
        print(f"certificate {certificate_type} 실패 ({status}): {describe(result)}")
    if certificate is None:
        sys.exit("배포 인증서를 만들지 못했어요 (팀의 배포 인증서 개수 한도일 수 있어요: Certificates 에서 안 쓰는 것을 정리)")
    state["certificate_id"] = certificate["id"]
    save_state(out, state)

    cert = x509.load_der_x509_certificate(base64.b64decode(certificate["attributes"]["certificateContent"]))
    # ExportOptions 의 signingCertificate 에 SHA-1 을 넣어 이 인증서만 정확히 고르게 한다
    state["certificate_sha1"] = cert.fingerprint(hashes.SHA1()).hex().upper()
    save_state(out, state)
    p12 = pkcs12.serialize_key_and_certificates(
        name.encode(), private_key, cert, None,
        # macOS security import 가 읽는 예전 방식(3DES · SHA1)으로 묶는다
        serialization.PrivateFormat.PKCS12.encryption_builder()
        .kdf_rounds(50000)
        .key_cert_algorithm(pkcs12.PBES.PBESv1SHA1And3KeyTripleDESCBC)
        .hmac_hash(hashes.SHA1())
        .build(os.environ["P12_PASSWORD"].encode()),
    )
    with open(os.path.join(out, "distribution.p12"), "wb") as f:
        f.write(p12)
    os.chmod(os.path.join(out, "distribution.p12"), 0o600)

    # 3) App Store 프로파일
    status, result = call("POST", "/profiles", {"data": {
        "type": "profiles",
        "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
        "relationships": {
            "bundleId": {"data": {"type": "bundleIds", "id": bundle_id}},
            "certificates": {"data": [{"type": "certificates", "id": certificate["id"]}]},
        },
    }})
    if status != 201:
        sys.exit(f"프로파일을 만들지 못했어요 ({status}): {describe(result)}")
    profile = result["data"]
    state["profile_id"] = profile["id"]
    state["profile_name"] = profile["attributes"]["name"]
    state["profile_uuid"] = profile["attributes"].get("uuid", "")
    save_state(out, state)
    with open(os.path.join(out, "profile.mobileprovision"), "wb") as f:
        f.write(base64.b64decode(profile["attributes"]["profileContent"]))
    print(f"profile created: {profile['id']} ({state['profile_name']})")


def cleanup(out: str) -> None:
    path = os.path.join(out, "state.json")
    if not os.path.exists(path):
        print("nothing to clean up")
        return
    with open(path) as f:
        state = json.load(f)
    failed = False
    for kind, key in (("profiles", "profile_id"), ("certificates", "certificate_id")):
        if not state.get(key):
            continue
        status, result = call("DELETE", f"/{kind}/{state[key]}")
        if status in (200, 204, 404):
            print(f"deleted {kind} {state[key]}")
        else:
            failed = True
            print(f"::warning::{kind} {state[key]} 를 지우지 못했어요 ({status}): {describe(result)}")
    if failed:
        sys.exit(1)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["create", "cleanup"])
    parser.add_argument("--out", required=True)
    parser.add_argument("--bundle-id", default="com.hanwool.courtn")
    parser.add_argument("--name", default="CourtN CI")
    args = parser.parse_args()
    if args.command == "create":
        create(args.out, args.bundle_id, args.name)
    else:
        cleanup(args.out)


if __name__ == "__main__":
    main()
