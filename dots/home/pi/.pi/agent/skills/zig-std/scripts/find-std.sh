#!/usr/bin/env bash
# Print or search the std source that belongs to the installed Zig compiler.
set -euo pipefail

usage() {
  echo "usage: find-std.sh --dir | <query> [module]" >&2
  exit 2
}

[ $# -ge 1 ] || usage

zig_bin="${ZIG:-zig}"
if ! command -v "$zig_bin" >/dev/null 2>&1; then
  echo "zig not found; install zig or set ZIG to its path" >&2
  exit 1
fi

env_out="$("$zig_bin" env)"

field() {
  printf '%s\n' "$env_out" |
    sed -n -E "s/.*\"?$1\"?[[:space:]]*[:=][[:space:]]*\"([^\"]+)\".*/\1/p" |
    head -n 1
}

std_dir="$(field std_dir)"
if [ -z "$std_dir" ]; then
  lib_dir="$(field lib_dir)"
  if [ -n "$lib_dir" ]; then
    std_dir="$lib_dir/std"
  fi
fi

if [ -z "$std_dir" ] || [ ! -d "$std_dir" ]; then
  echo "could not locate Zig std directory from '$zig_bin env'" >&2
  exit 1
fi

if [ "$1" = "--dir" ]; then
  printf '%s\n' "$std_dir"
  exit 0
fi

query="$1"
module="${2:-}"

if [ -n "$module" ]; then
  path="$std_dir/$module"
  [ -e "$path" ] || path="$std_dir/$module.zig"
  if [ ! -e "$path" ]; then
    echo "module not found under $std_dir: $module" >&2
    exit 1
  fi
  target=("$path")
else
  target=("$std_dir")
fi

escaped="$(printf '%s' "$query" | sed 's/[][\.^$*+?(){}|\\]/\\&/g')"
matches="$(rg -n --glob '*.zig' -B 10 \
  -e "^[[:space:]]*pub (fn|const|struct|enum|union|type|var) .*${escaped}" \
  -- "${target[@]}" | head -n 300 || true)"

if [ -z "$matches" ]; then
  echo "no public declarations matched: $query" >&2
  exit 1
fi

printf '%s\n' "$matches"
