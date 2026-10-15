# Homebrew cask template. Publish it in a tap repo named "homebrew-quench" at Casks/quench.rb,
# then users run:  brew install --cask prvn-22/quench/quench
# After each release, update `version` and `sha256` (contents of Quench.zip.sha256).
cask "quench" do
  version "0.1.0"
  sha256 "REPLACE_WITH_SHA256_FROM_Quench.zip.sha256"

  url "https://github.com/prvn-22/quench/releases/download/v#{version}/Quench.zip"
  name "Quench"
  desc "Friendly menu-bar reminders to drink water"
  homepage "https://github.com/prvn-22/quench"

  depends_on macos: ">= :ventura"

  app "Quench.app"

  zap trash: [
    "~/Library/Application Support/Quench",
    "~/Library/Preferences/app.quench.mac.plist",
  ]
end
