if Code.ensure_loaded?(Igniter) do
  defmodule Mix.Tasks.ExPaymob.Upgrade do
    @moduledoc false

    use Igniter.Mix.Task

    @impl Igniter.Mix.Task
    def info(_argv, _composing_task) do
      %Igniter.Mix.Task.Info{group: :ex_paymob, positional: [:from, :to]}
    end

    @impl Igniter.Mix.Task
    def igniter(igniter) do
      %{from: from, to: to} = igniter.args.positional

      # A version that needs a change in the app adds its functions here.
      # None does, up to 0.1.3.
      upgrades = %{}

      Igniter.Upgrades.run(igniter, from, to, upgrades, custom_opts: igniter.args.options)
    end
  end
else
  defmodule Mix.Tasks.ExPaymob.Upgrade do
    @moduledoc false

    use Mix.Task

    @impl Mix.Task
    def run(_argv) do
      Mix.shell().error("""
      The task 'ex_paymob.upgrade' requires igniter. Please install igniter and try again.

      For more information, see: https://hexdocs.pm/igniter/readme.html#installation
      """)

      exit({:shutdown, 1})
    end
  end
end
