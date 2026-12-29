require "test_helper"

class Harness::CredentialTest < ActiveSupport::TestCase
  setup do
    @credential = Harness::Credential.create!(provider: "anthropic", name: " Editorial ", api_key: "private-test-key")
  end

  test "invalid replacements never enter storage or error messages" do
    token = @credential.selection_token
    [ nil, "", "test key", "test\r\nInjected: header", "ñ", "a" * 1025 ].each do |key|
      refute @credential.update(api_key: key)
      refute_includes @credential.errors.full_messages.join, key if key.present?
      assert_equal token, @credential.reload.selection_token
    end
    @credential.update!(api_key: "!" * 1024)
    refute_equal token, @credential.selection_token
  end

  test "the key is write-only, encrypted at rest and absent from inspection and JSON" do
    assert_equal "Editorial", @credential.name
    refute_respond_to @credential, :api_key
    ciphertext = Harness::Credential.pick(:encrypted_api_key)
    assert_predicate ciphertext, :present?
    refute_includes ciphertext, "private-test-key"
    [ @credential.inspect, @credential.pretty_inspect, @credential.to_json ].each do |output|
      refute_includes output, "private-test-key"
      refute_includes output, ciphertext
    end
    refute @credential.update(api_key: " ")
    assert_equal ciphertext, @credential.reload.encrypted_api_key
    refute Harness::Credential.new(provider: "anthropic", name: "Vacía", api_key: "  ").valid?
  end

  test "connections can share a provider but not a label within that provider" do
    second = Harness::Credential.create!(api_key: "second", provider: "anthropic", name: "Redacción")
    third = Harness::Credential.create!(provider: "openai", name: "Editorial", api_key: "third")
    assert_equal [ @credential, second, third ], Harness::Credential.active.order(:id)
    refute Harness::Credential.new(provider: "anthropic", name: "Editorial", api_key: "fourth").valid?
    refute Harness::Credential.new(provider: "https://example.org", name: "Otro", api_key: "fourth").valid?
  end

  test "the connection identity is fixed and a rejected replacement cannot interfere with revocation" do
    refute @credential.update(provider: "gemini", api_key: "replacement")
    refute @credential.reload.update(name: "Otro", api_key: "replacement")
    assert_equal [ "anthropic", "Editorial", 0 ], @credential.reload.values_at(:provider, :name, :lock_version)
    @credential.revoke!
    assert_nil @credential.reload.encrypted_api_key
  end

  test "replacement and revocation reject stale writes and revocation is final" do
    stale = Harness::Credential.find(@credential.id)
    @credential.update!(api_key: "replacement")
    assert_equal 1, @credential.reload.lock_version
    assert_raises(ActiveRecord::StaleObjectError) { stale.update!(api_key: "outdated") }
    older_form = Harness::Credential.find(@credential.id)
    older_form.lock_version = 0
    assert_raises(ActiveRecord::StaleObjectError) { older_form.revoke! }
    stale.reload
    @credential.revoke!
    refute @credential.reload.active?
    assert_nil @credential.encrypted_api_key
    assert_empty Harness::Credential.active
    assert_raises(ActiveRecord::StaleObjectError) { stale.update!(api_key: "outdated") }
    refute @credential.update(api_key: "revival", revoked_at: nil)
    assert_nil @credential.reload.encrypted_api_key
  end

  test "a different provider cannot use copied ciphertext" do
    other = Harness::Credential.create!(provider: "openai", name: "Otro", api_key: "other-key")
    other.update_column(:encrypted_api_key, @credential.encrypted_api_key)
    error = assert_raises(Harness::Assistant::Error) do
      other.chat(role: "writing", model_id: "gpt-5.4-mini")
    end
    refute_includes error.message, "private-test-key"
    assert_nil error.cause
  end
end
