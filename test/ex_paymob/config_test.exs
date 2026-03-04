defmodule ExPaymob.ConfigTest do
  use ExUnit.Case, async: true

  alias ExPaymob.Config

  describe "resolve/2" do
    test "per-request opts take highest priority" do
      Application.put_env(:ex_paymob, :secret_key, "app_key")
      assert Config.resolve(:secret_key, secret_key: "opts_key") == "opts_key"
    after
      Application.delete_env(:ex_paymob, :secret_key)
    end

    test "falls back to application env" do
      Application.put_env(:ex_paymob, :secret_key, "app_key")
      assert Config.resolve(:secret_key) == "app_key"
    after
      Application.delete_env(:ex_paymob, :secret_key)
    end

    test "falls back to system env" do
      Application.delete_env(:ex_paymob, :secret_key)
      System.put_env("PAYMOB_SECRET_KEY", "env_key")
      assert Config.resolve(:secret_key) == "env_key"
    after
      System.delete_env("PAYMOB_SECRET_KEY")
    end

    test "returns nil when no config found" do
      Application.delete_env(:ex_paymob, :secret_key)
      assert Config.resolve(:secret_key) == nil
    end

    test "returns default for region" do
      Application.delete_env(:ex_paymob, :region)
      assert Config.resolve(:region) == :egypt
    end
  end

  describe "resolve_base_url/1" do
    test "uses explicit base_url from opts" do
      assert Config.resolve_base_url(base_url: "https://custom.example.com") ==
               "https://custom.example.com"
    end

    test "maps egypt region to accept.paymob.com" do
      assert Config.resolve_base_url(region: :egypt) ==
               "https://accept.paymob.com"
    end

    test "maps uae region to uae.paymob.com" do
      assert Config.resolve_base_url(region: :uae) ==
               "https://uae.paymob.com"
    end

    test "maps ksa region to ksa.paymob.com" do
      assert Config.resolve_base_url(region: :ksa) ==
               "https://ksa.paymob.com"
    end

    test "maps oman region to oman.paymob.com" do
      assert Config.resolve_base_url(region: :oman) ==
               "https://oman.paymob.com"
    end

    test "defaults to egypt when no region specified" do
      Application.delete_env(:ex_paymob, :region)
      Application.delete_env(:ex_paymob, :base_url)
      assert Config.resolve_base_url([]) == "https://accept.paymob.com"
    end
  end

  describe "resolve_http_client/1" do
    test "returns default ReqAdapter when no config set" do
      Application.delete_env(:ex_paymob, :http_client)
      assert Config.resolve_http_client([]) == ExPaymob.Client.ReqAdapter
    after
      Application.put_env(:ex_paymob, :http_client, ExPaymob.HttpClientMock)
    end

    test "returns override from opts" do
      assert Config.resolve_http_client(http_client: MyCustomClient) == MyCustomClient
    end
  end

  describe "resolve_json_library/1" do
    test "returns default Jason" do
      assert Config.resolve_json_library([]) == Jason
    end

    test "returns override from opts" do
      assert Config.resolve_json_library(json_library: Poison) == Poison
    end
  end

  describe "base_url_for_region/1" do
    test "returns correct URL for each region" do
      assert Config.base_url_for_region(:egypt) == "https://accept.paymob.com"
      assert Config.base_url_for_region(:uae) == "https://uae.paymob.com"
      assert Config.base_url_for_region(:ksa) == "https://ksa.paymob.com"
      assert Config.base_url_for_region(:oman) == "https://oman.paymob.com"
    end

    test "raises for unknown region" do
      assert_raise KeyError, fn ->
        Config.base_url_for_region(:unknown)
      end
    end
  end
end
