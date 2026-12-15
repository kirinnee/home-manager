# Secrets: moving to a new machine

Goal: when the machine changes, nobody has to re-figure out where every credential lives.

This repo is **public**. Only names, paths and encrypted values appear here. Never paste a value into this file.

## The three places a credential can live

| Tier | What | Restored by |
| --- | --- | --- |
| 1. `secrets.enc.yaml` (already existed) | `~/.secrets` env vars, gh tokens, gws client + credentials, SSH keys, GPG keys, OCI, Obsidian sync, nix token, box cloud + backup | `hms` (the `load-secrets` module), unchanged |
| 2. `secrets/ops.sops.yaml` (new) | `fy secret` values and a few file credentials that tier 1 does not hold | `scripts/secrets-restore.sh` |
| 3. Re-login | OAuth and browser logins that expire or rotate, so storing them is pointless | the commands in the checklist below |

The one thing outside all three is the **age private key** (next section).

## The age private key

Both sops files are encrypted to one age recipient. Lose the key and everything in tiers 1 and 2 is unreadable.

- **Where it lives today:** `~/.config/sops/age/keys.txt` (mode 600). Its public half is the `age:` line in `.sops.yaml`.
- **Where to keep a copy:** your password manager, as a secure note or attachment. Not in git, not in sops.
- **Second key:** `~/.config/sops/age/durian-cloud.txt` is a different age key (used by the durian-cloud repo, not this one). Keep it in the password manager too.
- **Put it back on a new machine:**
  1. `mkdir -p ~/.config/sops/age && chmod 700 ~/.config/sops/age`
  2. Paste the key into `~/.config/sops/age/keys.txt` and `chmod 600` it.
  3. Check it is the right one: `age-keygen -y ~/.config/sops/age/keys.txt` must print the same `age1...` recipient as in `.sops.yaml`.

## Inventory

"Rotates" means the value changes on its own; storing it would only store a stale copy.

### A. `fy secret` values (daemon secret store; no export exists by design)

36 names today. Consumers marked **?** were not found referenced in `~/.ferretry/config`, the vault or this repo: they are used on demand through `fy secret use`.

| Names | Used by | Lives today | Class | Restore step |
| --- | --- | --- | --- | --- |
| `ZAI_API_KEY_A`, `ZAI_API_KEY_B` | Ferretry logins `glm-a`, `glm-b` | fy store, and `secrets.enc.yaml` `.env` | sops (tier 1) | `secrets-restore.sh` reads them from `secrets.enc.yaml` |
| `MINIMAX_API_KEY` | Ferretry login `mm` | fy store, and `secrets.enc.yaml` `.env` | sops (tier 1) | same |
| `DEEPSEEK_API_KEY` | Ferretry login `deepseek` | fy store, and `secrets.enc.yaml` `.env` | sops (tier 1) | same |
| `GROQ_API_KEY` | Ferretry voice cleanup (`voice.yaml` provider `groq`) **?** | fy store, and `secrets.enc.yaml` `.env` | sops (tier 1) | same |
| `MINIMAX_AUDIO_KEY`, `MINIMAX_GROUP_ID` | MiniMax audio **?** | fy store | sops (tier 2) | `secrets-restore.sh` |
| `FAL_KEY` | fal.ai **?** | fy store | sops (tier 2) | same |
| `JEV_API_KEY` | Warden `jev` layer **?** | fy store | sops (tier 2) | same |
| `PROXY_USER`, `PROXY_PASSWORD` | `machine.yaml` `browserProxy` | fy store | sops (tier 2) | same |
| `PLAID_CLIENT_ID`, `PLAID_SECRET` | Plaid (finance) **?** | fy store | sops (tier 2) | same |
| `STUDIO_AGENT_ID`, `STUDIO_AGENT_SECRET` | MCP component `durian-studio` | fy store | sops (tier 2) | same |
| `STUDIO_ACCOUNT_KEK_V1`, `STUDIO_WORKER_KEY_A`, `STUDIO_WORKER_KEY_B`, `STUDIO_CF_ACCESS_TOKEN` | Durian Studio **?** | fy store | sops (tier 2) | same |
| `AWS_SPIKE_ACCESS_KEY_ID`, `AWS_SPIKE_SECRET_ACCESS_KEY` | cloud spike account **?** | fy store | sops (tier 2) | same |
| `AIVEN_SPIKE_TOKEN`, `DO_SPIKE_API_TOKEN`, `NEON_SPIKE_API_KEY`, `PLANETSCALE_SPIKE_TOKEN`, `PLANETSCALE_SPIKE_TOKEN_ID`, `REDISCLOUD_SPIKE_ACCOUNT_KEY`, `REDISCLOUD_SPIKE_USER_KEY`, `TIGRIS_SPIKE_ACCESS_KEY_ID`, `TIGRIS_SPIKE_SECRET_ACCESS_KEY`, `UPSTASH_SPIKE_API_KEY`, `UPSTASH_SPIKE_EMAIL`, `CLOUDFLARE_SPIKE_DNS_TOKEN`, `VERCEL_POC_TOKEN` | cloud spike / POC accounts (set 11-12 Nov 2026) **?** | fy store | sops (tier 2) | same |
| `OCBC_PDF`, `HSBC_SG_CARD_PDF` | statement PDF passwords, read by `Meta/EA/bin/unlock-pdf.sh` | **not set yet** | sops (tier 2), placeholder only | set once with `fy secret set NAME` after you have them, then capture |
| `MCP_MOBBIN_..._ACCESS` | Ferretry MCP component `mobbin` | fy store, **rotates daily** | re-login | Ferretry app: Components, `mobbin`, Sign in |
| `MCP_SLACK_..._ACCESS` | Ferretry MCP component `slack` | fy store, **rotates daily** | re-login | Ferretry app: Components, `slack`, Sign in |

