defmodule Mix.Tasks.ExPaymob.UpgradeTest do
  use ExUnit.Case, async: false

  import Igniter.Test

  # mix igniter.upgrade looks the task up by this name. Without it, it tells
  # the app that ex_paymob has no upgrade task.
  test "upgrading from 0.1.2 to 0.1.3 finds the task and changes no file" do
    task = Mix.Task.get("ex_paymob.upgrade")
    assert task
    assert function_exported?(task, :info, 2)

    # mix igniter.upgrade passes the versions as Version structs.
    versions = [Version.parse!("0.1.2"), Version.parse!("0.1.3")]

    igniter =
      test_project()
      |> Igniter.compose_task("ex_paymob.upgrade", versions)
      |> assert_unchanged()

    assert igniter.issues == []
    assert igniter.notices == []
  end

  test "upgrading past 0.2.0 says what the app may have to change" do
    test_project()
    |> Igniter.compose_task("ex_paymob.upgrade", Enum.map(["0.1.3", "0.2.0"], &Version.parse!/1))
    |> assert_unchanged()
    |> assert_has_notice(&(&1 =~ "only the 20 fields Paymob signs"))
    |> assert_has_notice(&(&1 =~ "only a whole number of cents above zero"))
  end
end
