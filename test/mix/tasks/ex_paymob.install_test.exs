defmodule Mix.Tasks.ExPaymob.InstallTest do
  use ExUnit.Case, async: false

  import Igniter.Test

  @secrets ~w(PAYMOB_SECRET_KEY PAYMOB_PUBLIC_KEY PAYMOB_HMAC_SECRET)

  setup do
    before = Map.new(@secrets, &{&1, System.get_env(&1)})
    on_exit(fn -> System.put_env(before) end)
    System.put_env(%{"PAYMOB_SECRET_KEY" => "sk_test", "PAYMOB_PUBLIC_KEY" => "pk_test"})
  end

  # What the app reads at boot from the runtime.exs the installer writes.
  defp boot_config(hmac_secret) do
    System.put_env(%{"PAYMOB_HMAC_SECRET" => hmac_secret})

    runtime =
      test_project()
      |> Igniter.compose_task("ex_paymob.install", [])
      |> apply_igniter!()
      |> then(& &1.assigns[:test_files]["config/runtime.exs"])

    Config.Reader.eval!("runtime.exs", runtime, env: :prod)[:ex_paymob]
  end

  test "the installed config refuses to boot with an empty HMAC secret" do
    for empty <- ["", "  "] do
      assert_raise RuntimeError, "PAYMOB_HMAC_SECRET is empty", fn -> boot_config(empty) end
    end
  end

  test "the installed config refuses to boot with no HMAC secret" do
    assert_raise RuntimeError, "PAYMOB_HMAC_SECRET not set", fn -> boot_config(nil) end
  end

  test "the installed config reads a real HMAC secret" do
    assert boot_config("real_secret")[:hmac_secret] == "real_secret"
  end
end