Totals: 36 names today. 29 of them are in `ops.sops.yaml`, 5 are restored from `secrets.enc.yaml`, 2 are re-login. The ops file also holds placeholders for the 2 statement PDF passwords, so it has 31 fy entries.

### B. Credential files and env on disk

| Credential | Used by | Lives today | Class | Restore step |
| --- | --- | --- | --- | --- |
| `~/.secrets` (27 env vars: `CU_API_TOKEN`, Cloudflare, Grafana, `RECLAIM_API_KEY`, `PAGERDUTY_API_TOKEN`, `MONARCH_EMAIL`/`MONARCH_PASSWORD`, LLM provider keys, `LOGE_CLAUDE_*_TOKEN`, ...) | `cup`, `mmoney`, Reclaim, PagerDuty, Grafana, shell | `~/.secrets`, generated from `secrets.enc.yaml` `.env` | sops (tier 1) | `hms` |
| `~/.secrets.local` (`OKTA_PASSWORD`) | `loctl` Okta login | file | sops (tier 2) id `secrets_local` | `secrets-restore.sh` |
| gh tokens (4 accounts) | `gh` | `~/.config/gh/hosts.yml` | sops (tier 1) | `hms` seeds `hosts.yml` if absent |
| gws `client_secret.json` + `credentials.json` (`per`, `lo`) | `gws-per`, `gws-lo` | `~/.config/gws-<acct>/` | sops (tier 1) | `hms` |
| gws `token_cache.json`, `.encryption_key` | gws internal cache | `~/.config/gws-<acct>/` | not stored (cache, regenerated) | nothing |
| `~/.config/gws-per/health-token.json` | `Meta/EA/bin/health.ts` | file | sops (tier 2) id `gws_per_health_token` | `secrets-restore.sh`; if revoked, see `Meta/EA/Google Health.md` |
| SSH keys `vungle`, `kirin`, `adelphi`, `durian` | git, ssh | `~/.ssh/` | sops (tier 1) | `hms` |
| SSH key `pebox2` | ssh to pebox2 | `~/.ssh/id_ed25519_pebox2` | sops (tier 2) id `ssh_pebox2` | `secrets-restore.sh`; public key: `ssh-keygen -y -f ~/.ssh/id_ed25519_pebox2` |
| GPG keys (4) | git signing | `~/.gnupg` | sops (tier 1) | `hms` |
| OCI work API key + profile | `oci` | `~/.oci/` | sops (tier 1) | `hms` |
| Obsidian sync `auth_token` + `e2e_password` | `ob` headless sync | `~/.config/obsidian-headless/` | sops (tier 1) | `hms` |
| nix `access-tokens` | nix | `~/nix.conf` | sops (tier 1) | `hms` |
| box cloud (AWS, DigitalOcean, OCI), restic, R2 | `scripts/box/*` | `secrets.enc.yaml` only | sops (tier 1) | `hms` |
| Cloudflare tunnel creds (2 JSON files) | `cloudflared` (`ferretry-mcp.yml` names the first, hostname `ferretry.atomi.cloud`) | `~/.cloudflared/<tunnel-id>.json` | sops (tier 2) ids `cloudflared_tunnel_ferretry`, `cloudflared_tunnel_2` | `secrets-restore.sh` |
| `~/.cloudflared/cert.pem` | `cloudflared tunnel` admin | file | sops (tier 2) id `cloudflared_cert` | `secrets-restore.sh`, or `cloudflared tunnel login` |
| `~/.mmoney/session.pickle` | `mmoney` | file | sops (tier 2) id `mmoney_session`; re-login is the fallback | `secrets-restore.sh` |

