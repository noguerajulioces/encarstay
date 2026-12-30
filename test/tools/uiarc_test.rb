require "test_helper"
require "digest"
require "open3"
require "tmpdir"
require "zlib"

class UiarcTest < ActiveSupport::TestCase
  test "the local catalog resolves every registry file and groups blocks by type" do
    assert_includes uiarc("--check"), "287 source files"
    list = uiarc
    assert_match(/15 blocks.*command-palette/m, list)
    assert_includes uiarc("command-palette"), "https://uiarc.dev/components/blocks/command-palette"
    assert_includes uiarc("chat-thread"), "https://uiarc.dev/components/chat-thread"
    assert_includes uiarc("missing-item", success: false), "Unknown UIArc item"
  end

  test "theme variations share their sources" do
    names = %w[theme-switch theme-switch-split theme-switch-rise]
    paths = names.map { |name| uiarc(name).lines.grep(%r{vendor/uiarc/}) }
    assert_equal 1, paths.uniq.size
    assert_includes paths.first.join, "theme-switch.tsx"
  end

  test "gallery examples use the bundled sources and the documented list of adaptations" do
    root = Rails.root.join("vendor/uiarc")
    pieces = UiarcGallery.pieces
    assert pieces.all? { |piece| piece.source.start_with?("registry/") && root.join(piece.source).file? }
    assert pieces.all? { |piece| piece.slug.match?(/\A[a-z0-9-]+\z/) && piece.purpose.present? }
    assert_equal UiarcGallery::GROUPS.keys.sort, pieces.map(&:group).uniq.sort
    assert_includes root.join("README.md").read, UiarcGallery::REVISION
    rows = root.join("README.md").read.lines.grep(/\A\| \[/)
    documented = rows.flat_map { it.scan(/`([a-z0-9-]+)`/).flatten }
    assert_equal documented.sort, pieces.select(&:area).map(&:slug).sort
  end

  test "the preview policy authorizes the bundled script and keeps all three substitutions outside it" do
    html = Zlib.gunzip(Rails.root.join("vendor/uiarc-gallery/dist/preview.html.gz").binread)
    document = Nokogiri::HTML5(html)
    script = document.css("script").sole
    policy = document.at_css('meta[http-equiv="Content-Security-Policy"]')["content"]
    assert_includes policy, "script-src 'sha256-#{Digest::SHA256.base64digest(script.content)}';"
    assert_empty document.css("script[src], link[href], form, iframe")
    %w[example category theme].each do |key|
      token = "__#{key.upcase}__"
      assert_equal token, document.at_css("html")["data-#{key}"]
      assert_equal 1, html.scan(token).size
    end
  end

  test "export includes transitive sources and license and never overwrites a destination" do
    Dir.mktmpdir do |dir|
      destination = Pathname(dir) / "chat"
      uiarc("export", "chat-thread", destination.to_s)
      expected = %w[
        LICENSE lib/motion-tokens.ts
        registry/components/button/button.module.css registry/components/button/button.tsx
        registry/components/chat-thread/chat-thread.module.css registry/components/chat-thread/chat-thread.tsx
        registry/foundation.css registry/lib/icons.tsx registry/motion-tokens.ts
      ]
      files = Dir.glob("**/*", base: destination).select { |path| (destination / path).file? }
      assert_equal expected.sort, files.sort
      files.each do |file|
        assert_equal Rails.root.join("vendor/uiarc", file).binread, (destination / file).binread
      end
      license = destination / "LICENSE"
      license.write("keep")
      uiarc("export", "chat-thread", destination.to_s, success: false)
      assert_equal "keep", license.read
    end
  end

  private
    def uiarc(*args, success: true)
      output, status = Open3.capture2e(RbConfig.ruby, Rails.root.join("bin/uiarc").to_s, *args)
      assert_equal success, status.success?, output
      output
    end
end
