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

    # Igra backport (hackney 1.x): hackney checks the certificate against the host it connects
    # to, which SafeFetch has replaced with the validated IP literal. The ssl options must
    # therefore carry hackney's full verification for the original hostname, not just SNI.
    test "verifies the certificate against the hostname, not the pinned IP" do
      opts = HTTPoisonHelper.request_opts(hostname: "example.com")
      ssl = opts[:ssl]

      assert Keyword.fetch!(ssl, :server_name_indication) == ~c"example.com"
      assert Keyword.fetch!(ssl, :verify) == :verify_peer
      assert {_fun, [check_hostname: ~c"example.com"]} = Keyword.fetch!(ssl, :verify_fun)
      assert Keyword.has_key?(ssl, :cacerts)
    end

    test "restricts a request with a hostname to HTTP/1.1" do
      # Over HTTP/2 hackney drops the `Host` header and derives `:authority` from the
      # connection host, which is the pinned IP literal.
      opts = HTTPoisonHelper.request_opts(hostname: "example.com", max_body_length: 1024)

      assert Keyword.fetch!(opts[:hackney], :protocols) == [:http1]
      # Igra backport: the body cap is HTTPoison 2.x's own option (see the tests above).
      assert opts[:max_body_length] == 1024
    end

    test "keeps certificate verification disabled for an insecure request with a hostname" do
      # With `:ssl` set, HTTPoison merges hackney's `verify_peer` defaults into the ssl options
      # before hackney sees the `:insecure` flag, so the flag alone no longer disables them.
      opts = HTTPoisonHelper.request_opts(hostname: "example.com", insecure: true)

      assert Keyword.fetch!(opts[:ssl], :verify) == :verify_none
      assert :insecure in opts[:hackney]
    end

    test "trims the trailing dot of the hostname for SNI" do
      opts = HTTPoisonHelper.request_opts(hostname: "example.com.")

      assert Keyword.fetch!(opts[:ssl], :server_name_indication) == ~c"example.com"
      assert {_fun, [check_hostname: ~c"example.com"]} = Keyword.fetch!(opts[:ssl], :verify_fun)
    end
  end
end
