# Orca

`modules/orca.nix` installs Orca on every host through standalone Home
Manager. The desktop package comes from the pinned `infra` flake input,
sharing its release definition with the headless server on Obelisk. No Orca package
definition or binary hash is duplicated here.

Aurora, Citadel, Kestrel, and Obelisk all get `orca-ide` and
`orca-ide-cli`. Headless hosts can use the bundled CLI without a graphical
session; the GUI needs a desktop session and a secret service such as
GNOME Keyring. The client needs no extra system package or inbound
firewall port.

## Install

The shared `infra` repository is private. Nix fetches its pinned input
over SSH, so this machine needs an authorized GitHub SSH key and a
verified GitHub host key in `known_hosts`. No access token is stored in
the flake or lock file.

Apply the current machine's home from this checkout:

```sh
home-manager switch --flake ~/.config/dotfiles
```

On desktops, Orca appears in the application launcher as `orca-ide`.
The bundled CLI is available as `orca-ide-cli`. The AppImage is wrapped
in an FHS environment, so no system-wide `nix-ld` is needed. Orca links
use the user-level `orca-ide.desktop` MIME handler on desktop homes.

The launcher explicitly selects GNOME Keyring. Use the same password
store flag when launching from a terminal:

```sh
orca-ide --password-store=gnome-libsecret
```

If Wayland auto-detection needs an override, add
`--ozone-platform=wayland`. Without the password-store flag, Orca may
fall back to unencrypted secret storage on an unrecognized desktop.

## Connect to Obelisk

Enroll the client machine and Obelisk in the same Headscale tailnet,
using the [system runbooks](https://github.com/nullcopy/infra/tree/main/hosts).
Allow the client machine to reach Obelisk TCP/6768 in the tailnet policy.

Generate a separate desktop access link inside the Orca guest on
Obelisk, as its `orca` user:

```sh
orca-ide pair --address ws://obelisk.tailnet.arx9.net:6768
```

Guest access and server setup are covered by the
[Obelisk runbook](https://github.com/nullcopy/infra/blob/main/hosts/obelisk/README.md#orca).
On a desktop client, open **Settings → Remote Orca Servers → Add Server**,
name it `Obelisk`, and paste the link. Select it under **Advanced → Active
Server** to make new server-routed work use Obelisk by default.

Clients connect directly over the private tailnet, not through the
public mobile proxy. Repositories, provider credentials, and sessions
live in the guest on Obelisk. Agents keep running when a client
disconnects. Local projects remain local unless explicitly routed to
the server.

Pairing grants, account credentials, and application state remain
machine-local. Do not put access links or device tokens in this repo.
Revoke lost devices through Orca's Shared Server Access UI.

## Updates

Keep Orca's automatic updates disabled. Update the shared release in
`infra`, then change `inputs.infra.url` in this repo to the intended
immutable commit and refresh its lock:

```sh
nix flake update infra
nix build .#checks.x86_64-linux.orca-client
nix build ".#homeConfigurations.\"$(whoami)@$(hostname)\".activationPackage"
home-manager switch --flake ~/.config/dotfiles
```

Coordinate this with the server rebuild on Obelisk. Apply Home Manager
on each client; no client NixOS rebuild is needed. The explicit revision
keeps the daily input-fetch timer from choosing an unrelated
server/client release.
