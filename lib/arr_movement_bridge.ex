defmodule ArrMovementBridge do
  @moduledoc """
  ARR maths from the OneGTMLab glossary page
  https://www.onegtmlab.dev/glossary/annual-recurring-revenue (read 28 Nov 2026).

  What the page says, and what this module does with it:

    * ARR is the yearly value of active subscription contracts, counting only repeatable revenue and
      excluding one-time fees such as setup or services. -> `arr/2` sums only recurring lines.
    * ARR is often MRR multiplied by 12. -> `arr/2` is `mrr/2 * 12`.
    * Plans are built backward from ARR targets: new ARR from new customers, expansion ARR from upsells,
      and lost ARR from churn and downgrades. -> `bridge/2` splits the change between two snapshots into those parts.
    * A company should define whether trials, usage fees and discounts count. -> they are options, and
      the defaults (trials and usage excluded, discounts netted) are this tool's choice, not the page's.

  Money is held in integer cents so sums are exact.
  """

  @kinds ~w(recurring one_time usage trial discount)

  @type item :: %{customer: String.t(), kind: String.t(), cents: integer()}

  @doc "Parse a decimal string such as \"2000\" or \"1999.50\" into integer cents."
  def parse_cents(str) do
    str = String.trim(str)

    case Regex.run(~r/^(-?)(\d+)(?:\.(\d{1,2}))?$/, str) do
      [_, sign, whole, ""] -> {:ok, apply_sign(sign, String.to_integer(whole) * 100)}
      [_, sign, whole] -> {:ok, apply_sign(sign, String.to_integer(whole) * 100)}
      [_, sign, whole, frac] -> {:ok, apply_sign(sign, String.to_integer(whole) * 100 + String.to_integer(String.pad_trailing(frac, 2, "0")))}
      _ -> {:error, "not an amount: #{inspect(str)}"}
    end
  end

  defp apply_sign("-", n), do: -n
  defp apply_sign(_, n), do: n

  @doc """
  Parse billing lines: `customer,kind,monthly_amount` with a header row.
  `kind` is one of #{Enum.join(@kinds, ", ")}. Plain comma split: no quoted commas.
  """
  def parse_items(csv) do
    case String.split(csv, ~r/\r?\n/, trim: true) do
      ["customer,kind,monthly_amount" | rows] -> rows |> Enum.with_index(2) |> Enum.reduce_while({:ok, []}, &parse_row/2) |> finish()
      _ -> {:error, "first line must be: customer,kind,monthly_amount"}
    end
  end

  defp parse_row({row, n}, {:ok, acc}) do
    case String.split(row, ",") |> Enum.map(&String.trim/1) do
      [customer, kind, amount] when customer != "" and kind in @kinds ->
        case parse_cents(amount) do
          {:ok, cents} -> {:cont, {:ok, [%{customer: customer, kind: kind, cents: cents} | acc]}}
          {:error, e} -> {:halt, {:error, "line #{n}: #{e}"}}
        end

      [_, kind, _] when kind not in @kinds ->
        {:halt, {:error, "line #{n}: kind must be one of #{Enum.join(@kinds, ", ")}"}}

      _ ->
        {:halt, {:error, "line #{n}: expected customer,kind,monthly_amount"}}
    end
  end

  defp finish({:ok, items}), do: {:ok, Enum.reverse(items)}
  defp finish(err), do: err

  @doc """
  Monthly recurring revenue in cents. Options: `:usage` (count usage lines, default false),
  `:trials` (count trial lines, default false), `:discounts` (`:net` subtracts discount lines, `:ignore` skips them, default `:net`).
  One-time lines never count.
  """
  def mrr(items, opts \\ []) do
    usage? = Keyword.get(opts, :usage, false)
    trials? = Keyword.get(opts, :trials, false)
    discounts = Keyword.get(opts, :discounts, :net)

    Enum.reduce(items, 0, fn %{kind: k, cents: c}, acc ->
      case k do
        "recurring" -> acc + c
        "usage" -> if usage?, do: acc + c, else: acc
        "trial" -> if trials?, do: acc + c, else: acc
        "discount" -> if discounts == :net, do: acc - abs(c), else: acc
        "one_time" -> acc
      end
    end)
  end

  @doc "ARR in cents: MRR multiplied by 12."
  def arr(items, opts \\ []), do: mrr(items, opts) * 12

  @doc "Total of one-time lines in cents (revenue, but not ARR)."
  def one_time(items), do: items |> Enum.filter(&(&1.kind == "one_time")) |> Enum.map(& &1.cents) |> Enum.sum()

  @doc "ARR per customer, as a map of customer => cents."
  def arr_by_customer(items, opts \\ []) do
    items |> Enum.group_by(& &1.customer) |> Map.new(fn {c, its} -> {c, arr(its, opts)} end)
  end

  @doc """
  Bridge between two snapshots (maps of customer => ARR cents). Returns the parts and checks that
  opening + new + expansion - downgrade - churn equals closing.
  """
  def bridge(opening, closing) do
    names = MapSet.union(MapSet.new(Map.keys(opening)), MapSet.new(Map.keys(closing)))

    parts =
      Enum.reduce(names, %{new: 0, expansion: 0, downgrade: 0, churn: 0}, fn name, acc ->
        o = Map.get(opening, name, 0)
        c = Map.get(closing, name, 0)

        cond do
          o <= 0 and c > 0 -> %{acc | new: acc.new + c}
          o > 0 and c <= 0 -> %{acc | churn: acc.churn + o}
          c > o -> %{acc | expansion: acc.expansion + (c - o)}
          c < o -> %{acc | downgrade: acc.downgrade + (o - c)}
          true -> acc
        end
      end)

    open_total = opening |> Map.values() |> Enum.filter(&(&1 > 0)) |> Enum.sum()
    close_total = closing |> Map.values() |> Enum.filter(&(&1 > 0)) |> Enum.sum()
    calc = open_total + parts.new + parts.expansion - parts.downgrade - parts.churn

    Map.merge(parts, %{opening: open_total, closing: close_total, balanced: calc == close_total})
  end

  @doc "Format cents as dollars with thousands separators, e.g. 156000000 -> \"1,560,000.00\"."
  def money(cents) do
    sign = if cents < 0, do: "-", else: ""
    c = abs(cents)
    whole = c |> div(100) |> Integer.to_string() |> String.reverse() |> String.replace(~r/(\d{3})(?=\d)/, "\\1,") |> String.reverse()
    frac = c |> rem(100) |> Integer.to_string() |> String.pad_leading(2, "0")
    "#{sign}#{whole}.#{frac}"
  end
end
