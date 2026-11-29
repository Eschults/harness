# shellcheck shell=bash
# Shared by the bin/check-* functional round-trip scripts. Meant to be
# sourced, not run directly.

fail() {
  echo "✗ $1" >&2
  exit 1
}

# Shadows open/xdg-open with no-ops in $1, so an upgrade under test never opens a browser tab or eats its prompt's "y".
stub_url_openers() {
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\ntrue\n' > "$1/open"
  cp "$1/open" "$1/xdg-open"
  chmod +x "$1/open" "$1/xdg-open"
  export PATH="$1:$PATH"
}

# Makes a hardcoded fallback URL fail fast instead of reaching the real network.
poison_network() {
  export http_proxy="http://127.0.0.1:1"
  export https_proxy="http://127.0.0.1:1"
}

# Symlinks each of $2.. into $1, resolved to its LAST match on $PATH rather
# than its first. A delegating wrapper — such as a hosted session's rm
# stand-in, which guards against stray deletes by running "the next rm on
# PATH" — sits ahead of the real binary on PATH and works only while that
# next copy is still reachable; once it is the only copy left, on a PATH
# stripped down to $1, it has nothing left to delegate to. Taking the last
# match instead of the first skips every such wrapper and symlinks the
# binary that still works alone.
link_real_bins() {
  local dir=$1 cmd d hit
  shift
  mkdir -p "$dir"
  local -a path_dirs
  IFS=: read -ra path_dirs <<< "$PATH"
  for cmd in "$@"; do
    hit=
    for d in "${path_dirs[@]}"; do
      [ -x "$d/$cmd" ] && [ ! -d "$d/$cmd" ] && hit="$d/$cmd"
    done
    [ -n "$hit" ] || continue
    ln -sf "$hit" "$dir/$cmd"
  done
}
