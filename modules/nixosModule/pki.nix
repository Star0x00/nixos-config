# certs/root.crt is Caddy's local CA (public key only). A rebuilt Caddy data
# dir generates a new root, so re-copy the file after such a rebuild.
{ ... }:

{
  security.pki.certificateFiles = [ ../../certs/root.crt ];
}
