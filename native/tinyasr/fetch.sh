# Sourced by build.sh and build_desktop.sh: leaves the patched engine in $1.
fetch_engine() {
  local commit=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
  git init -q "$1"
  # Without the models (over 1 GB): the app downloads the one it needs.
  git -C "$1" fetch -q --depth 1 --filter=blob:none https://github.com/dkaraush/tinyasr "$commit"
  git -C "$1" sparse-checkout set --no-cone '/*' '!/models' '!/web'
  git -C "$1" -c core.autocrlf=false checkout -q FETCH_HEAD
  git -C "$1" -c core.autocrlf=false apply --ignore-whitespace "$here/notelink-alternatives.patch"
}
