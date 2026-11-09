# SPDX-License-Identifier: LicenseRef-Blockscout
defmodule Utils.HttpClient.HTTPoisonHelperTest do
  use ExUnit.Case, async: true

  alias Utils.HttpClient.HTTPoisonHelper

  describe "request_opts/1" do
    # Igra backport: HTTPoison 2.x reads `:max_body_length` itself (hackney 1.x has no
    # `max_body_size`), so the cap is forwarded as an HTTPoison option.
    test "forwards max_body_length as the HTTPoison option" do
      opts = HTTPoisonHelper.request_opts(max_body_length: 1024)

      assert opts[:max_body_length] == 1024
      refute Keyword.has_key?(opts, :hackney)
    end

    test "keeps other options alongside max_body_length" do
      opts = HTTPoisonHelper.request_opts(max_body_length: 1024, pool: :some_pool)

      assert opts[:max_body_length] == 1024
      assert Keyword.fetch!(opts[:hackney], :pool) == :some_pool
    end

    test "sets no body cap when max_body_length is absent" do
      opts = HTTPoisonHelper.request_opts(recv_timeout: 1_000)

      refute Keyword.has_key?(opts, :max_body_length)
      refute Keyword.has_key?(opts, :hackney)
      assert opts[:recv_timeout] == 1_000
    end
  end
end
