# Homebrew cask for Claude Buddy. A template: the release workflow fills in @VERSION@, @SHA256@ and
# @REPO@ (owner/name on GitHub), pushes the result to the tap, and prints it in the run summary.
# See README.md here. These comment lines are left out of the published cask.
cask "claude-buddy" do
  version "@VERSION@"
  sha256 "@SHA256@"

  url "https://github.com/@REPO@/releases/download/v#{version}/ClaudeBuddy-#{version}.zip"
  name "Claude Buddy"
  desc "Animated desktop character that shows what your Claude Code sessions are doing"
  homepage "https://github.com/@REPO@"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "ClaudeBuddy-#{version}/ClaudeBuddy.app"

  uninstall quit: "dev.shivam.ClaudeBuddy"

  zap trash: [
    "~/.claude-buddy",
    "~/Library/Preferences/dev.shivam.ClaudeBuddy.plist",
  ]

  caveats <<~EOS
    Claude Buddy is not notarized, so macOS blocks its first launch. Clear the quarantine flag:
      xattr -dr com.apple.quarantine "#{appdir}/ClaudeBuddy.app"
    or right-click the app in Finder and choose Open.

    To connect Claude Code, open Claude Buddy and use Setup & Health… in its menu, or run:
      "#{appdir}/ClaudeBuddy.app/Contents/Resources/scripts/install-hooks.sh"
    It shows the change to ~/.claude/settings.json and asks before writing it.

    Before `brew uninstall --zap`, remove the hooks first:
      "#{appdir}/ClaudeBuddy.app/Contents/Resources/scripts/uninstall-hooks.sh"
  EOS
end
