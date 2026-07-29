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

  # Nothing here touches Spotify. Patching it is spicetify's job, and a package
  # that silently re-owned an unrelated application would be the wrong fix — so
  # the prerequisite is documented rather than performed.
  def caveats
    <<~EOS
      Point spicetify at it. This shadows the lyrics-plus bundled with
      spicetify-cli, which stays installed and untouched:

        ln -s #{opt_pkgshare} ~/.config/spicetify/CustomApps/lyrics-plus
        spicetify config custom_apps lyrics-plus
        spicetify apply

      Then quit Spotify fully and reopen it.

      If `spicetify apply` reports it cannot write to Spotify, take ownership of
      the files it patches — grant it to yourself rather than to everyone:

        sudo chown -R "$(whoami)" /Applications/Spotify.app/Contents/Resources

      Spotify must be the build from spotify.com or `brew install --cask
      spotify`; the Mac App Store build is sandboxed and cannot be patched.

      To remove, restore Spotify rather than only re-applying — `spicetify apply`
      injects but does not evict, so route files would otherwise be left behind:

        rm ~/.config/spicetify/CustomApps/lyrics-plus
        spicetify restore backup apply
    EOS
  end

  # Deliberately runs no JavaScript. `brew test` could not execute node at all
  # here — even `node --version` failed — so a runtime check makes the formula
  # untestable rather than better tested. The modules carry their own assert-based
  # self-checks, run from the source tree; this verifies the *install*.
  test do
    %w[
      AnnotationMatch.js GeniusAnnotations.js Translation.js
      index.js manifest.json style.css
    ].each { |file| assert_path_exists pkgshare/file }

    # spicetify reads the manifest to decide what to load, and every module must
    # be listed there. Parsing it catches a truncated or corrupted download here
    # rather than as a Spotify client that silently loads half the app.
    manifest = JSON.parse((pkgshare/"manifest.json").read)
    %w[AnnotationMatch.js Translation.js GeniusAnnotations.js].each do |module_file|
      assert_includes manifest["subfiles"], module_file
    end
  end
end
