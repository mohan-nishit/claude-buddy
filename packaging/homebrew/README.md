# Homebrew cask

`claude-buddy.rb` is a template for a [Homebrew cask](https://docs.brew.sh/Cask-Cookbook). Each run of the release workflow fills it in for that release (version, sha256 of the zip, and this repository's `owner/name`) and prints the result in the run's summary, under **Homebrew cask**.

To publish it, keep it in a tap: a GitHub repository named `homebrew-<something>`, for example `<owner>/homebrew-tap`, with the cask at `Casks/claude-buddy.rb`.

1. Create the tap repository once (`brew tap-new <owner>/tap` makes one locally, with CI; push it to GitHub).
2. After each release, copy the filled-in cask from the release run's summary to `Casks/claude-buddy.rb` in the tap, and commit.
3. Check it: `brew audit --cask --online <owner>/tap/claude-buddy` and `brew install --cask <owner>/tap/claude-buddy`.

Users then install with:

```sh
brew install --cask <owner>/tap/claude-buddy
```

Homebrew expects casks to be signed and notarized: without the signing secrets (see [Releasing](../../CONTRIBUTING.md#releasing)) macOS still blocks the first launch of a cask-installed app, as it does for the zip.
