cask "screenhidpi" do
  version "0.1.1"
  sha256 "2bdc2dcfdcbc008914d79db25cd57a20111b07234eefa5fb4c9b72dc24105ba3"

  url "https://github.com/MichaelSongDev/ScreenHiDPI/releases/download/v#{version}/ScreenHiDPI-#{version}-universal.dmg"
  name "ScreenHiDPI"
  desc "Menu bar utility for selecting HiDPI modes on external displays"
  homepage "https://github.com/MichaelSongDev/ScreenHiDPI"

  depends_on macos: :ventura

  app "ScreenHiDPI.app"

  uninstall quit: "io.github.MichaelSongDev.ScreenHiDPI"

  zap trash: "~/Library/Preferences/io.github.MichaelSongDev.ScreenHiDPI.plist"

  caveats <<~EOS
    This build is ad-hoc signed and not notarized by Apple.
    See the installation guide before first launch or removing custom display overrides:
      https://github.com/MichaelSongDev/ScreenHiDPI#readme
  EOS
end
