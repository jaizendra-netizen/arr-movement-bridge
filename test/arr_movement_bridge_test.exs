defmodule ArrMovementBridgeTest do
  use ExUnit.Case, async: true
  alias ArrMovementBridge, as: A

  defp items(lines), do: elem(A.parse_items("customer,kind,monthly_amount\n" <> Enum.join(lines, "\n")), 1)

  test "parse_cents" do
    assert A.parse_cents("2000") == {:ok, 200_000}
    assert A.parse_cents("1999.5") == {:ok, 199_950}
    assert A.parse_cents("-10.05") == {:ok, -1005}
    assert {:error, _} = A.parse_cents("12,5")
    assert {:error, _} = A.parse_cents("abc")
  end

  test "the glossary page's own example: 40 x $2,000 and 10 x $5,000 a month is $1,560,000 ARR" do
    lines =
      for(i <- 1..40, do: "a#{i},recurring,2000") ++ for(i <- 1..10, do: "b#{i},recurring,5000")

    it = items(lines)
    assert A.mrr(it) == 13_000_000
    assert A.arr(it) == 156_000_000
    assert A.money(A.arr(it)) == "1,560,000.00"
  end

  test "a one-time onboarding fee adds to revenue but not to ARR" do
    it = items(["a,recurring,2000", "a,one_time,10000"])
    assert A.arr(it) == 2000 * 100 * 12
    assert A.one_time(it) == 1_000_000
  end

  test "usage and trials are excluded unless asked, discounts are netted unless ignored" do
    it = items(["a,recurring,1000", "a,usage,200", "b,trial,500", "a,discount,-100"])
    assert A.mrr(it) == 90_000
    assert A.mrr(it, usage: true) == 110_000
    assert A.mrr(it, usage: true, trials: true) == 160_000
    assert A.mrr(it, discounts: :ignore) == 100_000
  end

  test "bridge splits new, expansion, downgrade and churn and balances" do
    opening = %{"a" => 1200, "b" => 2400, "c" => 3600, "d" => 4800}
    closing = %{"a" => 1800, "b" => 1200, "c" => 0, "e" => 6000}
    b = A.bridge(opening, closing)
    assert b.new == 6000
    assert b.expansion == 600
    assert b.downgrade == 1200
    assert b.churn == 3600 + 4800
    assert b.opening == 12_000
    assert b.closing == 1800 + 1200 + 6000 + 0
    assert b.balanced
  end

  test "bridge: a customer missing from the closing snapshot is churn" do
    b = A.bridge(%{"a" => 1000}, %{})
    assert b.churn == 1000 and b.closing == 0 and b.balanced
  end

  test "arr_by_customer groups lines" do
    m = A.arr_by_customer(items(["a,recurring,10", "a,recurring,5", "b,recurring,1"]))
    assert m == %{"a" => 18_000, "b" => 1200}
  end

  test "parse_items rejects a bad header, bad kind and bad amount" do
    assert {:error, _} = A.parse_items("name,type\nx,y")
    assert {:error, msg} = A.parse_items("customer,kind,monthly_amount\na,gift,5")
    assert msg =~ "line 2"
    assert {:error, _} = A.parse_items("customer,kind,monthly_amount\na,recurring,five")
    assert {:error, _} = A.parse_items("customer,kind,monthly_amount\na,recurring")
  end

  test "money formatting" do
    assert A.money(5) == "0.05"
    assert A.money(-123_456) == "-1,234.56"
    assert A.money(100_000_000) == "1,000,000.00"
  end
end