Ids in tier 2 map to paths in `secrets/ops-files.conf`. Add a line there to carry another file.

### C. Re-login only (not stored in sops)

| Credential | Used by | Lives today | Why not sops | Restore command |
| --- | --- | --- | --- | --- |
| Claude Code login | `claude` CLI | `~/.claude/.credentials.json` | OAuth, rotates | run `claude`, then `/login` |
| Codex login | `codex` CLI | `~/.codex/auth.json` | OAuth, rotates | `codex login` |
| Ferretry logins (13): `claude`, `claude-2`, `claude-3`, `claude-4`, `claude-atomi`, `claude-liftoff`, `claude-you`, `codex`, `codex-atomi`, `codex-ernest`, `codex-kirin`, `codex-loai`, `codex-personal` | Ferretry runtimes | `~/.ferretry/fleet/credentials/<id>/` | OAuth, rotates | `fy credential signin <id>` for each, then `fy credential check <id>` |
| Ferretry env logins `glm-a`, `glm-b`, `deepseek`, `mm` | Ferretry runtimes | `~/.ferretry/config/logins/*.yaml` (only `${secret:NAME}` references) | not a login: the key is in section A | `secrets-restore.sh`, then `fy credential test <id>` |
| `loctl` (kube, AWS profiles `vungle2-*`, Okta) | `loctl ops ...`, `loctl qa ...` | `~/.aws/credentials`, `~/.kube/*`, `~/.loctl/config.yaml` | minted by Okta, expire | `loctl ops setup`, then `loctl ops auth` (and the same with `qa`); password is `OKTA_PASSWORD` from `~/.secrets.local` |
| Okta device registration | `loctl`, Okta AWS login | `~/.okta_aws_registered_authenticators` | **may hold factor/TOTP material: never copy** | re-register during `loctl ops auth` |
| `gcloud` | `gcloud` | `~/.config/gcloud/` | OAuth | `gcloud auth login` |
| Bitwarden CLI | `bw` | `~/.config/Bitwarden CLI/data.json` | session | `bw login` |
| Infisical CLI | `infisical` | `~/.infisical/` | session | `infisical login` |
| Atlassian CLI | `acli` | no config on this box (never logged in here) | OAuth | `acli jira auth login` (not verified: `acli` fails in this sandbox) |
| Google (gws) after revocation | `gws-per`, `gws-lo` | n/a | OAuth, `per` expires every 7 days while the OAuth app is in Testing | `gws-per auth login --services drive,gmail,calendar,docs,sheets` with the SSH tunnel in `Meta/EA/Google Auth Recovery.md` |
| Monarch MFA device (if the saved session dies) | `mmoney` | n/a | MFA | the browser `deviceUUID` flow: `mmoney auth login ... --device-uuid ... --no-interactive` |
| Ferretry shared-browser sessions (Okta, Expensify, Forma, Monarch, banks, ...) | the `expensify-claim`, `forma-claim` skills etc. | `~/.ferretry/browser/profile` | browser cookies | sign in again in the shared browser; you type passwords, never the agent |
| claude.ai connectors (Gmail, Google Drive, Atlassian, Claude Docs) | Claude sessions | your claude.ai account, not this box | account-level OAuth | claude.ai, Settings, Connectors, reconnect |
| Beeper | `mcp__beeper__*` tools | the Beeper app on your laptop, not this box | app login | sign in in the Beeper app |

