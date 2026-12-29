require "test_helper"
require "open3"
require "tmpdir"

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
