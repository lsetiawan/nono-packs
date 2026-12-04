# claude-untrusted

nono profile for running Claude Code on repositories you don't trust: code you
just cloned, a dependency you're auditing, a pull request from a stranger.

It starts from nono's `default` profile and assumes anything in the working
directory is hostile. The working directory is the only place the sandbox can
write to besides its own private Claude config.

## What it does

- **Isolated Claude config.** Claude Code runs with
  `CLAUDE_CONFIG_DIR=~/.claude-untrusted`. Your real `~/.claude` and
  `~/.claude.json` are denied, so code in the sandbox can't read your
  transcripts, memory or settings, or plant hooks that run later outside the
  sandbox. Your plugins, skills and MCP servers aren't loaded.
- **No keychain.** Nothing grants or bypasses `~/Library/Keychains`, so nono's
  required `deny_keychains_macos` group applies.
- **No host credentials.** On top of nono's required deny groups (`~/.ssh`,
  `~/.aws`, shell configs and so on), `~/.config/gh` is denied, and Git's
  global config is replaced with `/dev/null`.
- **Sandboxed OAuth login.** Claude Code's login runs through nono's
  [sandboxed OAuth login]: the sandbox only ever stores placeholder tokens, and
  nono adds the real ones to requests to Anthropic.
- **Anthropic-only network.** Outbound traffic is limited to
  `api.anthropic.com`, `claude.ai`, `claude.com` and `platform.claude.com`.
  Direct connections and DNS lookups are blocked.
- **Git can clone from GitHub and GitLab.** `git` runs in its own nono
  command sandbox, the only process that can reach `github.com` and
  `gitlab.com`. Claude, `curl`, `node` and everything else stay on the
  Anthropic-only allowlist. That sandbox can only touch the working directory
  and the private temp directory, sees a minimal environment, and ignores
  your global and system Git config. Any `git` call with `push`, `send-pack`
  or `send-email` as an argument is refused.
- **Scrubbed environment.** Only what Claude Code needs for paths, locale and
  the terminal reaches the sandbox. Names that look like secrets (`*TOKEN*`,
  `*KEY*`, `*SECRET*` and so on) are stripped even if allowed.
- **Private temp directory.** Everything inside `/private/tmp` and
  `/private/var/folders` is denied; `TMPDIR` points at
  `~/.claude-untrusted/tmp`.
- **No localhost or app launching.** `open_urls` excludes localhost, and
  LaunchServices isn't enabled.
- **Toolchains are read-only.** Homebrew, the system, and the `node_runtime`
  and `python_runtime` groups (nvm, fnm, pnpm, pyenv, uv, conda) can be read
  but not written.

## Trade-offs

- **Cloning is a way out for data.** Code in the sandbox can run `git` with
  a URL it builds, so it could encode data in a request to a GitHub or GitLab
  path it controls. Public clones only: no credentials reach `git`, and
  terminal prompts are disabled, so private repositories fail.
- **No installs inside the sandbox.** npm and PyPI are blocked. Add a host
  for one session with `--allow-domain`. Every host you add is a way out for
  data.
- **`/private/tmp` names are visible.** The sandbox can list the top level
  of `/private/tmp`, though not read anything in it. nono puts the `git`
  shim there, so the whole directory can't be denied.
- **Noisy `git` output.** `/usr/bin/git` prints `couldn't create cache file
  ... xcrun_db` because xcrun's cache in `/var/folders` is denied. It's
  harmless.
- **Bare `mktemp` fails.** macOS ignores `TMPDIR` for it, and the system temp
  directories are denied.
- **Separate login.** `~/.claude-untrusted` has its own login; run `/login`
  once inside the sandbox. The browser may not open by itself and the
  localhost callback is blocked, so copy the URL and paste the code back.
- **The working directory is writable.** A repository can ship its own
  `.claude/settings.json` and hooks. Don't open anything cloned for this
  profile with an unsandboxed `claude`.

## Usage

Requires nono 0.81.0 or later, on macOS.

```sh
nono pull lsetiawan/claude-untrusted
cd path/to/untrusted-repo
nono run --profile lsetiawan/claude-untrusted --allow-cwd -- claude
```

Then run `/login` once.

To have Claude fetch the repository itself, start in an empty directory and
ask it to clone:

```sh
mkdir -p ~/untrusted && cd ~/untrusted
nono run --profile lsetiawan/claude-untrusted --allow-cwd -- claude
# then: "clone https://github.com/owner/repo and review it"
```

`git clone`, `fetch`, `pull` and `ls-remote` work against public
repositories on `github.com` and `gitlab.com`. Clones land in the working
directory; `git` can't write anywhere else.

To add tools from your own setup, extend the pack in a local profile instead
of editing it, for example `~/.config/nono/profiles/untrusted-local.json`:

```json
{
  "extends": "lsetiawan/claude-untrusted",
  "meta": { "name": "untrusted-local" },
  "filesystem": { "read": ["$HOME/.pixi"] }
}
```

The same works for Git hosts. Domains you add here reach only `git`, and the
pack's `push` refusal still applies:

```json
{
  "extends": "lsetiawan/claude-untrusted",
  "meta": { "name": "untrusted-local" },
  "command_policies": {
    "commands": {
      "git": {
        "from": {
          "session": {
            "sandbox": { "network": { "allow_domain": ["codeberg.org"] } }
          }
        }
      }
    }
  }
}
```

`bin/ensure-dirs.sh` runs on the host before each session. It creates
`~/.claude-untrusted` and its `tmp` directory with mode 700, and refuses to
continue if either is a symlink or isn't owned by you.

## License

Apache License 2.0. See [LICENSE].

The OAuth capture configuration in `policy.json` is adapted from nono's
documentation and [hackebrot/claude-hardened] (both Apache-2.0).

[sandboxed OAuth login]: https://nono.sh/docs/cli/features/sandboxed-oauth-logins
[hackebrot/claude-hardened]: https://github.com/hackebrot/nono-packs/tree/main/claude-hardened
[LICENSE]: LICENSE
