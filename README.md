# Dotfiles

Managed with [chezmoi](https://chezmoi.io) and [mise](https://mise.jdx.dev).

## New machine

Run once:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/xrsl/dotfiles/main/bootstrap.sh)"
```

The bootstrap order is:

1. Homebrew and the macOS command-line prerequisites
2. mise
3. chezmoi, run once through mise to apply this repository
4. Homebrew libraries, applications, and fonts (Zsh plugins come from mise/sheldon)
5. mise-managed developer runtimes and CLI tools
6. a fresh login Zsh

Homebrew state is declared in `~/.config/homebrew/Brewfile`. Developer tools and
runtimes are declared in `~/.config/mise/config.toml`. Each machine pins its own versions in
`~/.config/mise/mise.lock`, for its own platform only (`conf.d/platform.toml`).

The terminal font is `font-jetbrains-mono-nerd-font`; Ghostty uses
`JetBrainsMono Nerd Font Mono`.

Copy-on-select is enabled in Ghostty (`copy-on-select = true`) and in Rex. Rex
has no config-file option for it, so `run_onchange_after_rex-prefs.sh.tmpl`
sets the macOS pref `Workspace.terminalCopyOnSelect` on `com.superlogical.rex`
(restart Rex to apply). It also resets `Workspace.tabBarEdge` to the default:
`top` puts the tabs in the system title bar, which is grey and hides in full screen.

Code, text and Markdown files open in a new Rex tab (`~/.local/bin/rex-tab`),
wherever they are opened from (cmd+click in Rex, Finder): Markdown in rexmd,
the rest in `e` (fresh). `.html` stays with the browser. It needs a one-time
setup per machine, outside chezmoi:

```bash
rexmd setup    # in a Rex pane: makes rexmd's helper app the Markdown default
chezmoi apply --force ~/.config/rex/init.lua    # drop the Rex keys setup adds
rex-open-install    # builds Rex Open.app, the default for the code and text types it lists
cfg=~/Library/Application\ Support/rexmd/config.json
plutil -replace rexmdPath -string ~/.local/bin/rex-tab "$cfg"    # Markdown clicked in Rex
plutil -replace previousHandler -string local.rex-open "$cfg"    # Markdown from anywhere else
```

## Ubuntu Tart VM

Start and enter the VM from macOS:

```bash
vmu   # name defaults to ubuntu
vm    # alias for ssh vm
```

Inside Ubuntu, bootstrap the chezmoi- and mise-managed development environment
with these separate commands:

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git zsh build-essential
curl -fsSL https://mise.run | sh
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"
MISE_NO_CONFIG=1 mise exec chezmoi@latest -- chezmoi init --apply https://github.com/xrsl/dotfiles.git
mise install
chsh -s "$(command -v zsh)"
exec zsh -l
```

After the first setup, start and enter it with `vmu && vm` (`vmd` stops it).

## Fedora Tart VM

```bash
tart clone ghcr.io/cirruslabs/fedora:latest fedora
vmu fedora
ssh tart-fedora
sudo dnf install -y ca-certificates curl git zsh gcc gcc-c++ make util-linux-user
curl -fsSL https://mise.run | sh
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"
MISE_NO_CONFIG=1 mise --verbose install chezmoi@latest
git clone https://github.com/xrsl/dotfiles.git ~/.local/share/chezmoi
MISE_NO_CONFIG=1 mise exec chezmoi@latest -- chezmoi init
MISE_NO_CONFIG=1 mise exec chezmoi@latest -- chezmoi apply --verbose
mise trust ~/.config/mise/config.toml
mise install
exec zsh -l
```

## Reconcile an existing machine

```bash
m up
brew bundle --file="$HOME/.config/homebrew/Brewfile"
```

## mise: m

Use `m` instead of `mise` for everything that changes tools. It cleans up after mise, so no old versions, stale lock entries or downloads stay behind.

```bash
m up                     # pull dotfiles, install what config wants, upgrade everything, clean
m up delta               # install anything missing, upgrade only these tools, then clean (a partial name works: m up skil)
m add <tool>             # add to the global config, latest version
m add <tool> mac         # same, but install only on macOS (also: linux, linux/x64, macos/arm64)
m rm <tool>              # remove from config, every installed version, cache and lock entry
m x <tool> [args…]       # run a tool once without adding it (the next m up removes it)
m q git diff             # find tools whose name, backend or description has every word (table below)
```

Anything else goes straight to mise: `m ls`, `m outdated`, `m ls-remote <tool>` (versions of a tool you already know), `m shell`.

`m q` prints a table in mpcli's style:

