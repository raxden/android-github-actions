#!/usr/bin/env python3
# Exchanges the Firebase service account credentials for an OAuth2 access token (FCM scope)
# and writes access_token to GITHUB_OUTPUT.
#
# Needs pyjwt, cryptography and requests (installed by generate_token.sh). Run it without -I:
# the packages are installed in the user site, which isolated mode ignores.
#
# Env:
#   SERVICE_FIREBASE_CREDENTIALS  base64-encoded service account JSON
#   GITHUB_OUTPUT                 (set by the runner)
import base64
import json
import os
import time

import jwt
import requests

encoded_credentials = os.environ["SERVICE_FIREBASE_CREDENTIALS"]

try:
    decoded = base64.b64decode(encoded_credentials + "==")
    service_account = json.loads(decoded.decode("utf-8"))
except ValueError:
    print("::error::service_credentials is not valid base64-encoded JSON")
    raise SystemExit(1)

now = int(time.time())

claims = {
    "iss": service_account["client_email"],
    "sub": service_account["client_email"],
    "scope": "https://www.googleapis.com/auth/firebase.messaging",
    "aud": "https://oauth2.googleapis.com/token",
    "iat": now,
    "exp": now + 3600,
}

assertion = jwt.encode(
    claims,
    service_account["private_key"],
    algorithm="RS256",
)

response = requests.post(
    "https://oauth2.googleapis.com/token",
    data={
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "assertion": assertion,
    },
    timeout=30,
)

response.raise_for_status()

with open(os.environ["GITHUB_OUTPUT"], "a") as output:
    output.write(f"access_token={response.json()['access_token']}\n")

print("FCM access token generated successfully")
