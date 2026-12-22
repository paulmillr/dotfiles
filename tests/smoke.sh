#!/bin/sh
set -eu

script_dir=$(CDPATH='' cd "$(dirname "$0")" && pwd -P)
dotfiles=$(CDPATH='' cd "$script_dir/.." && pwd -P)

test -d "$dotfiles/config/shell/zsh/vendor/completions/src"
test -r "$dotfiles/config/shell/zsh/vendor/completions/LICENSE"
test -x "$dotfiles/scripts/update-vendor.sh"
for completion in certbot cmake golang ufw virtualbox; do
  test -r "$dotfiles/config/shell/zsh/vendor/completions/src/_$completion"
done
test "$(find "$dotfiles/config/shell/zsh/vendor/completions/src" -type f | wc -l)" -eq 7
test -r "$dotfiles/config/shell/zsh/vendor/highlighting/zsh-syntax-highlighting.zsh"
test -x "$dotfiles/scripts/git-log-format.sh"
test -r "$dotfiles/config/shell/zsh/vendor/highlighting/highlighters/main/main-highlighter.zsh"
test ! -e "$dotfiles/.gitmodules"
test ! -e "$dotfiles/config/shell/zsh/vendor/completions/.git"
test ! -e "$dotfiles/config/shell/zsh/vendor/highlighting/.git"
test ! -e "$dotfiles/config/shell/zsh/vendor/highlighting/tests"
test ! -e "$dotfiles/config/shell/zsh/vendor/highlighting/highlighters/brackets"
grep -F "$(cat "$dotfiles/config/shell/zsh/vendor/completions/.revision-hash")" \
  "$dotfiles/config/shell/zsh/vendor/README.md" >/dev/null
grep -F "$(cat "$dotfiles/config/shell/zsh/vendor/highlighting/.revision-hash")" \
  "$dotfiles/config/shell/zsh/vendor/README.md" >/dev/null

sh -n \
  "$dotfiles/install.sh" \
  "$dotfiles/scripts/link.sh" \
  "$dotfiles/scripts/linux/install-motd.sh" \
  "$dotfiles/scripts/macos/defaults.sh" \
  "$dotfiles/scripts/update-vendor.sh"
grep -F 'sh "$repo/scripts/link.sh" --overwrite' "$dotfiles/install.sh" >/dev/null
! grep -E 'curl[^|]*\|[[:space:]]*(ba|z)?sh' "$dotfiles/README.md" >/dev/null
grep -F "shellescape(v:val)" \
  "$dotfiles/config/vim/pack/navigation/start/nerdtree-git-plugin/autoload/gitstatus/job.vim" >/dev/null
bash -n \
  "$dotfiles/home/.bashrc" \
  "$dotfiles/scripts/linux/motd.sh" \
  "$dotfiles/config/shell/shared.sh"
zsh -n \
  "$dotfiles/home/.zshrc" \
  "$dotfiles/config/shell/shared.sh" \
  "$dotfiles/config/shell/zsh/zshrc.zsh"

test_root=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-test.XXXXXX")
trap 'rm -rf "$test_root"' EXIT HUP INT TERM
test_home="$test_root/home"
test_repo="$test_home/Developer/personal/dotfiles"
prompt_repo="$test_root/prompt-repo"
prompt_branch='$(printf${IFS}PROMPT_INJECTION)%F{red}'

mkdir -p "$test_repo"
git init -q "$prompt_repo"
git -C "$prompt_repo" symbolic-ref HEAD "refs/heads/$prompt_branch"
cp -R \
  "$dotfiles/config" \
  "$dotfiles/home" \
  "$dotfiles/scripts" \
  "$test_repo/"
cp "$dotfiles/install.sh" "$test_repo/"

HOME="$test_home" sh "$test_repo/install.sh"

test -L "$test_home/.zshrc"
test ! -e "$test_home/.bashrc"
test -L "$test_home/.vim"
test -L "$test_home/.config/bat/themes/dispatch.tmTheme"

