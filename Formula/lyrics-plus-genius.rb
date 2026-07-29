# Forked from spicetify's bundled lyrics-plus at v2.44.0. Rebase `genius-sync`
# onto a newer spicetify tag to move that base version.
class LyricsPlusGenius < Formula
  desc "Genius annotations on Spotify synced lyrics, via spicetify lyrics-plus"
  homepage "https://github.com/Flushot/spicetify-cli/tree/genius-sync"
  url "https://chris.cask.caskary.dev/packages/generic/lyrics-plus-genius/0.2.0/lyrics-plus-genius-0.2.0.tar.gz"
  sha256 "22bd6c082985f33e8a92807cc94a5b000f6b3ea27708821400ae9fb120b43693"
  license "LGPL-2.1-only"

  depends_on "spicetify-cli"

  def install
    pkgshare.install Dir["*"]
  end

  def caveats
    <<~EOS
      Point spicetify at it. This shadows the lyrics-plus bundled with
      spicetify-cli, which stays installed and untouched:

        ln -s #{opt_pkgshare} ~/.config/spicetify/CustomApps/lyrics-plus
        spicetify config custom_apps lyrics-plus
        spicetify apply

      Then quit Spotify fully and reopen it.

      To remove, restore Spotify rather than only re-applying — `spicetify apply`
      injects but does not evict, so route files would otherwise be left behind:

        rm ~/.config/spicetify/CustomApps/lyrics-plus
        spicetify restore backup apply
    EOS
  end

  test do
    assert_path_exists pkgshare/"manifest.json"
    assert_path_exists pkgshare/"AnnotationMatch.js"
    assert_path_exists pkgshare/"GeniusAnnotations.js"

    # The matcher ships its own assert-based self-check.
    system "node", pkgshare/"AnnotationMatch.js"
    system "node", "--check", pkgshare/"GeniusAnnotations.js"
    system "node", "--check", pkgshare/"index.js"
  end
end
