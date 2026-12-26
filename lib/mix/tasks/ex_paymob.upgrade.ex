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
      upgrades = %{"0.2.0" => [&signed_fields_only/2, &whole_amounts_only/2]}

      Igniter.Upgrades.run(igniter, from, to, upgrades, custom_opts: igniter.args.options)
    end

    # Which unsigned fields a handler reads is not something a task can tell.
    defp signed_fields_only(igniter, _opts) do
      Igniter.add_notice(igniter, """
      ExPaymob 0.2.0 hands your webhook handler only the 20 fields Paymob signs.

      If your handler, or code that calls ExPaymob.Webhook.verify_and_parse/3,
      reads another field, such as "merchant_order_id", billing data or
      "refunded_amount_cents", read it from Paymob's API:

          {:ok, transaction} = ExPaymob.Transaction.retrieve(event["id"])
      """)
    end

    defp whole_amounts_only(igniter, _opts) do
      Igniter.add_notice(igniter, """
      ExPaymob 0.2.0 refunds and captures only a whole number of cents above zero.

      A float, such as 500.0, and "500.00" as text or Decimal now return an error
      and send no request. Convert such an amount to an integer first.

      A payment, plan or subscription returns an error too when its amount is
      negative or has part of a cent. Round a price you multiply by 100 as a
      float: 1.1 * 100 is 110.00000000000001.
      """)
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