# Shared environment setup behaves identically in Bash and Zsh. bat (and delta
# through it) uses the dispatch theme once bat's cache exists, and the built-in
# ansi theme before that.
shared="$test_repo/config/shell/shared.sh"
HOME="$test_home" \
XDG_CACHE_HOME="$test_root/cache-bash" \
DOTFILES_SHARED="$shared" \
bash --noprofile --norc -c '
  . "$DOTFILES_SHARED" || exit 1
  test "$dev" = "$HOME/Developer" || exit 1
  test "$pm" = "$HOME/Developer/personal" || exit 1
  test "$BAT_THEME" = ansi || exit 1
'
HOME="$test_home" \
PROMPT_REPO="$prompt_repo" \
DOTFILES_BASHRC="$test_repo/home/.bashrc" \
bash --noprofile --norc -ic '
  . "$DOTFILES_BASHRC" || exit 1
  test "$DO_NOT_TRACK" = 1 || exit 1
  declare -F _bash_prompt_capture_status >/dev/null || exit 1
  declare -F _bash_prompt_update >/dev/null || exit 1
  [[ "$PROMPT_COMMAND" == *"_bash_prompt_update"* ]] || exit 1
  shopt -q -u promptvars || exit 1
  cd "$PROMPT_REPO" || exit 1
  _bash_prompt_update
  rendered=${PS1@P}
  [[ "$rendered" == *'\''$(printf${IFS}PROMPT_INJECTION)'\''* ]] || exit 1
'
mkdir -p "$test_root/cache-zsh/bat"
: > "$test_root/cache-zsh/bat/themes.bin"
HOME="$test_home" \
XDG_CACHE_HOME="$test_root/cache-zsh" \
DOTFILES_SHARED="$shared" \
zsh -dfc '
  source "$DOTFILES_SHARED" || exit 1
  test "$dev" = "$HOME/Developer" || exit 1
  test "$pm" = "$HOME/Developer/personal" || exit 1
  test "$BAT_THEME" = dispatch || exit 1
'

# git log owns the formatting; gl is its ten-commit shorthand.
gl_repo="$test_root/gl-repo"
git init -q -b main "$gl_repo"
(
  cd "$gl_repo"
  git config user.name 'Test User'
  git config user.email 'test@example.com'
  printf 'first\n' > tracked
  git add tracked
  git -c commit.gpgSign=false commit -q -m 'First commit'
  printf 'second\n' >> tracked
  git add tracked
  git -c commit.gpgSign=false commit -q -m 'Second commit'
  git update-ref refs/remotes/origin/main HEAD
)
git_log_output=$(
  cd "$gl_repo"
  HOME="$test_home" git --no-pager log -2
)
case "$(printf '%s\n' "$git_log_output" | sed -n '1p')" in
  *' N Second commit '*' [HEAD, main, origin/main]') ;;
  *)
    echo 'Expected git log to show signature status and branch references' >&2
    exit 1
    ;;
esac
case "$(printf '%s\n' "$git_log_output" | sed -n '2p')" in
  *' N First commit '*) ;;
  *)
    echo 'Expected git log to show signature status on undecorated commits' >&2
    exit 1
    ;;
esac
yellow=$(printf '\033[33m')
git_log_color_refs=$(
  cd "$gl_repo"
  HOME="$test_home" git --no-pager log --color=always -1
)
printf '%s\n' "$git_log_color_refs" |
  grep -F "${yellow} [HEAD, main, origin/main]" >/dev/null
gray=$(printf '\033[90m')
green=$(printf '\033[32m')
blue=$(printf '\033[34m')
reset=$(printf '\033[m')
git_log_color_output=$(
  printf '%s\n' \
    "${gray}deadbeef${reset} ${green}G${reset} Trusted ${blue}(8/21/$(date +%y))${reset} ${gray}ME${reset}${yellow} [HEAD, main]${reset}" \
    "${gray}89abcdef${reset} ${green}U${reset} Untrusted ${blue}(3/4/99)${reset} ${gray}Other Author${reset}" \
    "${gray}01234567${reset} ${green}N${reset} Unsigned ${blue}(1/2/99)${reset} ${gray}Other Author${reset}" |
    "$test_repo/scripts/git-log-format.sh"
)
printf '%s\n' "$git_log_color_output" |
  grep -F "${green}✓${reset} Trusted ${blue}(8/21)${reset}${yellow} [HEAD, main]${reset}" >/dev/null
