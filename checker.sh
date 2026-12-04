#!/usr/bin/env bash

HOST="${1:-www.youtube.com}"
# Create a uniquely named temporary directory
TMP=$(mktemp -d "${TMPDIR:-/tmp}/p256-check.XXXXXX") || {
    echo "ERROR: Unable to create temporary directory." >&2
    exit 1
}

# Safely clean up only the files created by this script
cleanup() {
    if [[ -n "${TMP:-}" && -d "$TMP" && ! -L "$TMP" ]]; then
        find "$TMP" -mindepth 1 -maxdepth 1 \
            -type f -name 'cert*.pem' -delete

        # Remove the directory only if it is now empty
        rmdir -- "$TMP" 2>/dev/null || {
            echo "WARNING: Temporary directory not empty; left in place: $TMP" >&2
        }
    fi
}

trap cleanup EXIT

echo "Checking certificate chain: $HOST"

# Retrieve and split certificates
openssl s_client \
    -connect "$HOST:443" \
    -servername "$HOST" \
    -showcerts </dev/null 2>/dev/null |
awk -v dir="$TMP" '
/-----BEGIN CERTIFICATE-----/ {
    n++
    file=dir "/cert" n ".pem"
}
file { print > file }
/-----END CERTIFICATE-----/ {
    close(file)
    file=""
}
'

if [ ! -s "$TMP/cert1.pem" ]; then
    echo "ERROR: Certificate retrieval or extraction failed."
    exit 1
fi

UNSAFE=0
COUNT=0

for CERT in "$TMP"/cert*.pem; do

    # Validate certificate before inspecting it
    if ! openssl x509 -in "$CERT" -noout >/dev/null 2>&1; then
        echo "ERROR: Invalid certificate: $CERT"
        exit 1
    fi

    COUNT=$((COUNT + 1))

    SUBJECT=$(openssl x509 -in "$CERT" -noout -subject)
    ISSUER=$(openssl x509 -in "$CERT" -noout -issuer)
    CA=$(openssl x509 -in "$CERT" -noout -ext basicConstraints 2>/dev/null)
    KEY=$(openssl x509 -in "$CERT" -pubkey -noout |
          openssl pkey -pubin -text -noout 2>/dev/null)

    echo
    echo "Certificate $COUNT"
    echo "  $SUBJECT"
    echo "  $ISSUER"

    if ! echo "$CA" | grep -q "CA:TRUE"; then
        echo "  TYPE: Website / Leaf certificate"
        echo "  RESULT: Website cert excluded from CA-key policy check"
        continue
    fi

    if echo "$KEY" | grep -q "ASN1 OID: prime256v1"; then
        echo "  KEY: P-256"
        echo "  RESULT: WEAK"
        UNSAFE=1

    elif echo "$KEY" | grep -q "ASN1 OID: secp384r1"; then
        echo "  KEY: P-384"
        echo "  RESULT: STRONG"

    elif echo "$KEY" | grep -q "Public-Key:.*"; then
        if echo "$KEY" | grep -q "ASN1 OID:"; then
            echo "  KEY: Other EC curve"
            echo "  RESULT: REVIEW REQUIRED"
            [ "$UNSAFE" -ne 1 ] && UNSAFE=2
        else
            echo "  KEY: RSA or other algorithm"
            echo "  RESULT: STRONG (under this P-256 rule)"
        fi
    else
        echo "  RESULT: REVIEW REQUIRED"
        [ "$UNSAFE" -ne 1 ] && UNSAFE=2
    fi
done

echo

case "$UNSAFE" in
    1)
        echo "FINAL RESULT: $HOST WEAK"
        echo "Reason: P-256 CA public key detected."
        ;;
    2)
        echo "FINAL RESULT: $HOST REVIEW REQUIRED"
        ;;
    0)
        echo "FINAL RESULT: $HOST STRONG (supplied CA certificates)"
        ;;
esac

echo
echo "Certificates received: $COUNT"
echo "NOTE: This checks supplied CA certificates, not the complete Chrome trust path."
echo

