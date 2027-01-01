cask "screenhidpi" do
  version "0.1.0"
  sha256 "93fc91647cd0c267ca2dc2e8b0358eac1177429b8fcd345ba778765c894d6c7a"

  url "https://github.com/MichaelSongDev/ScreenHiDPI/releases/download/v#{version}/ScreenHiDPI-#{version}-universal.dmg"
  name "ScreenHiDPI"
  desc "Menu bar utility for selecting HiDPI modes on external displays"
  homepage "https://github.com/MichaelSongDev/ScreenHiDPI"

  depends_on macos: ">= :ventura"

  app "ScreenHiDPI.app"

  uninstall quit: "io.github.MichaelSongDev.ScreenHiDPI"

  zap trash: "~/Library/Preferences/io.github.MichaelSongDev.ScreenHiDPI.plist"

  caveats <<~EOS
    This build is ad-hoc signed and not notarized by Apple.
    See the installation guide before first launch or removing custom display overrides:
      https://github.com/MichaelSongDev/ScreenHiDPI#readme
  EOS
end
