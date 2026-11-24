# flyline (bash builtin, shipped as a shared object by the nix-maid bundle that
# NixOS links into the per-user profile). `enable -f` needs the shared object,
# not the `flyline` command; the builtin itself refuses to load when the shell
# is not interactive.
[[ $- == *i* ]] || return 0

__flyline_so="/etc/profiles/per-user/${USER}/lib/libflyline.so"
if [[ -e $__flyline_so ]] && enable -f "$__flyline_so" flyline 2>/dev/null; then
  flyline mouse --mode disabled
fi
unset __flyline_so
