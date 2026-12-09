# SPDX-License-Identifier: LicenseRef-Blockscout
defmodule Utils.HttpClient.HTTPoisonHelper do
  @moduledoc """
  Helper module for building HTTPoison request options.

  This module provides utilities to construct keyword lists of options
  for HTTPoison HTTP client requests, including timeouts, authentication,
  redirects, and connection pooling.
  """

  def request_opts(options) do
    []
    |> add_recv_timeout_option(options[:recv_timeout])
    |> add_timeout_option(options[:timeout])
    |> add_basic_auth_option(options[:basic_auth])
    |> add_pool_option(options[:pool])
    |> add_follow_redirect_option(options[:follow_redirect])
    |> add_insecure_option(options[:insecure])
    |> add_params_option(options[:params])
    |> add_max_body_length_option(options[:max_body_length])
    |> add_hostname_option(options[:hostname], options[:insecure])
  end

  # Set by `Utils.HttpClient.SafeFetch` when the URL host is a validated IP literal.
  #
  # Igra backport (hackney 1.x): upstream sets only `server_name_indication`, which is enough on
  # hackney 4. hackney 1.x merges user ssl options over its own defaults, and those defaults
  # check the certificate against the host it connects to, i.e. the pinned IP literal, so every
  # HTTPS request would fail the hostname check. Using hackney's own
  # `:hackney_ssl.check_hostname_opts/1` for the original hostname gives the verification hackney
  # would apply to that name without pinning: verify_peer, its CA bundle, the hostname
  # verify_fun and SNI. Drop this adaptation together with hackney 1.x (upstream v12.0.2+).
  #
  # The request is kept on HTTP/1.1 (hackney 4 option; hackney 1.x speaks only HTTP/1.1 and
  # ignores it). An insecure request disables verification here, as upstream does.
  defp add_hostname_option(options, nil, _insecure), do: options

  defp add_hostname_option(options, hostname, insecure) do
    host = hostname |> String.trim_trailing(".") |> String.to_charlist()

    ssl =
      if insecure == true,
        do: [server_name_indication: host, verify: :verify_none],
        else: :hackney_ssl.check_hostname_opts(host)

    options
    |> Keyword.put(:ssl, ssl)
    |> Keyword.put(:hackney, [{:protocols, [:http1]} | options[:hackney] || []])
  end

  # Caps the buffered response body. Igra backport note: upstream passes `max_body_size` to
  # hackney 4, which aborts with `{:error, :body_too_large}`. On HTTPoison 2.x / hackney 1.x
  # that option does not exist; HTTPoison's own `:max_body_length` is the working cap there.
  # hackney 1.x stops reading at the limit and returns the body received so far (it may be a
  # chunk longer than the limit) instead of an error, so memory stays bounded but callers
  # must not trust a body of that size to be complete.
  defp add_max_body_length_option(options, nil), do: options

  defp add_max_body_length_option(options, max_body_length) do
    Keyword.put(options, :max_body_length, max_body_length)
  end

  defp add_recv_timeout_option(options, nil), do: options

  defp add_recv_timeout_option(options, timeout) do
    Keyword.put(options, :recv_timeout, timeout)
  end

  defp add_params_option(options, nil), do: options

  defp add_params_option(options, params) do
    Keyword.put(options, :params, params)
  end

  defp add_timeout_option(options, nil), do: options

  defp add_timeout_option(options, timeout) do
    Keyword.put(options, :timeout, timeout)
  end

  defp add_follow_redirect_option(options, nil), do: options

  defp add_follow_redirect_option(options, follow_redirect) do
    Keyword.put(options, :follow_redirect, follow_redirect)
  end

  defp add_insecure_option(options, true) do
    Keyword.put(options, :hackney, [:insecure | options[:hackney] || []])
  end

  defp add_insecure_option(options, _insecure), do: options

  defp add_basic_auth_option(options, {username, password}) do
    Keyword.put(options, :hackney, [{:basic_auth, {username, password}} | options[:hackney] || []])
  end

  defp add_basic_auth_option(options, _basic_auth), do: options

  defp add_pool_option(options, nil), do: options

  defp add_pool_option(options, pool) do
    Keyword.put(options, :hackney, [{:pool, pool} | options[:hackney] || []])
  end
end
