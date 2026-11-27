defmodule Mix.Tasks.Arr.Bridge do
  @shortdoc "ARR bridge between an opening and a closing billing-lines CSV"
  @moduledoc """
  mix arr.bridge OPENING.csv CLOSING.csv
  """
  use Mix.Task
  alias ArrMovementBridge, as: A

  def run([open_file, close_file]) do
    with {:ok, o} <- open_file |> File.read!() |> A.parse_items(),
         {:ok, c} <- close_file |> File.read!() |> A.parse_items() do
      b = A.bridge(A.arr_by_customer(o), A.arr_by_customer(c))
      IO.puts("Opening ARR   #{A.money(b.opening)}")
      IO.puts("+ New         #{A.money(b.new)}")
      IO.puts("+ Expansion   #{A.money(b.expansion)}")
      IO.puts("- Downgrade   #{A.money(b.downgrade)}")
      IO.puts("- Churn       #{A.money(b.churn)}")
      IO.puts("Closing ARR   #{A.money(b.closing)}  (bridge balances: #{b.balanced})")
    else
      {:error, e} ->
        IO.puts(:stderr, "error: #{e}")
        System.halt(2)
    end
  end

  def run(_), do: (IO.puts(:stderr, "usage: mix arr.bridge OPENING.csv CLOSING.csv"); System.halt(2))
end
