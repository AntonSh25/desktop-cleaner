cask "desktop-cleaner" do
  version "1.5.2"
  sha256 "fe96e38d8816d072ebe3863f764fb61f06ee93de08f9a549756ca55b474581f3"

  url "https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/e9894562e0d2b36e958b1d4ccf150b3bab1627ee/downloads/Desktop-Cleaner-#{version}.dmg"
  name "Desktop Cleaner"
  desc "Move desktop screenshots to the Trash with a pixel-art companion"
  homepage "https://github.com/AntonSh25/desktop-cleaner"

  depends_on macos: ">= :ventura"

  app "Desktop Cleaner.app"
end
