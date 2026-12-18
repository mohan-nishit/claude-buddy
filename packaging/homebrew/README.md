# Homebrew cask

`claude-buddy.rb` is a template for a [Homebrew cask](https://docs.brew.sh/Cask-Cookbook). Each run of the release workflow fills it in for that release (version, sha256 of the zip, and this repository's `owner/name`), prints the result in the run's summary, under **Homebrew cask**, and, when the `HOMEBREW_TAP_GITHUB_TOKEN` secret is set, commits it to `<owner>/homebrew-tap` as `Casks/claude-buddy.rb`. Prereleases don't update the tap.

The secret is a fine-grained GitHub token with **Contents: read and write** on the tap repository only (the workflow's own token can't push to another repository):

```sh
gh secret set HOMEBREW_TAP_GITHUB_TOKEN -R <owner>/claude-buddy
```

To publish it, keep it in a tap: a GitHub repository named `homebrew-<something>`, for example `<owner>/homebrew-tap`, with the cask at `Casks/claude-buddy.rb`.

1. Create the tap repository once (`brew tap-new <owner>/tap` makes one locally, with CI; push it to GitHub).
2. Set the `HOMEBREW_TAP_GITHUB_TOKEN` secret (above), and each release updates the tap. Without it, copy the filled-in cask from the release run's summary to `Casks/claude-buddy.rb` in the tap, and commit.
3. Check it: `brew audit --cask --online <owner>/tap/claude-buddy` and `brew install --cask <owner>/tap/claude-buddy`.

Users then install with:

```sh
brew install --cask <owner>/tap/claude-buddy
```

Homebrew expects casks to be signed and notarized: without the signing secrets (see [Releasing](../../CONTRIBUTING.md#releasing)) macOS still blocks the first launch of a cask-installed app, as it does for the zip.
