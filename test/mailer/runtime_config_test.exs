defmodule Bonfire.Mailer.RuntimeConfigTest do
  use ExUnit.Case, async: true
  @moduletag :backend

  import ExUnit.CaptureIO
  import ExUnit.CaptureLog

  alias Bonfire.Mailer.RuntimeConfig

  doctest RuntimeConfig, import: true

  test "an unknown TLS version is left out, and the known ones beside it are kept" do
    quietly(fn ->
      assert [versions: [:"tlsv1.2"]] = RuntimeConfig.tls_versions_option("1.4,1.2")
    end)
  end

  test "only unknown TLS versions leaves the default ones" do
    quietly(fn -> assert [] = RuntimeConfig.tls_versions_option("ssl3") end)
  end

  test "mail sent directly allows no TLS version older than 1.2, unless asked to" do
    assert nil == Bonfire.Common.HTTP.Connection.default_ssl_options()[:versions]

    asked = RuntimeConfig.tls_versions_option("1.0,1.2")

    assert [:tlsv1, :"tlsv1.2"] =
             Bonfire.Common.HTTP.Connection.default_ssl_options(asked)[:versions]
  end

  defp quietly(fun), do: capture_io(:stderr, fn -> capture_log(fun) end)
end
