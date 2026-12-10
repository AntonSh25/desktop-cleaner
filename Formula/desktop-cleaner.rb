class DesktopCleaner < Formula
  desc "Move desktop screenshots to the Trash with a pixel-art companion"
  homepage "https://github.com/AntonSh25/desktop-cleaner"
  url "https://codeload.github.com/AntonSh25/desktop-cleaner/tar.gz/b2e2e919db2cb818e1b95f1bf78786b88244033f"
  version "1.5.2"
  sha256 "0c133c5ca956d55cd1b8d2aab5795adfa95a38b327b8f4c1446ad74a8b330549"
  license "MIT"

  depends_on macos: :ventura

  def install
    system "/bin/bash", "build.sh"
    libexec.install "Desktop Cleaner.app"
    (bin/"desktop-cleaner").write <<~SH
      #!/bin/sh
      exec /usr/bin/open "#{opt_libexec}/Desktop Cleaner.app"
    SH
    chmod 0755, bin/"desktop-cleaner"
  end

  test do
    system "/usr/bin/codesign", "--verify", "--strict", libexec/"Desktop Cleaner.app"
    assert_path_exists bin/"desktop-cleaner"
  end
end
