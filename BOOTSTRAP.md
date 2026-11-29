# Bootstrap - New Machine Setup

A desktop needs one command and your Bitwarden sign-in. The `workstation` LXC
has its own path: homelab-iac provisions it, and you finish it with
`workstation-setup`.

## Machine Profiles

`chezmoi init` derives the machine profile from the hostname, without a
prompt, and `.chezmoiignore` applies only that profile's targets:

| Hostname | Profile | Gets | Bitwarden items |
| --- | --- | --- | --- |
| `workstation` | `workstation` | Everything below except fish and the `desktop` Home Manager profile, plus `workstation-update`, `dev-session`, and the Collie client CA | All ten items below: `dotfiles/workstation-ssh-key`, `dotfiles/proxmox-lxc-ssh-key`, `dotfiles/ansible-vault-pass`, `dotfiles/sub2api-gateway-token`, `dotfiles/sub2api-admin-key`, `dotfiles/artifact-server-api-key`, `dotfiles/opencode-api-key`, `dotfiles/collie-ca`, `dotfiles/github-cli-token`, and `dotfiles/tailscale-policy-oauth` |
| anything else | `desktop` | Bash config, global git ignore, the .NET 10 SDK, `ripgrep`, `fd`, `fzf`, the Azure CLI, git identity and signing, SSH key and config, the homelab-iac controller files, `github-token` rotation and the `gh` login, agent setup, the pi configuration, `update-agent-tools`, fish, the `desktop` Home Manager profile, the homelab WireGuard tunnel, [your saved Wi-Fi networks](#bitwarden-wi-fi-items) with the `wifi-sync` command, [Tailscale for the work tailnet](#work-tailnet-on-desktops), and the [`desktop-setup`](#desktop) command for the steps only you can finish | `dotfiles/workstation-ssh-key`, `dotfiles/proxmox-lxc-ssh-key`, `dotfiles/ansible-vault-pass`, `dotfiles/sub2api-gateway-token`, `dotfiles/sub2api-admin-key`, `dotfiles/artifact-server-api-key`, `dotfiles/opencode-api-key`, and `dotfiles/github-cli-token`, plus the optional `dotfiles/wireguard/<hostname>` and any number of optional `dotfiles/wifi/<SSID>` |

Apply fails until every Bitwarden item in the profile's row exists, except
the optional [WireGuard item](#bitwarden-wireguard-item) and
[Wi-Fi items](#bitwarden-wi-fi-items). Create them before the
first apply. On an existing machine, create a new item before
the `chezmoi update` or `workstation-update` that starts to read it.

Every profile is a homelab-iac controller. It gets the Ansible controller key
pair and vault passphrase, `uv`, and a homelab-iac clone. The workstation also
gets the Collie client CA.

Desktops get agent configuration and the `desktop` Home Manager profile, which
installs the artifact-server publishing toolchain: the `artifactserver` CLI,
Node.js, Chromium, and the DejaVu fonts, plus the .NET 10 SDK, `ripgrep`,
`fd`, and `fzf`. The profile also runs the Herdr user service, and its switch
hands off to `update-agent-tools` to install the
[agent toolchain](docs/workstation/toolchain.md#agent-toolchain), pi and the
Azure CLI included.
Apply installs the profile, as in [what apply sets up](#what-apply-sets-up);
see the [desktop toolchain](docs/desktop-toolchain.md).

Each secret has one Bitwarden item, and apply renders every copy from it. To
rotate a secret, change its item and run `bw sync`. Then run
`workstation-update --refresh-secrets` on the workstation or `chezmoi apply` on
a desktop. The SSH key and the GitHub token have their own procedures, linked
from their sections.

## Desktop

On a stock Ubuntu 24.04 or later desktop or laptop, run this as your own user:

```bash
bash <(wget -qO- https://raw.githubusercontent.com/faviann/dotfiles/main/bootstrap.sh)
```

The command uses `wget` because a stock Ubuntu desktop has no `curl`. Do not
pipe the script into `bash`. `sudo` and Bitwarden prompt on the terminal, so
standard input must stay the terminal.

[`bootstrap.sh`](bootstrap.sh) runs these steps in order:

1. Install `git`, `curl`, `jq`, `gh`, and `unzip` with `apt-get`.
2. Install chezmoi in `~/.local/bin`, unless `chezmoi` is already on `PATH`.
3. Install the Bitwarden CLI in `~/.local/bin`, unless `bw` is already on
   `PATH`. The script uses Bitwarden's release binary, not the snap, so it also
   works in a container or in WSL.
4. Sign in to Bitwarden and unlock the vault. Apart from the `sudo` password,
   this is the one step that needs you: `bw` asks for your email, master
   password, and two-step login code.
   The session stays in the script's environment and ends with it.
5. Install Determinate Nix and load it into the script's environment, so apply
   finds `nix` without a new shell. On a machine without systemd, the script
   installs Nix without an init system and starts the Nix daemon itself.
6. Run `chezmoi init` for this repository, then `chezmoi apply`.

The script pins chezmoi, the Bitwarden CLI, and the Determinate Nix installer,
and checks each download against its SHA-256 sum. It stops with an error on the
`workstation` host, on a CPU other than x86_64, and when you run it as root.

Create the profile's [Bitwarden items](#machine-profiles) before you run the
command. If a step fails, fix the cause and run the same command again. It
skips each step that is already done. Apply runs on every run, and it changes
only what differs. After a container restart, run the command again to restart
the Nix daemon.

When apply finishes and standard input is a terminal, the script runs
`desktop-setup`, which walks through what only you can do. Open a new terminal
afterwards, so that your shell finds Nix and `~/.local/bin`. Without a terminal,
the script prints a reminder to run `desktop-setup` yourself.

`desktop-setup` checks each step, skips the ones that are done, and explains
and runs the rest. Answer `s` at any prompt to skip a step. It covers, in order:

1. Signing in to Tailscale with `tailscale up --operator=<your user> --accept-routes --accept-dns --shields-up`,
   and waiting for a work-tailnet admin to approve the device when it needs
   approval. See [Work tailnet on desktops](#work-tailnet-on-desktops).
2. Disabling the machine's Tailscale key expiry in the admin console.
3. Checking that the JES AI gateway answers over the tailnet. This step only
   reports; it fixes nothing.
4. `codex login`.
5. `claude auth login`, which only claude.ai artifacts need. The gateway works
   without it, and the step skips when `claude auth status` already succeeds.
6. `az login --use-device-code` for the work tenant, as in
   [Azure CLI login](#azure-cli-login).
7. `wifi-sync`, when the machine holds Wi-Fi networks that Bitwarden does not,
   as in [Bitwarden Wi-Fi items](#bitwarden-wi-fi-items).

It ends with a summary of each step as done, skipped, or failed, and exits 1
when a step failed. Rerun `desktop-setup` anytime to resume. It refuses to run
without a terminal and prints the steps instead.

To bootstrap from a branch, set `DOTFILES_REF` to the branch name and fetch the
script from the same branch:

```bash
DOTFILES_REF=<branch> bash <(wget -qO- https://raw.githubusercontent.com/faviann/dotfiles/<branch>/bootstrap.sh)
```

If the branch does not exist, the command prints nothing and exits without an
error, because `wget -qO-` hides the 404. Check the branch name.

`DOTFILES_REF` applies only to the first `chezmoi init`. When the chezmoi
source already exists, the script applies that checkout as it is. The script
stops when the existing source is not a complete clone of this repository, for
example another repository or a clone that was interrupted. Move the directory
aside, then run the command again.

## Workstation

The Ansible-managed `workstation` LXC comes with Determinate Nix and a
`workstation-setup` helper. `bootstrap.sh` refuses to run there. Run these
steps in order:

1. Install chezmoi and the Bitwarden CLI:

   ```bash
   sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin
   sudo snap install bw
   ```

2. Unlock Bitwarden. Keep the session token in your shell only, and do not
   paste or commit secrets:

   ```bash
   bw login                                  # first time only
   export BW_SESSION=$(bw unlock --raw)
   ```

3. Initialize and apply the dotfiles. The first checkout uses HTTPS, so the
   machine does not need an SSH key before chezmoi renders one from Bitwarden.
   Run apply as a separate command. Chezmoi reads its write mode at startup,
   before `init` generates the configuration, and the workstation needs the
   [in-place writes](docs/workstation/maintenance.md#in-place-writes) that the
   configuration sets:

   ```bash
   chezmoi init https://github.com/faviann/dotfiles.git
   chezmoi apply
   ```

4. Run the `workstation-setup` helper with Bitwarden still unlocked:

   ```bash
   workstation-setup
   ```

   It runs `chezmoi init/update`, applies the `#workstation` Home Manager
   flake, authenticates GitHub CLI from the `dotfiles/github-cli-token`
   Bitwarden item, and validates the expected tools. Home Manager installs the
   base tools, loads the user units, and hands off to `update-agent-tools` if
   any managed agent command is missing. This installs the
   [complete agent toolchain](docs/workstation/toolchain.md) without another
   package-discovery or Ansible step.

The bootstrap handoff is part of `workstation-setup`, not SSH login or a
background schedule.

For Collie's service-regeneration prerequisites and retry command, see
[recovery after an LXC rebuild](docs/runbooks/collie.md#recovery-after-an-lxc-rebuild).

## Azure CLI login

Every profile installs the Azure CLI.

Setup does not log in Azure CLI. There is no service principal, so agents act as
your own account. On a desktop, `desktop-setup` runs the login below. Log in
once; the session in `~/.azure` persists until it goes unused for about 90 days:

```bash
az login --use-device-code --tenant 800578c0-7c75-4fdd-97ee-87c266708d88
```

That is the work tenant, which holds `JES_Subscription` and
`Jungle_Subscription`. A tenant id is not a secret.

Pass `--tenant`: the device-login page's "Sign in to an organization" option
404s on `/common/oauth2/undefined`.

## What apply sets up

After apply, chezmoi writes `~/.ssh/id_ed25519`, `~/.ssh/id_ed25519.pub`,
`~/.ssh/known_hosts`, the
[Claude Code gateway](#bitwarden-claude-code-gateway-items) credentials in
`~/.config/claude/`, the
[artifact-server API key](#bitwarden-artifact-server-api-key-item), the
[OpenCode API key](#bitwarden-opencode-api-key-item), the
[GitHub token](#github-token) in `~/.npmrc`, the
[Ansible controller key pair](#bitwarden-ansible-controller-key-item) in
`~/.ansible/ssh/`, and the
[vault passphrase](#bitwarden-ansible-vault-passphrase-item) in
`~/.ansible/vault-pass`. The workstation also gets the
[Collie client CA](#bitwarden-collie-client-ca-item) in `~/.ansible/collie-ca/`.
Dotfiles pins GitHub's published Ed25519 SSH host key; it
does not scan the network during apply. A run-after script then switches the
chezmoi source repo origin to `git@github.com:faviann/dotfiles.git`.

On a desktop, the last apply script before the homelab tunnel switches the
`#desktop` Home Manager profile from the chezmoi source. The first switch
downloads Chromium and takes several minutes. A failed switch fails apply after
the other scripts have run, and the tunnel import waits for the next apply.
Without `nix` on `PATH`, the error names the bootstrap command. Fix the cause
and rerun the bootstrap command, or `chezmoi apply`, to retry the switch. After
a successful switch, apply reruns it only when `flake.lock`, `flake.nix`,
`home/`, or `packages/` change.

Apply also clones `faviann/skillset` for the agent skills and
`faviann/homelab-iac` into `~/repos/homelab-iac`. Both clones use HTTPS without
credentials, so both repositories must stay public. Once
`~/repos/homelab-iac` exists, apply never touches it, so update it yourself.
If the homelab-iac clone fails, apply prints a warning and the next apply
retries it.

On a desktop with a [WireGuard item](#bitwarden-wireguard-item), the last
apply script imports the homelab tunnel into NetworkManager.

On a desktop with [Wi-Fi items](#bitwarden-wi-fi-items), an apply script
ahead of the Home Manager switch adds each saved network to NetworkManager.

### Work tailnet on desktops

Once the temporary allowlist for the home IP ends, Claude Code reaches the
JES AI gateway only over the work tailnet, so every desktop runs Tailscale as
a normal system service. Apply installs `tailscale`
from Tailscale's apt repository for the release in `/etc/os-release`, then
keeps these preferences, and sets nothing else:

- `--operator=<your user>`, so you run `tailscale` without `sudo`.
- `--accept-routes`, which sends the work routes through the tailnet: the
  gatekeeper subnets `10.120.7.0/27` and `10.120.8.0/22`, the AI gateway at
  `135.119.134.202/32`, and two hosts behind the exit-node VM. All other
  traffic keeps its normal route, and no route overlaps the homelab ranges or
  the WireGuard tunnel.
- `--accept-dns`, which adds MagicDNS for `ts.net` names only. The tailnet sets
  no global resolver.
- `--shields-up`, so the laptop reaches work services and nothing reaches it.

Apply never sets an exit node. Signing in is a manual step that `desktop-setup`
walks you through, and apply prints it until you do it:

```bash
tailscale up --operator=<your user> --accept-routes --accept-dns --shields-up
```

Give `tailscale up` every flag. Before the first sign-in, a bare `tailscale up`
or `tailscale login` resets these preferences, and apply sets them again on its
next run. After `tailscale down`, apply stays silent. If `tailscaled` is not
running, apply fails and names `systemctl status tailscaled`. The
[workstation](docs/workstation/tailscale.md) runs its own userspace node.

Apply also logs `gh` in with the [GitHub token](#github-token). On a new
workstation, `gh` is not installed during the first apply, so
`workstation-setup` logs it in during
[step 4](#workstation).

Chezmoi also recovers agent skills on every profile. If `~/repos/skillset`
is absent, it clones `faviann/skillset` and initializes its pinned submodule
sources; it never updates an existing checkout or its sources. Skillset's
reconciler then links the skills selected in its `profiles/workstation.txt`
into the supported harnesses. When `~/.agents/.skillset/profile` is missing,
the hook passes `--profile workstation`, which makes the reconciler record
`workstation` there; skillset defines only that profile, so desktops use it
too. Skill reconciliation runs during `chezmoi apply`, never during shell
login.

## Bitwarden SSH Key Item

Create or maintain one Bitwarden item named:

```text
dotfiles/workstation-ssh-key
```

The item must contain:

- Notes: the private OpenSSH Ed25519 key for `~/.ssh/id_ed25519`
- Custom field `public_key`: the matching public key for `~/.ssh/id_ed25519.pub`

Keep the private key only in the item notes. Do not duplicate it into docs,
Ansible vars, shell history, or plaintext files. For later replacement, use the
[SSH key rotation procedure](docs/ssh-key-rotation.md).

## Bitwarden Ansible Controller Key Item

homelab-iac authenticates to managed hosts with `~/.ansible/ssh/proxmox_lxc`.
Every LXC in the fleet trusts this key, so a regenerated key would lock the
controller out. Keep it in one Bitwarden item named:

```text
dotfiles/proxmox-lxc-ssh-key
```

The item must contain:

- Notes: the private OpenSSH key for `~/.ansible/ssh/proxmox_lxc`
- Custom field `public_key`: the matching public key for
  `~/.ansible/ssh/proxmox_lxc.pub`

Check the rendered pair the same way as the workstation key, with
`~/.ansible/ssh/proxmox_lxc` in place of `~/.ssh/id_ed25519`.

## Bitwarden Ansible Vault Passphrase Item

homelab-iac decrypts its Ansible vault with `~/.ansible/vault-pass`. Chezmoi
renders the file from the Notes of one Bitwarden item:

```text
dotfiles/ansible-vault-pass
```

## Bitwarden Claude Code Gateway Items

Claude Code on every machine uses the JES AI gateway at
`https://ai-gateway.jungleservices.net`. Chezmoi sets `env.ANTHROPIC_BASE_URL`
in `~/.claude/settings.json` to match. On the workstation and desktops, chezmoi
renders two credentials that sub2api issued, each from the Notes of one
Bitwarden item.

- `dotfiles/sub2api-gateway-token`: the token Claude Code authenticates to the
  JES AI gateway with. Chezmoi writes it into `env.ANTHROPIC_CUSTOM_HEADERS`
  in `~/.claude/settings.json` and also renders it to
  `~/.config/claude/gateway-token`, which is the fallback for an
  `apiKeyHelper`.
- `dotfiles/sub2api-admin-key`: the JES AI gateway's admin API key, rendered
  to `~/.config/claude/gateway-admin-key`. The status line uses it to read
  each Claude account's 5-hour and weekly usage and hourly cost from the JES
  AI gateway's admin API.

Create both items before the first apply. Chezmoi sets only its own keys in
`~/.claude/settings.json` and leaves the rest of the file to Claude Code. When
the file already holds those values, apply leaves it as written. Claude Code
and Herdr write the file in their own key order, so their edits do not make
`chezmoi verify` fail.

For claude.ai artifacts, run `/login` once in Claude Code and choose "Claude
account with subscription" with the work account. If the Artifact tool is
missing, run one session with `DISABLE_TELEMETRY` unset to refresh the cached
feature flags.

Chezmoi also sets `allowedMcpServers` in `~/.claude/settings.json`, so Claude
Code loads only artifact-server and the claude.ai Claude Docs connector, which
reads Claude Docs links. Every other MCP server stays out until it is listed
there, including servers added with `claude mcp add`, plugin servers, and the
org's other claude.ai connectors. After a Claude Code update, run `claude mcp
list` and check that no other claude.ai connector appears.

## Bitwarden artifact-server API Key Item

Agents publish to artifact-server at `artifact-server.public.faviann.com` and
use its MCP server for comments and visibility. On the workstation and
desktops, chezmoi renders one API key from the Notes of one Bitwarden item:

```text
dotfiles/artifact-server-api-key
```

The key goes to `~/.agents/artifact-server/api-key`, and every consumer reads
that file when it connects:

- The `publish-artifact` skill reads its path from
  `~/.config/faviann-skills/artifact-server.json`.
- Claude Code and Codex run `artifact-server-mcp-headers`, which prints the
  `Authorization` header from the file.
- OpenCode and pi read the file from their MCP
  configuration.

Apply sets only the `artifact-server` server in `~/.claude.json` and the
`artifact_server` server in `~/.codex/config.toml`, plus the Codex
[agent defaults](docs/workstation/toolchain.md#agent-defaults), and owns
`~/.config/opencode/opencode.json` and
`~/.pi/agent/mcp.json`. Other servers
and other keys in those two files stay, as do keys of the artifact-server entry
such as Codex's `enabled`. The entry's competing auth keys are removed so the
helper is the only auth: Claude Code's `headers`, and Codex's
`bearer_token_env_var`, `http_headers`, and `env_http_headers`. When the
managed keys change, as on the first apply, apply rewrites
`~/.codex/config.toml` as sorted TOML and drops its comments.

`~/.claude.json` is not a chezmoi target, because the workstation bind-mounts
that one file and chezmoi cannot replace a mount point. The
`register-claude-mcp-server` apply script edits it in place with `jq` and keeps
its key order. When the entry is current, the script does not write the file.
Without `jq`, as on a new workstation's first apply before Home Manager, the
script skips the entry with a notice, and the next apply adds it.

A corrupt `~/.codex/config.toml` stops the whole apply with a `fromToml` error
that names the file. A corrupt `~/.claude.json` fails the apply script with an
error that names the file. The failure stops the scripts that sort after it,
`switch-chezmoi-origin-to-ssh` and, on desktops, `switch-home-manager`. Fix the
file, then run `chezmoi apply` again to finish them. If the script's write fails
midway, for example on a full disk, it keeps the complete new content in a
temporary file and the error names it. Copy that file over `~/.claude.json`.
OpenCode refuses to start while the key file is missing.

To rotate the key, put the new key in the item's Notes. Then, on each machine
with Bitwarden unlocked, run `bw sync` so the CLI sees the edit, and run
`workstation-update --refresh-secrets` on the workstation or `chezmoi apply` on
a desktop. The harnesses need no other change. Apply fails unless the Notes
hold one key of printable ASCII characters on one line.

## Bitwarden Tailscale Policy OAuth Item

An agent on the workstation edits the work tailnet's policy file through the
Tailscale API. It reads an OAuth client credential from one Bitwarden Login
item:

```text
dotfiles/tailscale-policy-oauth
```

The item must contain:

- Username: the Tailscale OAuth client ID
- Password: the OAuth client secret, which starts with `tskey-client-`

Only the workstation reads it, because only the workstation uses the work
tailnet. Apply fails until the item exists. It then writes two lines to
`~/.agents/tailscale-policy/oauth`, mode `0600` in a private directory:

```text
TS_OAUTH_CLIENT_ID=<client ID>
TS_OAUTH_CLIENT_SECRET=<client secret>
```

Apply fails, naming the item, if either field is empty or malformed. To rotate
the secret, change the item, run `bw sync`, then run
`workstation-update --refresh-secrets`.

## Bitwarden OpenCode API Key Item

OpenCode authenticates to its `opencode` provider with an API key. On the
workstation and desktops, chezmoi renders the key from the Notes of one
Bitwarden item:

```text
dotfiles/opencode-api-key
```

Apply sets the `opencode` entry of `~/.local/share/opencode/auth.json` to the
key and keeps every other entry, such as the logins OpenCode stores for other
providers. A key that `opencode auth login` stores for the `opencode` provider
is replaced on the next apply. Apply fails unless the Notes hold one key of
printable ASCII characters on one line.

To rotate the key, put the new key in the item's Notes. Then, on each machine
with Bitwarden unlocked, run `bw sync`, and run
`workstation-update --refresh-secrets` on the workstation or `chezmoi apply` on
a desktop.

## Bitwarden Collie Client CA Item

Traefik lets the phone reach `collie-mobile.admin.faviann.com` only with a
client certificate that the Collie client CA signed. On the workstation,
chezmoi renders the CA from one Bitwarden item, so the CA survives an LXC
rebuild:

```text
dotfiles/collie-ca
```

The item must contain:

- Notes: the PEM private key for `~/.ansible/collie-ca/ca.key`
- Custom field `certificate`: the PEM certificate for
  `~/.ansible/collie-ca/ca.crt`, with or without its line breaks. Bitwarden's
  apps drop line breaks from custom fields, and apply restores them.

Apply sets the directory to mode `700` and both files to mode `600`. Apply
fails unless the Notes hold a PEM private key with its line breaks and the
field holds a PEM certificate, so a malformed item cannot replace the only copy
of the CA. Chezmoi does not manage `ca.srl` or the
`phone.*` files. To regenerate them, follow "Reissue the phone certificate" in
homelab-iac's `stacks/portal/traefik3/README.md`.

After you create the item, and before the first apply that renders it, check
the item against the files on the workstation:

```bash
chezmoi verify ~/.ansible/collie-ca
```

Exit status 0 means the item matches the files. The command prints no file
contents. Do not use `chezmoi diff` for this check: it does not descend into
the directory, so it prints nothing even when the item differs.

To rotate the CA, follow "Rotate the CA" in homelab-iac's
`stacks/portal/traefik3/README.md`. It writes a new `ca.key` and `ca.crt` in
`~/.ansible/collie-ca/`. Put the key in the item's Notes and the certificate in
its `certificate` field, and run `bw sync` before the next
`workstation-update`. Otherwise that apply restores the old CA without asking,
and the new key is lost.

## Bitwarden WireGuard Item

A desktop reaches the homelab through the Firewalla's WireGuard server. Each
machine has its own Firewalla WireGuard profile, in one Bitwarden secure note
named after the machine's hostname:

```text
dotfiles/wireguard/<hostname>
```

The item must contain:

- Notes: the whole profile as the Firewalla app exports it, with one
  `[Interface]` section and one `[Peer]` section

The item is optional. Create it only for a desktop that needs the tunnel, such
as a laptop. Without it, apply prints a notice and continues, and the machine
gets no tunnel. The workstation never reads the item. Deleting the item does
not remove a connection that apply already imported. To remove it, run
`sudo nmcli connection delete wg-homelab`.

Apply imports the profile into NetworkManager as the `wg-homelab` connection.
NetworkManager starts the connection at once, at boot, and on every network.
Before the import, apply changes the profile in two ways, so the homelab is
reachable whatever the profile routes:

- It adds `10.1.0.0/18`, `10.0.0.0/24`, and `10.200.196.0/24` to the peer's
  `AllowedIPs`: the homelab, the `10.0.0.0/24` network, and the Firewalla's
  WireGuard clients, the same local ranges Traefik's `local-ip-restriction`
  allows. NetworkManager routes each range through the tunnel. Other traffic
  follows the profile: the Firewalla's default `AllowedIPs = 0.0.0.0/0` sends
  all traffic through the tunnel. Delete the profile's own `AllowedIPs` line
  from the item to keep everything else off the tunnel.
- It replaces the profile's `DNS` with `10.1.0.1`, for `faviann.vms` and
  `proxmox.lan` names only. With systemd-resolved, as on stock Ubuntu, other
  names use the DNS server of the network that the machine is on, even on a
  full tunnel. On untrusted Wi-Fi, that network's resolver sees every other
  name the machine looks up, which the Firewalla profile's own `DNS` would have
  kept inside the tunnel.

On a full tunnel, a profile that cannot connect cuts the machine's internet as
soon as NetworkManager starts it. Apply imports the tunnel last, so the other
apply steps finish first. To get internet back, run
`sudo nmcli connection down wg-homelab`. NetworkManager starts the connection
again at the next boot, so fix the item and run `chezmoi apply`, or delete the
connection.

At home on the homelab LAN, the `10.1.0.0/18` route still sends homelab traffic
through the tunnel. Whether that works depends on the Firewalla accepting a
tunnel from inside its own LAN on its public endpoint, which is unproven. Run
the first apply with a new item at home. If the homelab is then unreachable,
`sudo nmcli connection down wg-homelab` restores it.

The import needs root, so apply runs `sudo nmcli`, and `sudo` can ask for your
password. Apply gives the profile to NetworkManager in a file that only you can
read, and deletes the file after the import. NetworkManager keeps the private
key in a root-only file.

Apply imports the profile again only when the item changes or the connection
it imported last no longer uses the `wg-homelab` interface. Renaming that
connection in the GUI does not trigger an import. Before an import, apply
deletes every connection on that interface, including one renamed in the GUI
or created by hand. If the Notes do
not hold one `[Interface]` and one `[Peer]` section, apply fails and keeps the
old connection. If NetworkManager rejects the new profile, apply fails after
it removes the old connection. Fix the item and run `chezmoi apply` again.

To rotate the key, create a new profile for the machine on the Firewalla, put
it in the item's Notes, and run `bw sync` and `chezmoi apply`.

To check the connection and the DNS routing, run:

```bash
nmcli -f connection.autoconnect,ipv4.dns,ipv4.dns-search connection show wg-homelab
resolvectl status wg-homelab
```

## Bitwarden Wi-Fi Items

Bitwarden is the only store of Wi-Fi passwords. Each network you choose to
save is one Bitwarden login item, and every desktop gets all of them on
`chezmoi apply`. Nothing reaches Bitwarden unless you decide it, with
`wifi-sync`, and apply never forgets a network you joined.

Name the item after the network, with the exact SSID after the prefix:

```text
dotfiles/wifi/<SSID>
```

The item must contain:

- Username: the SSID
- Password: the network's password, empty for an open network
- Custom field `key_mgmt`: `wpa-psk` (the default when there is a password),
  `sae` for a WPA3-only network, or `none` for an open network
- Optional custom field `hidden`: `true` for a hidden network

Enterprise networks (WPA-EAP and 802.1X) are out of scope. Add them to
NetworkManager by hand. Names are matched exactly, and two items with one name
fail apply.

### Apply

For each item, apply writes a NetworkManager profile for the network. It adds
the password to the profile through a file that only you can read, so the
password never appears on a command line or in output. Apply installs the
profile as `/etc/NetworkManager/system-connections/dotfiles-wifi-<item id>.nmconnection`,
owned by root with mode 0600, and loads it. It then deletes any other Wi-Fi
profile for the same SSID, such as one the GNOME settings created earlier with
an old password. If the load fails, apply fails and the next apply retries.

Apply imports an item again only when the item's revision date changes or the
profile is gone. It records the last imported revision of each item in
`~/.local/state/import-wifi-networks/imported`. The file holds no password and no
hash of one.

Deleting an item does not remove its profile. To remove one, run
`sudo nmcli connection delete id <SSID>`.

At the end, apply prints one line naming the Wi-Fi networks on the machine that
have no item and that you have not chosen to keep local. It never asks a
question.

### wifi-sync

`wifi-sync` asks about each Wi-Fi network on the machine that has no item:

```bash
wifi-sync
```

For each one, choose:

- `s`, save: create the Bitwarden item from the password NetworkManager holds.
  The next apply replaces the machine's profile with the one apply manages.
- `k`, keep local only: remember the SSID in
  `~/.local/state/wifi-sync/keep-local` and never ask again on this machine.
- `f`, forget: delete the profile on this machine.
- `l`, later: change nothing.

Enterprise and other networks that `wifi-sync` cannot manage offer only keep
local and later. If NetworkManager does not hold a network's password, because
the desktop keyring does, `wifi-sync` cannot save it. For a network that has an
item, `wifi-sync` also offers to update the item when this machine's password
differs. It skips that offer when the item is newer than the last import, since
the next apply then brings the machine up to date.

`wifi-sync` needs a terminal and unlocks Bitwarden itself when the vault is
locked. It needs only `bash`, `jq`, `bw`, `nmcli`, and `sudo`, so you can run it
on a machine that has not applied these dotfiles, for example before you
reinstall it:

```bash
bash <(wget -qO- https://raw.githubusercontent.com/faviann/dotfiles/main/dot_local/bin/executable_wifi-sync)
```

### A new machine

The Ubuntu installer and the first boot still need one network that you join by
hand. After the first apply, every saved network is there. Save the networks of a
machine you are about to reinstall first, by running `wifi-sync` on it.

## GitHub Registration

Register the same public key in GitHub twice:

- Settings -> SSH and GPG keys -> New SSH key -> Authentication Key
- Settings -> SSH and GPG keys -> New SSH key -> Signing Key

This gives the workstation one stable SSH identity for both Git authentication
and commit signing.

## Lightweight Verification

Check that the rendered public key matches the private key without printing the
private key:

```bash
diff -u \
  <(awk 'NF >= 2 { print $1 " " $2; exit }' ~/.ssh/id_ed25519.pub) \
  <(ssh-keygen -y -f ~/.ssh/id_ed25519 | awk 'NF >= 2 { print $1 " " $2; exit }')
```

No output means the key pair matches.

Check GitHub SSH auth:

```bash
ssh -T git@github.com
```

GitHub should identify the account and report that shell access is not provided.

## GitHub Token

On the workstation and desktops, HTTPS git and `gh` use one classic personal
access token. Its Bitwarden item is `dotfiles/github-cli-token`, with the token
in Notes. Its live copies are `gh`'s own login and an owner-only
`~/.npmrc`. Git reaches it through `gh auth git-credential`. npm reads it from
`~/.npmrc` to install `@thecompanylive` packages, such as the Jungle engine,
from GitHub Packages; each project's own `.npmrc` maps the scope to
`https://npm.pkg.github.com`. Apply replaces any line added to `~/.npmrc` by
hand or by `npm login`. On every profile, `chezmoi apply` logs `gh` in with
the token when Bitwarden is unlocked and `gh` does not already hold it. A
failed login prints a warning and does not fail the apply. On a new
workstation, `gh` is not installed during the first apply, so the login in
`workstation-setup` covers bootstrap.

Create the token with an expiration date and these scopes:

- `repo`, with all of its sub-scopes
- `workflow`
- `write:packages`, which includes the `read:packages` that npm needs
- `read:org`, under `admin:org`; `gh` refuses to log in without it

If the organization enforces SAML single sign-on, authorize the token for it
under **Configure SSO**.

A classic token reaches every repository the account can, in the personal
account and in every organization. Fine-grained tokens can be narrower, but
each covers a single resource owner, cannot open a pull request from a
personal fork into a private organization repository, and cannot use GitHub
Packages. One classic token keeps both owners, fork pull requests, and
packages on one credential.

### Rotation and expiry

To replace the token, create the new token on GitHub and run:

```bash
github-token rotate
```

The command reads the token from standard input, without echoing it on a
terminal. It needs an unlocked Bitwarden session. It checks the token with
GitHub, refuses a token without an expiration date, writes the token to the
item's Notes, syncs Bitwarden, logs `gh` in with it, and applies `~/.npmrc`. An invalid token
leaves Bitwarden unchanged.

The other machines pick up the new token, for `gh` and npm, on their next
apply with Bitwarden unlocked. On each one, run `bw sync`, then run
`workstation-update --refresh-secrets` on the workstation or `chezmoi apply` on
a desktop.

At the end of every run, `workstation-update` runs
`github-token check-expiry`. This prints a warning when the token expires
within 7 days or GitHub rejects it. The warning never fails the update.

## Day-to-Day Updates

After bootstrap, use `workstation-update` for routine maintenance on the
workstation. See the canonical
[workstation maintenance guidance](docs/workstation/maintenance.md) for source
guards, Bitwarden sessions, and failure recovery. Desktops use
`chezmoi update`, and `update-agent-tools` for the agent toolchain. A desktop
set up before the `desktop` Home Manager profile existed needs Nix before its
next `chezmoi update`. Run the [bootstrap command](#desktop) once to install it.

## Clone ServerManagementScripts

On the managed `workstation` LXC, run `workstation-setup` before this step so
Home Manager has installed `uv`. The vault passphrase is written by chezmoi
from Bitwarden before this step.

```bash
git clone git@github.com:faviann/ServerManagementScripts.git
cd ServerManagementScripts
./setup.sh
```

## Lifecycle Playbooks on the Workstation

Lifecycle playbooks exclude the host they run on. To apply them to the
workstation from the workstation, run this from a homelab-iac checkout:

```bash
./run.sh --include-controller
```

It applies the workstation's non-interrupting changes in place. Host-config
reconciliation, the package upgrade, and the reboot wait for the bootstrap
node's nightly run, or for its recipe in homelab-iac `docs/bootstrap-node.md`.
See homelab-iac's
[Deploying](https://github.com/faviann/homelab-iac/blob/main/docs/workstation-persistent-state.md#deploying)
for details.
