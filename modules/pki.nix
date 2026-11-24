# Trust the LAN-only home server's Caddy local CA, so curl/git and other
# OpenSSL/GnuTLS programs accept the leaf certificates Caddy issues for it.
#
# certs/root.crt is Caddy's "Local Authority - 2026 ECC Root" (self-signed,
# CA:TRUE pathlen:1, notAfter 2036-09). Caddy keeps that CA's private key in its
# data directory: if the directory is wiped or rebuilt, a NEW root is generated
# and this file has to be re-copied (`rebuild` afterwards).
#
# Public key only, so it lives in the repo rather than in a secret store.
{ ... }:

{
  security.pki.certificateFiles = [ ../certs/root.crt ];
}