```
   TOOL   CMD    BACKEND                VERSION  DESCRIPTION
✓  delta  m ls   aqua:dandavison/delta  0.25.0   A syntax-highlighting pager for git, diff, and grep output
   viddy  m add  aqua:sachaos/viddy     1.3.1    A modern watch command. Time machine and pager etc

   TOOL   CMD    BACKEND                       VERSION  STARS  DESCRIPTION
✓  rexmd  m ls   github:jesusoterogomez/rexmd  0.1.2        0  A fast and beautiful Markdown viewer for Rex ✨
```

- `✓` and `m ls`: installed. `m add`: not installed.
- CMD + BACKEND is a working command on every row: `m add aqua:sachaos/viddy`, `m ls aqua:dandavison/delta`. `m ls` also takes a backend id that the config doesn't use and lists the tool under the name the config gives it.
- BACKEND is what mise installs from: the one the config names, else the registry's first. It is a link, so cmd+click opens that source (GitHub for github, aqua and ubi; npm, crates.io, pkg.go.dev, PyPI or RubyGems for package backends; the mise docs for core tools).
- VERSION is the installed version, or the latest one when not installed (GitHub rows: the latest release tag).
- STARS appears only when GitHub rows are listed: registry tools are curated, a GitHub repo is not, and its star count helps judge it.
- Your search words are bold in the description. Piped output has no colour, no links and no truncation.

Finding tools: `m q` searches descriptions, so `m q pager` finds `delta`. When no registry tool has the words in its name, `m q` also searches GitHub (via `gh`) for repos with the words in their name whose latest release ships a macOS or Linux binary, and lists them as `github:owner/repo`, with the release tag as VERSION and the star count in STARS. That is how `m q rexmd` finds `github:jesusoterogomez/rexmd`. `mise search <name>` matches names only and fuzzily (`pager` also returns `pachanger`), but it can search package registries: `mise search npm:<name>`, or `mise search --all <name>` for npm, cargo, gem, dotnet and aqua. A GitHub project with release binaries needs no registry entry: `m x github:owner/repo` or `m add github:owner/repo`.

`m add` and `m rm` save `~/.config/mise/config.toml` with `chezmoi re-add`, so auto-push ships the change to every machine. The next `m up` on another machine applies it. `mise.lock` is per machine and not tracked.

`m up` upgrades only the machine you run it on. It stops before changing anything when less than 3 GB of disk space is free.

What `m up` cleans:

- versions replaced by the upgrade (mise only schedules them for a later run)
- versions that no config selects anymore (`mise prune`)
- tools that another machine removed but this machine's lock still pins
- tools gated to another OS that `mise use` installed here anyway
- `~/.local/share/mise/downloads`, where mise leaves the archives of installs that did not finish

A version that a running program started from stays until that program exits. `m up` lists such versions on one line, and the next `m up` removes them.

The code is one file in this repository: `private_dot_config/zsh/functions/m`. chezmoi writes it to `~/.config/zsh/functions/m`, and `.zshrc` autoloads it as the zsh function `m`. It is a function, not a script, so `m shell` can change the current shell. `up`, `add` and `rm` run in a strict-mode subshell, so a failure stops the command but not your shell.

## Fonts

Terminal font: **JetBrains Mono Nerd Font** (Ghostty uses `JetBrainsMono Nerd Font Mono`).

```bash
# macOS
brew install --cask font-jetbrains-mono-nerd-font

# Linux (Tart VMs)
curl -fLo /tmp/JetBrainsMono.zip \
  https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip \
  && unzip -o /tmp/JetBrainsMono.zip -d ~/.local/share/fonts \
  && fc-cache -f
```

## Daily usage

Three commands cover almost everything.
Auto-commit and auto-push are on, so saving a change also commits and pushes it — there is no separate `git` step.

```bash
chezmoi re-add     # 1. SAVE UP:   this machine's edits -> repo (commit + push)
chezmoi update     # 2. PULL DOWN: repo -> this machine (git pull + apply)
chezmoi diff       # 3. CHECK:     what differs, before you touch anything
```

Mental model: **check** (`diff`) → **save up** (`re-add`) → **pull down** (`update`).

Two more, only occasionally:

```bash
chezmoi add ~/.newfile     # 4. track a NEW file (once); re-add handles it afterwards
chezmoi edit ~/.zshrc      # 5. edit a tracked file in place (also auto-commits + pushes)
```

### The one gotcha

Auto-commit/push fires **only for chezmoi-managed dotfiles**.
This README and `bootstrap.sh` live in the repo but are not managed by chezmoi, so editing them needs a plain git commit from the source dir:

```bash
chezmoi cd     # open a shell in the source repo (~/.local/share/chezmoi)
git add -A && git commit -m "msg" && git push
exit
```

## Never track

`~/.ssh/*` `~/.aws/credentials` plaintext tokens or passwords
