# dotfiles

nullcopy's home environment, applied with **standalone
[home-manager](https://github.com/nix-community/home-manager)**. Works on
any Linux with Nix. The desktop type expects the system to provide
niri + noctalia — on NixOS that is
[nixos-core](https://github.com/nullcopy/nixos-core)'s
`core.desktop.enable`.

## Layout

```
flake.nix              # homeConfigurations."<user>@<host>" per machine + devShells
app-state/             # out-of-store config (noctalia palettes)
config/                # shared declarative config (noctalia)
hosts/                 # host-specific configs, one module per machine
profiles/              # the two types
  headless.nix         # CLI only: modules/
  desktop.nix          # headless plus GUI apps, dictation, Joplin, niri and mail
modules/               # one module per concern
  default.nix          # imports the always-on modules; my.* options, identity, base packages, nix.gc
  zsh.nix              # zsh and starship
  aliases.nix          # zsh + oh-my-zsh-style git aliases
  devshell.nix         # the `devshell` zsh function (see "devShells")
  direnv.nix           # direnv + nix-direnv for project flakes (see "devShells")
  git.nix              # git, gpg, gwt
  matrix.nix           # iamb terminal client; accounts and encryption keys stay local
  neovim/              # nixvim config (AstroNvim-flavoured UX; see modules/neovim/README.md)
  opencode.nix         # opencode: hosted default model plus local ollama
  zellij.nix           # zellij (tmux stays installed beside it)
  desktop.nix          # GUI apps, noctalia, alacritty — desktop only
  niri.nix             # niri keybindings wired to Noctalia IPC — desktop only
  mail.nix             # aerc client; the account file stays machine-local — desktop only
  joplin.nix           # Joplin Desktop with Nextcloud sync; credentials stay local — desktop only
  updates.nix          # daily timer that fetches input updates ahead of a switch
devShells/             # fallback per-language shells (see "devShells")
doc/                   # longer notes (checkout.md, devshells.md, updates.md)
```

## Setup on a new machine

Every machine has a `<user>@<hostname>` entry in `homeConfigurations`
in `flake.nix`, pointing at its module under `hosts/`:

```nix
"nullcopy@oak" = ./hosts/oak.nix;
```

The module imports one of the two types, `profiles/headless.nix` (CLI
only: zsh, git, neovim, devShells) or `profiles/desktop.nix` (headless
plus niri, noctalia, GUI apps, aerc), and holds whatever the machine
alone gets: packages and program settings.

```nix
# hosts/oak.nix
{ pkgs, ... }:
{
  imports = [ ../profiles/headless.nix ];
  home.packages = with pkgs; [ htop ];
}
```

Then clone to `~/.config/dotfiles` and apply:

```
git clone git@github.com:nullcopy/dotfiles ~/.config/dotfiles
nix run home-manager -- switch --flake ~/.config/dotfiles
```

home-manager selects the entry by hostname, so no attribute goes on
the command line. On a host with no entry it fails; nothing is applied
by guess. After the first switch,
`home-manager switch --flake ~/.config/dotfiles` works.

The checkout can live anywhere else (a `~/src` tree, a bare repo with
worktrees) behind a symlink at `~/.config/dotfiles`, made before the
first switch. That, moving a checkout later, and machines still on
`~/.dotfiles` are covered in [doc/checkout.md](doc/checkout.md). A
switch with nothing at `~/.config/dotfiles` stops before changing
anything.

A machine that has the signing key turns signing on once; see "Commit
signing" below.

## Local models in OpenCode

### Try a model

With local Ollama running, pick a locally runnable chat model from
https://ollama.com/search and pull its exact tag. On Kestrel, connect
Obscura first. Replace the example tag with the one you want:

```sh
base='gemma4:e2b'
ollama pull "$base"
ollama list
```

Open `/models` in OpenCode and select `ollama/<tag>`. OpenCode discovers
installed chat models at `127.0.0.1:11434` without `/connect`, an API
key, or a Home Manager change. For coding agents, pick a model with tool
support.

### Set a custom context

Create a local tag with the desired context. Choose a size that the
model supports and fits in available memory. The local tag reuses the
base model's weights.

```sh
profile='gemma4:e2b-32k'
context=32768
printf 'FROM %s\nPARAMETER num_ctx %s\n' "$base" "$context" |
  ollama create "$profile" -f /dev/stdin
```

After the first request, check `ollama ps` for the loaded context.
OpenCode 2.5.0 uses the model's native context limit for budgeting even
when Ollama serves a smaller window. If these differ, configure the
exact tag in the project's `opencode.json` so OpenCode compacts the
session before the prompt outgrows the runner. Choose an output budget
that leaves room for the prompt:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "providers": {
    "ollama": {
      "models": {
        "gemma4:e2b-32k": {
          "limit": { "context": 32768, "output": 8192 },
          "compatibility": { "maxTokensField": "max_tokens" }
        }
      }
    }
  }
}
```

#### Qwen4 examples

Run `ollama pull qwen4:35b-a3b-q4_K_M` once, then run the lines for the
context sizes you want:

```sh
printf 'FROM qwen4:35b-a3b-q4_K_M\nPARAMETER num_ctx 65536\n' | ollama create qwen4:64k -f /dev/stdin
printf 'FROM qwen4:35b-a3b-q4_K_M\nPARAMETER num_ctx 262144\n' | ollama create qwen4:256k -f /dev/stdin
printf 'FROM qwen4:35b-a3b-q4_K_M\nPARAMETER num_ctx 1048576\n' | ollama create qwen4:1m -f /dev/stdin
```

### Unload or remove a model

Use `ollama ps` to find the loaded tag. `ollama stop "$profile"` frees
its runner once idle and keeps the tag installed for later.

Use `ollama list` to find installed tags. Run `ollama rm "$profile"` for
each alias you want to delete and `ollama rm "$base"` if you also want
to remove the original tag. Shared weight files stay on disk as long
as any installed tag references them. Remove matching OpenCode model
overrides and switch any sessions or defaults that point to a removed
tag.

### Run multiple models

Kestrel runs one request at a time **per loaded model**. Two requests
for the same model wait their turn. Different models can run at the
same time if their weights and caches fit in RAM; Ollama's CPU default
allows up to three loaded models. If a new model needs room, Ollama
queues the request and unloads another runner once it is idle, even
before Kestrel's one-hour keep-alive expires. Tags that share GGUF
weights but request different contexts can cause the same runner to
reload when you switch between them. `ollama ps` shows what's loaded.

## Commit signing

Signing is off until a machine turns it on: most machines have no key,
and a signed commit needs one. A machine with the key opts in once, in
a git config file outside this repo:

```
git config --file ~/.config/git/local commit.gpgsign true
git config --file ~/.config/git/local tag.gpgsign true
```

`~/.config/git/config` includes that file; git ignores the include while
the file does not exist. The file holds whatever else differs on this
machine alone. To stop signing here, delete the file. The choice is
recorded on the machine and never in this repo.

## Matrix

iamb is installed by `modules/matrix.nix` on both headless and desktop
machines. It uses Vim keybindings and supports encrypted chats, threads
and spaces.

Create `~/.config/iamb/config.toml` once per machine (or
`$XDG_CONFIG_HOME/iamb/config.toml` if set):

```toml
[profiles.personal]
user_id = "@you:example.com"
# Set this only if homeserver discovery is not configured:
# url = "https://matrix.example.com"
```

Run `iamb -P personal` and follow the login prompts. Use `:verify` to
manage verification requests from another trusted client. `:chats`
lists chats, `:join #room:example.com` joins a room, and `:qa` quits.
See `man iamb` and `man 5 iamb` for commands and configuration.

Home Manager does not manage the account file. Passwords, session tokens
and encryption keys must stay out of this repo and the Nix store.
iamb stores persistent data under `~/.local/share/iamb` by default
(`$XDG_DATA_HOME/iamb` if set). Keep a secure backup of encryption keys
before removing that data; `:keys export` exports an encrypted key file.

## Mail

aerc is declared in `modules/mail.nix` (desktop type only): the flake
owns the client and its public settings. The account does not live
here at all — `~/.config/aerc/accounts.conf` is written once per
machine, the same deal as `~/.config/git/local` for commit signing:
the choice is recorded on the machine and never in this repo.
home-manager declares no accounts, so it never generates the file, and
a 0600 local file passes aerc's permission check without
`unsafe-accounts-conf`.

aerc has no keyring support of its own: it runs `source-cred-cmd` /
`outgoing-cred-cmd` and reads their output. Both are `secret-tool
lookup` against the GNOME keyring, which nixos-core's
`core.desktop.enable` runs and unlocks at greetd login — which is why
aerc is desktop-only. Store the mailbox password once, before the
first start (Forward Email's generated alias password):

```
secret-tool store --label='aerc <you@domain>' email <you@domain>
```

Then write `~/.config/aerc/accounts.conf` from this template and
`chmod 600` it:

```ini
# ~/.config/aerc/accounts.conf — one section per account, any section
# name aerc shows in the sidebar. chmod 600 is required: aerc refuses
# to start on a group/world-readable file. The password never goes in
# this file; the two cred-cmds ask the GNOME keyring at connect time.

[Personal]
# The default From for new mail, RFC 5322 form. Required in every
# account section: aerc refuses to load one without it.
#   from = nullcopy <john@coldnoise.net>
from = Your Name <you@domain>
# IMAPS on 993; percent-encode the @ in the address as %40 in the URL.
#   source = imaps://john%40coldnoise.net@imap.forwardemail.net:993
source = imaps://<you>%40<domain>@imap.forwardemail.net:993
# IMAP password from the keyring (stored once, see above).
#   source-cred-cmd = secret-tool lookup email john@coldnoise.net
source-cred-cmd = secret-tool lookup email <you@domain>
# SMTPS with PLAIN auth on 465.
#   outgoing = smtps+plain://john%40coldnoise.net@smtp.forwardemail.net:465
outgoing = smtps+plain://<you>%40<domain>@smtp.forwardemail.net:465
# SMTP password, same keyring entry.
#   outgoing-cred-cmd = secret-tool lookup email john@coldnoise.net
outgoing-cred-cmd = secret-tool lookup email <you@domain>
# Forward Email's sent folder is "Sent Mail", not "Sent"; a second
# account is just another section, e.g. [Work].
copy-to = Sent Mail
postpone = Drafts
default = INBOX
```

If aerc's setup wizard ran before this, it already wrote the file with
the password in clear text: strip the password out of the two URLs,
add the two `cred-cmd` lines from the template, and delete it — the
keyring holds it from now on. The wizard's other guesses are fine
except `copy-to`: the server's sent folder is `Sent Mail`, not `Sent`.

## Joplin

The desktop profile installs Joplin Desktop and configures Nextcloud
synchronisation to
`https://cloud.arx9.net/remote.php/dav/files/john/.joplin`. The server is declared
in [infra's Nextcloud module](https://github.com/nullcopy/infra/blob/main/hosts/citadel/nextcloud.nix).
The WebDAV URL points to the existing `.joplin` sync directory in the
Nextcloud account `john`, not the account's Files root.

Before the first sync on each machine:

1. Sign in to [Nextcloud](https://cloud.arx9.net) as `john` and verify
   that the existing `.joplin` directory contains the sync data. Enable
   hidden files in the Files view if needed; do not create an empty
   replacement directory.
2. Under **Personal settings → Security**, create an app password for
   this Joplin installation.
3. In Joplin's **Tools → Options → Synchronisation**, enter your
   Nextcloud username `john` and that app password. The target and URL are
   already configured. Select **Check synchronisation configuration**,
   then synchronise.

Repeat the app-password and credential setup on each machine. Do not put
credentials in Nix: Home Manager merges the public settings into the
writable `~/.config/joplin-desktop/settings.json`, preserving other local
settings. Passwords are managed by Joplin, not this repo or the Nix store.
Use the same Nextcloud account and WebDAV URL on mobile. Do not edit
the `.joplin` sync files or sync them independently with a
Nextcloud desktop file-sync client.

Quit Joplin before a Home Manager switch so it cannot overwrite the
merged settings. An existing Joplin installation using another sync
target needs a backup and a deliberate
[sync-target migration](https://joplinapp.org/help/faq/#all-my-notes-got-deleted-after-changing-the-webdav-url);
the desktop profile enforces this Nextcloud target and URL on every switch.
Do not point an existing collection at an empty replacement folder.

## Noctalia config and state

Noctalia has two layers. Shared settings live in `config/` and are
linked out-of-store into place, so edits in the checkout are live
without a rebuild. The Settings UI writes machine-local overrides to
`~/.local/state/noctalia/settings.toml`, which loads last and is not
tracked here.

- `config/noctalia/config.toml` → `~/.config/noctalia/config.toml`
  (shared settings)
- `app-state/noctalia/palettes/` → `~/.config/noctalia/palettes/`
- `~/.local/state/noctalia/settings.toml` (machine-local GUI overrides)

A desktop host sets its default wallpaper with
`my.noctalia.wallpaper`; Home Manager writes it to
`~/.config/noctalia/wallpaper.toml`. Choosing a wallpaper in the UI
stores that choice in the local state file and overrides the host
default on that machine only.

To share a UI change, copy the setting into
`config/noctalia/config.toml`, or inspect the merged result with
`noctalia config export`. Remove the corresponding local override to
fall back to the shared value.

## devShells

One fallback shell per language, for projects without their own flake.
Enter one with the `devshell` zsh function, which takes a shell name
(`devshell --help` lists them):

```
devshell rust
devshell --offline rust    # without a network
```

Adding shells, the `all` shell, offline use, how the shells survive
garbage collection and direnv for projects with their own flake are
covered in [doc/devshells.md](doc/devshells.md).

## Day to day

```
nix flake update --commit-lock-file             # bump inputs & commit lockfile
home-manager switch --flake ~/.config/dotfiles  # apply config edits
```

A daily timer fetches what the second line would download, so most of
it is in the store by then. See [doc/updates.md](doc/updates.md).

Pre-commit formatting hook: `git config core.hooksPath .githooks` after clone.
