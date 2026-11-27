defmodule Mix.Tasks.Arr do
  @shortdoc "ARR from a billing-lines CSV"
  @moduledoc """
  mix arr FILE [--usage] [--trials] [--discounts net|ignore]
  """
  use Mix.Task

  def run(args) do
    {opts, [file], _} = OptionParser.parse(args, strict: [usage: :boolean, trials: :boolean, discounts: :string])
    discounts = if opts[:discounts] == "ignore", do: :ignore, else: :net
    mo = [usage: !!opts[:usage], trials: !!opts[:trials], discounts: discounts]

    case file |> File.read!() |> ArrMovementBridge.parse_items() do
      {:ok, items} ->
        IO.puts("MRR: #{ArrMovementBridge.money(ArrMovementBridge.mrr(items, mo))}")
        IO.puts("ARR (MRR x 12): #{ArrMovementBridge.money(ArrMovementBridge.arr(items, mo))}")
        IO.puts("One-time fees (revenue, not ARR): #{ArrMovementBridge.money(ArrMovementBridge.one_time(items))}")
        IO.puts("Counted: recurring; usage #{!!opts[:usage]}; trials #{!!opts[:trials]}; discounts #{discounts}")

      {:error, e} ->
        IO.puts(:stderr, "error: #{e}")
        System.halt(2)
    end
  end
end