Totals: 17 re-login items: the 2 MCP tokens in section A plus the 15 rows above (the env-logins row only points back to section A).

## New-machine checklist

Do these in order.

1. **Age key.** Put `keys.txt` (and `durian-cloud.txt` if you use it) back from the password manager. See "The age private key" above, including the `age-keygen -y` check.
2. **Clone and activate this repo.** `git clone https://github.com/kirinnee/home-manager ~/.config/home-manager`, then `hms`. This restores tier 1 (`~/.secrets`, SSH, GPG, gh, gws, OCI, Obsidian).
3. **Install and start Ferretry**, so `fy` works.
4. **Restore tier 2.**
   ```bash
   cd ~/.config/home-manager
   scripts/secrets-restore.sh --dry-run   # names and paths only, no key needed
   scripts/secrets-restore.sh             # fy secrets + files
   ```
   It skips anything still `TODO` and lists what is missing. It never overwrites an existing fy secret or file unless you pass `--force`.
5. **Re-login, in this order** (section C):
   1. `fy credential signin <id>` for each Ferretry login, then `fy credential test <id>` for `glm-a`, `glm-b`, `deepseek`, `mm`.
   2. `claude` then `/login`; `codex login`.
   3. `loctl ops setup`, `loctl ops auth`, then the `qa` equivalents.
   4. `gcloud auth login`; `bw login`; `infisical login`; `acli jira auth login`.
   5. In Ferretry: sign in the `mobbin` and `slack` MCP components.
   6. In the Ferretry shared browser: Okta, Expensify, Forma, Monarch.
   7. Reconnect the claude.ai connectors; sign in to Beeper on the laptop.
6. **Verify.** `fy secret ls` shows the names, `gh auth status`, `gws-per auth status`, `gws-lo auth status`, `cup spaces`, `fy credential check <id>`.

## Keeping it current (old machine)

```bash
cd ~/.config/home-manager
scripts/secrets-capture.sh --dry-run   # what would be captured
scripts/secrets-capture.sh             # files go in automatically; sops edit opens for fy values
git add secrets/ops.sops.yaml && git commit && git push
```

`fy secret` has no export, so each fy value is typed once into `sops edit` (replace `TODO`). Leave `TODO` for any value you do not have: restore skips it and lists it.

## Deliberately not stored

- **TOTP / 2FA seeds.** Never. Re-enrol the factor on the new machine.
- Token caches and anything that rotates: `token_cache.json`, `~/.aws/credentials`, kube tokens, `MCP_*_ACCESS`, Docker `.token_seed`.
- `~/.okta_aws_registered_authenticators` and the `~/.okta_aws_login_config.bak.*` files (the `.bak.mfa` and `.bak.totp` names suggest factor details). Do not copy them.

## Needs your decision

- `~/.infisical/secrets-backup/` holds **3 plaintext Infisical exports** (about 25 KB, three projects). They are not in sops. Either capture them (add lines to `secrets/ops-files.conf`) or delete them once you are sure the data lives elsewhere.
- `cloudflared_tunnel_2` (tunnel `85c12f96-...`) is not referenced by any config file found here. Keep or drop it.
- The consumers marked **?** in section A could not be confirmed from config. If one is dead, remove it from `secrets/ops.sops.yaml` with `sops edit`.
- `acli` could not be run here, so its login command is unverified.
- The Ferretry `slack` MCP component points at a local bridge (`127.0.0.1:37373`); what serves it was not found.