printf '%s\n' "$git_log_color_output" |
  grep -F "${gray}89abcdef${reset} Untrusted ${blue}(3/4/99)${reset} ${gray}Other Author${reset}" >/dev/null
printf '%s\n' "$git_log_color_output" |
  grep -F "${gray}01234567${reset} Unsigned ${blue}(1/2/99)${reset} ${gray}Other Author${reset}" >/dev/null
gl_output=$(
  cd "$gl_repo"
  HOME="$test_home" DOTFILES_SHARED="$shared" bash --noprofile --norc -c '
    . "$DOTFILES_SHARED" || exit 1
    case "$(alias gl)" in
      *"git log -10"*) ;;
      *) exit 1 ;;
    esac
    shopt -s expand_aliases
    eval "gl -2"
  '
)
case "$(printf '%s\n' "$gl_output" | sed -n '1p')" in
  *' [HEAD, main, origin/main]') ;;
  *)
    echo 'Expected gl to append branch references' >&2
    exit 1
    ;;
esac
case "$(printf '%s\n' "$gl_output" | sed -n '2p')" in
  *'['*)
    echo 'Expected gl to omit empty decorations' >&2
    exit 1
    ;;
esac
(
  cd "$gl_repo"
  printf 'third\n' >> tracked
  git add tracked
  GIT_AUTHOR_DATE='2011-06-02T23:50:00+0300' GIT_COMMITTER_DATE='2011-06-02T23:50:00+0300' \
    git -c commit.gpgSign=false commit -q -m 'Third commit' \
    -m 'Body line one.
Body line two.' -m 'Second paragraph.' \
    -m 'Co-authored-by: Other Author <other@example.com>'
)
# Four lines per commit (three without a description): hash, author and
# refs, dates, the subject, then the description joined into one line, with
# a blank line between commits.
for git_raw_shell in bash zsh; do
  command -v "$git_raw_shell" >/dev/null 2>&1 || continue
  case "$git_raw_shell" in
    bash) git_raw_flags='--noprofile --norc' ;;
    zsh) git_raw_flags='-f' ;;
  esac
  git_raw_output=$(
    cd "$gl_repo"
    # shellcheck disable=SC2086
    HOME="$test_home" DOTFILES_SHARED="$shared" "$git_raw_shell" $git_raw_flags -c '
      . "$DOTFILES_SHARED" || exit 1
      git_raw
    '
  )
  git_raw_line() { printf '%s\n' "$git_raw_output" | sed -n "$1p"; }
  case "$(git_raw_line 1)" in
    *' by Test User <test@example.com> [HEAD, main]') ;;
    *)
      echo "Expected git_raw ($git_raw_shell) to print author and refs on line one" >&2
      exit 1
      ;;
  esac
  if [ "$(git_raw_line 2)" != '    6/2/2011 23:50 +0300' ]; then
    echo "Expected git_raw ($git_raw_shell) to print the date as 6/2/2011 23:50 +0300 on line two" >&2
    exit 1
  fi
  if [ "$(git_raw_line 3)" != '    Third commit' ]; then
    echo "Expected git_raw ($git_raw_shell) to print the subject on line three" >&2
    exit 1
  fi
  if [ "$(git_raw_line 4)" != '    Body line one. Body line two. Second paragraph. Co-authored-by: Other Author <other@example.com>' ]; then
    echo "Expected git_raw ($git_raw_shell) to print the description on line four" >&2
    exit 1
  fi
  if [ -n "$(git_raw_line 5)" ] || [ -n "$(git_raw_line 9)" ]; then
    echo "Expected git_raw ($git_raw_shell) to separate commits with a blank line" >&2
    exit 1
  fi
  case "$(git_raw_line 6)" in
    *' [origin/main]') ;;
    *)
      echo "Expected git_raw ($git_raw_shell) to print three lines for a commit without a description" >&2
      exit 1
      ;;
  esac
  case "$(git_raw_line 10)" in
    *'['*)
      echo "Expected git_raw ($git_raw_shell) to omit empty decorations" >&2
      exit 1
      ;;
  esac
  if [ "$(git_raw_line 12)" != '    First commit' ]; then
    echo "Expected git_raw ($git_raw_shell) to print the first commit's subject last" >&2
    exit 1
  fi
  if [ "$(printf '%s\n' "$git_raw_output" | wc -l | tr -d ' ')" != 12 ]; then
    echo "Expected git_raw ($git_raw_shell) to print 4 + 1 + 3 + 1 + 3 lines" >&2
    exit 1
  fi
