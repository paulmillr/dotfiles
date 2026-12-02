#!/bin/sh
set -eu

# Run from a checkout, this links that checkout into $HOME.
#
# Run on its own (downloaded, or piped into sh) as `sh install.sh <commit>`,
# it first clones the repository at exactly that commit. Git names every
# object by the hash of its content, so a full commit ID fixes every file of
# the clone no matter what the server sends. A branch name or an abbreviated
# ID would not, and is refused.

repo_url="${DOTFILES_REPO:-https://github.com/paulmillr/dotfiles.git}"

stage=''

die() {
  echo "$*" >&2
  echo 'Nothing was installed.' >&2
  exit 1
}

cleanup() {
  [ -z "$stage" ] || rm -rf "$stage"
}

secure_path_tree() {
  path="$1"

  [ -d "$path" ] || return 0

  find "$path" -exec chmod go-w {} +
}

# zshrc.zsh sources a file only if every directory from it up to $HOME is
# closed to group and world writes, and a umask of 002, the default on many
# Linux distributions, creates the ones above the checkout group-writable.
secure_parents() {
  home=$(CDPATH='' cd -- "$HOME" && pwd -P)
  dir=$(CDPATH='' cd -- "$1" && pwd -P)

  case "$dir" in
    "$home"/*) ;;
    *) return 0 ;;
  esac

  while [ "$dir" != "$home" ]; do
    dir="${dir%/*}"
    if [ -n "$(find "$dir" -prune \( -perm -020 -o -perm -002 \))" ]; then
      echo "Removing group/world write access from $dir"
      chmod go-w "$dir"
    fi
  done
}

is_checkout() {
  [ -r "$1/scripts/link.sh" ] && [ -d "$1/home" ]
}

# $1: where the checkout goes, $2: the full ID of the commit to put there.
fetch_checkout() {
  target="$1"
  commit=$(printf '%s' "$2" | tr 'A-F' 'a-f')

  case "$commit" in
    *[!0-9a-f]*) commit='' ;;
  esac
  [ "${#commit}" -eq 40 ] ||
    die 'Usage: sh install.sh <commit>, with the full 40-character ID of the commit to install.'

  if [ -e "$target" ] || [ -L "$target" ]; then
    die "$target exists but is not a dotfiles checkout; move it away and re-run."
  fi
  command -v git > /dev/null 2>&1 || die 'git is required.'

  # Stage next to the target and rename into place at the end, so a failed
  # run leaves nothing where a later run would look for a checkout.
  parent="${target%/*}"
  mkdir -p "$parent"
  stage=$(mktemp -d "$parent/.dotfiles-install.XXXXXX")

  echo "Cloning $repo_url"
  # --no-local: a clone from a local path would otherwise copy the object
  # files without hashing them.
  git clone --quiet --no-checkout --no-local "$repo_url" "$stage/repo"

  resolved=$(git -C "$stage/repo" rev-parse --verify --quiet "$commit^{commit}") || resolved=''
  [ "$resolved" = "$commit" ] || die "Commit $commit is not in $repo_url."

  git -C "$stage/repo" reset --quiet --hard "$commit"
  mv "$stage/repo" "$target"
  echo "Checked out commit $commit"
}

main() {
  umask 022
  trap cleanup 0
  trap 'exit 1' HUP INT TERM

  shell_name="${SHELL:-}"
  shell_name="${shell_name##*/}"
  [ "$shell_name" != "zsh" ] && echo "You might need to change default shell to zsh: \`chsh -s /bin/zsh\`"

  # $0 names this file only when it was run as a file; piped into sh, it is
  # the shell's own name.
  repo=''
  if [ -f "$0" ]; then
    script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)
    if is_checkout "$script_dir"; then
      repo="$script_dir"
    fi
  fi

  if [ -n "$repo" ]; then
    [ "$#" -eq 0 ] ||
      die 'Run from a checkout, install.sh links that checkout as it is and takes no arguments.'
  else
    # home/.gitconfig includes config/git/config from this exact path.
    repo="$HOME/Developer/personal/dotfiles"
    if is_checkout "$repo"; then
      echo "Using the existing checkout at $repo as it is"
    else
      fetch_checkout "$repo" "${1:-}"
    fi
  fi

  secure_path_tree "$repo"
  secure_parents "$repo"
  sh "$repo/scripts/link.sh" --overwrite

  # Optional: remove Git metadata
  # rm -rf .git
  # Optional: remove scripts
  # rm install.sh scripts/link.sh scripts/linux/install-motd.sh README.md
}

main "$@"
