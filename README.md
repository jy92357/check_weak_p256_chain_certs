# check_weak_p256_chain_certs

This tool is informational only for screening and educational purposes only to address Chrome's announcement that after 3/15/2027 they will not trust websites certificate chains that includes a CA certificate with an ECDSA P-256 public key. No warranties implied or expressed. Usage is 100% your responsibility. 

Remember to `chmod u+x checker.sh` so it's executable. Runs on any Linux that has openssl (should be preinstalled with Ubuntu). Defaults to checking youtube.com if you don't pass a domain to script. Reference: https://blog.google/security/keeping-https-connections-safe-in-chrome

Why can't I just run openssl myself like this `openssl s_client -connect gmail.com:443 -servername gmail.com`?
Because that only identifies a 256-bit key was used. In order to positively identify a P-256 elliptic curve is used, you must inspect and verify the **ASN1 OID** field contains **prime256v1**.

## Sample Usage:
```
me@somePC:~/code/check_weak_p256_chain_certs$ ./checker.sh gmail.com
Checking certificate chain: gmail.com

Certificate 1
  subject=CN = gmail.com
  issuer=C = US, O = Google Trust Services, CN = WE2
  TYPE: Website / Leaf certificate
  RESULT: Website cert excluded from CA-key policy check

Certificate 2
  subject=C = US, O = Google Trust Services, CN = WE2
  issuer=C = US, O = Google Trust Services LLC, CN = GTS Root R4
  KEY: P-256
  RESULT: WEAK

Certificate 3
  subject=C = US, O = Google Trust Services LLC, CN = GTS Root R4
  issuer=C = BE, O = GlobalSign nv-sa, OU = Root CA, CN = GlobalSign Root CA
  KEY: P-384
  RESULT: STRONG

FINAL RESULT: gmail.com WEAK
Reason: P-256 CA public key detected.

Certificates received: 3
NOTE: This checks supplied CA certificates, not the complete Chrome trust path.
```