done

# A second default run is idempotent when every destination is already current.
HOME="$test_home" sh "$test_repo/scripts/link.sh"

# Conflicting files are reported in red and preserved unless replacement was
# explicitly requested.
rm -f "$test_home/.curlrc"
printf 'existing curl config\n' > "$test_home/.curlrc"
printf '\n[user]\n  name = Existing User\n' >> "$test_home/.gitconfig"
conflict_log="$test_root/conflicts.log"
if (
  unset NO_COLOR
  HOME="$test_home" CLICOLOR_FORCE=1 sh "$test_repo/scripts/link.sh" > "$conflict_log" 2>&1
); then
  echo 'Expected the linker to report conflicts' >&2
  exit 1
fi
red=$(printf '\033[31m')
grep -F "${red}${test_home}/.curlrc" "$conflict_log" >/dev/null
grep -F "${red}${test_home}/.gitconfig" "$conflict_log" >/dev/null
grep -F 'existing curl config' "$test_home/.curlrc" >/dev/null
grep -F 'Existing User' "$test_home/.gitconfig" >/dev/null

HOME="$test_home" sh "$test_repo/scripts/link.sh" --overwrite
test -L "$test_home/.curlrc"
grep -F 'existing curl config' "$test_home/.curlrc.bak" >/dev/null
grep -F 'Existing User' "$test_home/.gitconfig.bak" >/dev/null
cmp -s "$test_repo/home/.gitconfig" "$test_home/.gitconfig"

# Existing backups are never clobbered by later overwrite runs.
rm -f "$test_home/.curlrc"
printf 'second curl config\n' > "$test_home/.curlrc"
HOME="$test_home" sh "$test_repo/scripts/link.sh" --overwrite
grep -F 'second curl config' "$test_home/.curlrc.bak.1" >/dev/null

HOME="$test_home" ZDOTDIR="$test_home" TERM=dumb PROMPT_REPO="$prompt_repo" zsh -f -c '
  source "$HOME/.zshrc"
  [[ "$curr" == "$HOME/Developer/personal/dotfiles" ]]
  (( $+functions[get-vcs-info] ))
  [[ -o nopromptsubst ]]
  cd "$PROMPT_REPO" || exit 1
  get-vcs-info
  [[ "$PROMPT" == *'\''$(printf${IFS}PROMPT_INJECTION)%%F{red}'\''* ]]
  rendered=$(print -P -- "$PROMPT")
  [[ "$rendered" == *'\''$(printf${IFS}PROMPT_INJECTION)%F{red}'\''* ]]
  [[ -n "$PROMPT" ]]
'

