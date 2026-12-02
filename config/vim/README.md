# Vim configuration

A small, terminal-only Vim setup. Plugins are bundled in `pack/`, so no plugin manager is required. The leader key is **Space**.

## Plugins

| Plugin | Purpose | Useful keys |
| --- | --- | --- |
| [NERDTree](pack/navigation/start/nerdtree) | Provides the file tree, closed until you open it; `vim <folder>` browses that folder in it. | `<Space>n` toggle, `<Space>m` focus, `<Space>M` reveal current file |
| [NERDTree Git Status](pack/navigation/start/nerdtree-git-plugin) | Adds Git status to the tree and dims ignored files. | None |
| [Sleuth](pack/text/start/sleuth) | Detects indentation settings from nearby files. | None |
| Matchit (built into Vim) | Extends `%` matching to tags and language structures. | `%` match forward, `g%` match backward |

Inside NERDTree, use `o` to open, `i` for a horizontal split, `s` for a vertical split, `t` for a tab, `m` for the file menu, and `?` for its built-in key reference.

## Theme

The one colorscheme is `dispatch`, the Dispatch app's theme. It is copied from `extras/vim/colors/` in Dispatch's repository with the background changed to pure black (`#000000`), like its Ghostty `dispatch-black` variant; copying it again undoes that. It paints its own background, so it stays readable when the terminal is light.

## Other useful keys

| Keys | Action |
| --- | --- |
| `<C-h>` / `<C-l>` | Previous/next buffer |
| `<Space>h/j/k/l` | Move between splits |
| `<Space>Q` | Close the current split |
| `<Space>a` | Search the project with ripgrep |
| `<Space>b` | Clear search highlighting |
| `<Space>s` | Toggle visible whitespace |
| `<Space>ev` / `<Space>es` | Edit/reload this vimrc |
| `Command-C` | Copy the visual selection on macOS in Ghostty |
| `=j` | Format the current buffer as JSON with Python 3 |

## Requirements

Vim, Git, [ripgrep](https://github.com/BurntSushi/ripgrep), and Python 3.
