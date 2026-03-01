# macOS setup script

Re-runnable setup script for a new Mac with sections:

1. macOS defaults/overrides
2. Homebrew installation/update
3. packages/tools/utilities via Homebrew
4. AI CLI installations (`codex`, `claude`, `opencode`, `pi`) via `npm`
5. dotfiles/config setup with `stow` from your GitHub repo

## Files

- `setup-mac.sh`: main bootstrap script

## Configure

Edit the package arrays inside `setup-mac.sh`:

- `BREW_FORMULAE=(...)`
- `BREW_CASKS=(...)`
- `NPM_GLOBAL_PACKAGES=(...)`

Set your dotfiles repo at runtime (recommended):

```bash
DOTFILES_REPO="https://github.com/pratik-m/dotfiles.git" \
DOTFILES_BRANCH="main" \
bash setup-mac.sh --overwrite-dotfiles
```

By default, dotfiles sync/stow is skipped unless `--overwrite-dotfiles` is passed.

## Run locally

```bash
bash setup-mac.sh
```

Enable dotfiles sync/stow for a run:

```bash
bash setup-mac.sh --overwrite-dotfiles
```

## Run via curl from GitHub

After pushing this repo to GitHub, run:

```bash
curl -fsSL https://raw.githubusercontent.com/pratik-m/mac-bootstrap-script/main/setup-mac.sh | \
DOTFILES_REPO="https://github.com/pratik-m/dotfiles.git" bash
```

Enable dotfiles sync/stow in curl mode:

```bash
curl -fsSL https://raw.githubusercontent.com/pratik-m/mac-bootstrap-script/main/setup-mac.sh | \
bash -s -- --overwrite-dotfiles
```

If your default branch is not `main`, replace it in the URL.

## Notes

- The script is idempotent and safe to run repeatedly.
- It exits early if Xcode Command Line Tools are missing.
- It applies `stow` on each top-level directory in your dotfiles repo.