HOME="$test_home" \
ZDOTDIR="$test_home" \
XDG_CACHE_HOME="$test_root/completion-cache" \
TERM=xterm-256color \
DOTFILES_ZSHRC="$test_home/.zshrc" \
zsh -dfc '
  zmodload zsh/zpty || exit 1
  zpty shell zsh -f -i
  zpty -w shell "source ${(q)DOTFILES_ZSHRC}; whence -w _certbot >/dev/null || exit 10; whence -w _ab >/dev/null && exit 11; whence -w _zsh_highlight >/dev/null || exit 12; whence -w _zsh_highlight_highlighter_brackets_paint >/dev/null && exit 13; print -r -- embedded-startup-ok; exit"
  typeset output chunk
  while zpty -r shell chunk 2>/dev/null; do
    output+=$chunk
  done
  [[ "$output" == *embedded-startup-ok* ]] || exit 1
  [[ -s "$XDG_CACHE_HOME/zsh/completion/zcompdump" ]]
'

if command -v vim >/dev/null 2>&1; then
  vim_injection_dir="$test_root/vim-dir|cq 42|"
  mkdir "$vim_injection_dir"
  if HOME="$test_home" vim -Nu "$test_home/.vim/vimrc" -n -es -i NONE \
      "$vim_injection_dir" -c 'qa!'; then
    :
  else
    test "$?" -ne 42
  fi
  HOME="$test_home" vim -Nu "$test_home/.vim/vimrc" -n -es -i NONE \
    -c 'colorscheme dispatch' \
    -c 'if g:colors_name !=# "dispatch" | cquit | endif' \
    -c 'qa!'
fi

# Run without a checkout beside it, install.sh clones one at exactly the
# commit it is given: later commits on the server must not reach $HOME, and
# anything other than the full ID of a commit in the clone is refused.
pinned_repo="$test_root/pinned-repo"
mkdir "$pinned_repo"
cp -R "$dotfiles/config" "$dotfiles/home" "$dotfiles/scripts" "$pinned_repo/"
git init -q -b main "$pinned_repo"
(
  cd "$pinned_repo"
  git config user.name 'Test User'
  git config user.email 'test@example.com'
  git add -A
  git -c commit.gpgSign=false commit -q -m 'Pinned commit'
  printf '%s\n' 'touch "$HOME/later-commit-ran"' >> scripts/link.sh
  git -c commit.gpgSign=false commit -q -a -m 'Later commit'
)
pinned_commit=$(git -C "$pinned_repo" rev-parse 'HEAD^')

bootstrap() {
  bootstrap_home="$1"
  mkdir -p "$bootstrap_home"
  (
    cd "$test_root"
    HOME="$bootstrap_home" DOTFILES_REPO="$pinned_repo" \
      sh -s -- "$2" < "$dotfiles/install.sh"
  ) > "$test_root/bootstrap.log" 2>&1
}

refused_home="$test_root/refused-home"
for refused_commit in '' main "$(printf '%s' "$pinned_commit" | cut -c1-12)" \
    0123456789abcdef0123456789abcdef01234567; do
  if bootstrap "$refused_home" "$refused_commit"; then
    echo "Expected install.sh to refuse the commit '$refused_commit'" >&2
    exit 1
  fi
  grep -F 'Nothing was installed.' "$test_root/bootstrap.log" >/dev/null
  test ! -e "$refused_home/Developer/personal/dotfiles"
  test ! -e "$refused_home/.zshrc"
  test -z "$(find "$refused_home" -name '.dotfiles-install.*')"
done

# Directories above the checkout that were created group-writable are closed,
# or zshrc.zsh would refuse to source anything from the checkout.
pinned_home="$test_root/pinned-home"
mkdir -p "$pinned_home/Developer"
chmod 775 "$pinned_home" "$pinned_home/Developer"
if ! bootstrap "$pinned_home" "$pinned_commit"; then
  cat "$test_root/bootstrap.log" >&2
  exit 1
fi
test -L "$pinned_home/.zshrc"
test "$(git -C "$pinned_home/Developer/personal/dotfiles" rev-parse HEAD)" = "$pinned_commit"
test ! -e "$pinned_home/later-commit-ran"
test -z "$(find "$pinned_home" "$pinned_home/Developer" "$pinned_home/Developer/personal" \
  -prune \( -perm -020 -o -perm -002 \))"

echo 'Smoke tests passed.'
