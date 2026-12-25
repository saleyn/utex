defmodule DecTest do
  use ExUnit.Case
  doctest Dec

  ## ----------------------------------------------------------------------------
  # -----------------------------------------------------------------------------
  ## Construction Functions
  ## ----------------------------------------------------------------------------

  describe "new/0" do
    test "creates zero with no arguments" do
      assert %Dec{magnitude: 0, precision: 0} = Dec.new()
    end
  end

  describe "new/1" do
    test "creates Dec from string" do
      assert %Dec{magnitude: 1234, precision: 2, display: "12.34"} = Dec.new("12.34")
    end

    test "creates Dec from string with no decimal point" do
      assert %Dec{magnitude: 100, precision: 0, display: "100"} = Dec.new("100")
    end
  end

  describe "new/3" do
    test "creates Dec from integer with precision" do
      assert %Dec{magnitude: 10_000, precision: 2} = Dec.new(100, 2)
    end

    test "creates Dec from float with precision" do
      assert %Dec{magnitude: 150, precision: 2} = Dec.new(1.5, 2)
    end

    test "creates Dec from string with precision" do
      assert %Dec{magnitude: 1235, precision: 2} = Dec.new("12.3456", 2)
    end

    test "creates Dec from Decimal with precision" do
      decimal = Decimal.new("123.45")
      assert %Dec{magnitude: 12_345, precision: 2} = Dec.new(decimal, 2)
    end

    test "creates Dec with display flag" do
      assert %Dec{magnitude: 10_000, precision: 2, display: "100.00"} =
               Dec.new(100, 2, true)
    end

    test "rejects negative precision" do
      assert_raise FunctionClauseError, fn ->
        Dec.new(100, -1)
      end
    end
  end

  describe "new!/3" do
    test "creates Dec from Decimal without rounding" do
      decimal = Decimal.new("0.16")

      assert %Dec{magnitude: 1600, precision: 4} =
               Dec.new!(decimal, 4)
    end

    test "creates Dec from string without rounding" do
      assert %Dec{magnitude: 1234, precision: 2} =
               Dec.new!("12.34", 2)
    end

    test "raises when precision would be lost" do
      assert_raise ArgumentError, fn ->
        Dec.new!(Decimal.new("0.1600"), 1)
      end
    end

    test "creates Dec from integer" do
      assert %Dec{magnitude: 10_000, precision: 2} =
               Dec.new!(100, 2)
    end
  end

  describe "verbatim_new/2-3" do
    test "creates Dec without adjustments" do
      assert %Dec{magnitude: 1234, precision: 2} = Dec.verbatim_new(1234, 2)
    end

    test "creates Dec with display flag" do
      assert %Dec{magnitude: 1234, precision: 2, display: "12.34"} =
               Dec.verbatim_new(1234, 2, true)
    end

    test "creates Dec without display flag" do
      assert %Dec{magnitude: 1234, precision: 2, display: nil} = Dec.verbatim_new(1234, 2, false)
    end
  end

  describe "from_string/1" do
    test "derives precision from decimal point" do
      assert %Dec{magnitude: 1234, precision: 2, display: "12.34"} = Dec.from_string("12.34")
    end

    test "handles integer strings" do
      assert %Dec{magnitude: 100, precision: 0, display: "100"} = Dec.from_string("100")
    end

    test "handles strings with many decimal places" do
      assert %Dec{magnitude: 123_456, precision: 6, display: "0.123456"} =
               Dec.from_string("0.123456")
    end
  end

  describe "from_string/2-3" do
    test "rounds to specified precision" do
      assert %Dec{magnitude: 1235, precision: 2} = Dec.from_string("12.3456", 2)
    end

    test "pads with zeros when precision is greater" do
      assert %Dec{magnitude: 123_400, precision: 4} = Dec.from_string("12.34", 4)
    end

    test "handles empty string" do
      assert %Dec{magnitude: 0, precision: 2} = Dec.from_string("", 2)
    end

    test "handles zero precision" do
      assert %Dec{magnitude: 12, precision: 0} = Dec.from_string("12.5", 0)
    end

    test "sets display when flag is true" do
      assert %Dec{display: "12.35"} = Dec.from_string("12.3456", 2, true)
    end

    test "doesn't set display when flag is false" do
      assert %Dec{display: nil} = Dec.from_string("12.3456", 2, false)
    end
  end

  describe "from_float/2-3" do
    test "converts float to Dec" do
      assert %Dec{magnitude: 150, precision: 2} = Dec.from_float(1.5, 2)
    end

    test "sets display when flag is true" do
      assert %Dec{display: "1.50"} = Dec.from_float(1.5, 2, true)
    end
  end

  describe "from_decimal/2-3" do
    test "converts Decimal to Dec" do
      decimal = Decimal.new("12.34")
      assert %Dec{precision: 2} = Dec.from_decimal(decimal, 2)
    end
  end

  ## ----------------------------------------------------------------------------
  ## Conversion Functions
  ## ----------------------------------------------------------------------------

  describe "to_string/1" do
    test "converts Dec to string representation" do
      dec = Dec.new("12.34", 2)
      assert Dec.to_string(dec) == "12.34"
    end

    test "generates display if nil" do
      dec = Dec.verbatim_new(1234, 2)
      assert Dec.to_string(dec) == "12.34"
    end

    test "handles zero" do
      dec = Dec.new(0, 2)
      assert Dec.to_string(dec) == "0.00"
    end

    test "handles integer precision" do
      dec = Dec.new(100, 0)
      assert Dec.to_string(dec) == "100"
    end
  end

  describe "to_charlist/1" do
    test "converts Dec to charlist" do
      dec = Dec.new("12.34", 2)
      assert Dec.to_charlist(dec) == ~c"12.34"
    end
  end

  describe "to_float/1" do
    test "converts Dec to float" do
      dec = Dec.new("12.34", 2)
      assert Dec.to_float(dec) == 12.34
    end

    test "handles zero" do
      dec = Dec.new(0, 2)
      assert Dec.to_float(dec) == 0.0
    end

    test "handles large numbers" do
      dec = Dec.new(1_000_000, 2)
      assert Dec.to_float(dec) == 1_000_000.0
    end
  end

  describe "to_decimal/1" do
    test "converts Dec to Decimal" do
      assert Decimal.new("12.34") == Dec.to_decimal(Dec.new("12.34", 2))
    end

    test "handles zero" do
      assert Decimal.new("0.00") == Dec.to_decimal(Dec.new(0, 2))
    end
  end

  ## ----------------------------------------------------------------------------
  ## Normalization Functions
  ## ----------------------------------------------------------------------------

  describe "normalize/2" do
    test "increases precision" do
      assert %Dec{magnitude: 1230, precision: 2} = Dec.normalize(Dec.new("12.3", 1), 2)
    end

    test "decreases precision with rounding" do
      assert %Dec{magnitude: 1235, precision: 2} = Dec.normalize(Dec.new("12.3456", 4), 2)
    end

    test "returns same Dec when precision matches" do
      dec = Dec.new("12.34", 2)
      assert ^dec = Dec.normalize(dec, 2)
    end

    test "normalizes float" do
      assert %Dec{magnitude: 150, precision: 2} = Dec.normalize(1.5, 2)
    end

    test "generates display when nil and precision changes" do
      dec = Dec.verbatim_new(1234, 2)
      assert %Dec{precision: 3, display: nil} = Dec.normalize(dec, 3)
    end
  end

  describe "normalize!/2" do
    test "increases precision" do
      dec = Dec.new("12.3", 1)
      result = Dec.normalize!(dec, 2)
      assert result.magnitude == 1230
      assert result.precision == 2
    end

    test "raises when precision would be lost" do
      dec = Dec.new("12.3456", 4)

      assert_raise ArgumentError, fn ->
        Dec.normalize!(dec, 2)
      end
    end

    test "allows normalization without precision loss" do
      dec = Dec.new("12.3400", 4)
      result = Dec.normalize!(dec, 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end
  end

  ## ----------------------------------------------------------------------------
  ## Arithmetic Functions
  ## ----------------------------------------------------------------------------

  describe "mult/2-4" do
    test "multiplies two decimals" do
      assert "50.00" == Dec.to_string(Dec.mult(Dec.new(10, 2), Dec.new(5, 2)))
    end

    test "uses max precision by default" do
      assert %Dec{precision: 2} = Dec.mult(Dec.new("1.5", 1), Dec.new("2.0", 2))
    end

    test "uses specified precision" do
      assert %Dec{precision: 1} = Dec.mult(Dec.new("1.5", 2), Dec.new("2.0", 2), 1)
    end

    test "sets display when flag is true" do
      assert %Dec{display: "50.00"} = Dec.mult(Dec.new(10, 2), Dec.new(5, 2), 2, true)
    end
  end

  describe "div/2-4" do
    test "divides two decimals" do
      assert "25.00" == Dec.to_string(Dec.div(Dec.new(100, 2), Dec.new(4, 2)))
    end

    test "uses max precision by default" do
      result = Dec.div(Dec.new(10, 2), Dec.new(3, 1))
      assert result.precision >= 1
    end

    test "divides with rounding" do
      assert %Dec{magnitude: 333, precision: 2} = Dec.div(Dec.new(10, 2), Dec.new(3, 2), 2)
    end
  end

  describe "add/2-3" do
    test "adds two decimals" do
      assert "15.00" == Dec.to_string(Dec.add(Dec.new(10, 2), Dec.new(5, 2)))
    end

    test "uses max precision" do
      assert %Dec{precision: 2} = Dec.add(Dec.new("10.5", 1), Dec.new("5.25", 2))
    end

    test "adds with different precisions" do
      assert "15.5" == Dec.to_string(Dec.add(Dec.new("10", 0), Dec.new("5.5", 1)))
    end
  end

  describe "sub/2-3" do
    test "subtracts two decimals" do
      assert "10.00" == Dec.to_string(Dec.sub(Dec.new(15, 2), Dec.new(5, 2)))
    end

    test "uses max precision" do
      assert %Dec{precision: 2} = Dec.sub(Dec.new("20.5", 1), Dec.new("5.25", 2))
    end
  end

  describe "rem/2" do
    test "returns remainder after division" do
      assert "1.00" == Dec.to_string(Dec.rem(Dec.new(10, 2), Dec.new(3, 2)))
    end

    test "handles different precisions" do
      result = Dec.rem(Dec.new("10.5", 1), Dec.new("3.0", 1))
      assert result.precision == 1
    end

    test "returns zero for exact division" do
      assert %Dec{magnitude: 0} = Dec.rem(Dec.new(10, 2), Dec.new(5, 2))
    end

    test "handles single decimal places" do
      assert "1.5" == Dec.to_string(Dec.rem(Dec.new("10.5", 1), Dec.new("3.0", 1)))
    end
  end

  describe "negate/1" do
    test "negates positive value" do
      assert "-5.00" == Dec.to_string(Dec.negate(Dec.new(5, 2)))
    end

    test "negates negative value" do
      assert "1.00" == Dec.to_string(Dec.negate(Dec.verbatim_new(-100, 2)))
    end

    test "negates zero" do
      assert "0.00" == Dec.to_string(Dec.negate(Dec.new(0, 2)))
    end

    test "preserves precision" do
      assert %Dec{precision: 1} = Dec.negate(Dec.new("5.5", 1))
    end
  end

  describe "ceil/1" do
    test "rounds up to integer" do
      assert "2" == Dec.to_string(Dec.ceil(Dec.new("1.1", 1)))
    end

    test "keeps integer if no decimal part" do
      assert "1" == Dec.to_string(Dec.ceil(Dec.new("1.0", 1)))
    end

    test "rounds up with multiple decimals" do
      assert "2" == Dec.to_string(Dec.ceil(Dec.new("1.01", 2)))
    end

    test "handles zero" do
      assert "0" == Dec.to_string(Dec.ceil(Dec.new(0, 2)))
    end

    test "returns precision 0" do
      assert %Dec{precision: 0} = Dec.ceil(Dec.new("1.5", 1))
    end

    test "handles already integer precision" do
      assert %Dec{precision: 0} = Dec.ceil(Dec.new(100, 0))
    end
  end

  describe "floor/1" do
    test "rounds down to integer" do
      assert "1" == Dec.to_string(Dec.floor(Dec.new("1.9", 1)))
    end

    test "keeps integer if no decimal part" do
      assert "1" == Dec.to_string(Dec.floor(Dec.new("1.0", 1)))
    end

    test "rounds down with multiple decimals" do
      assert "1" == Dec.to_string(Dec.floor(Dec.new("1.99", 2)))
    end

    test "handles zero" do
      assert "0" == Dec.to_string(Dec.floor(Dec.new(0, 2)))
    end

    test "returns precision 0" do
      assert %Dec{precision: 0} = Dec.floor(Dec.new("1.5", 1))
    end
  end

  describe "truncate/1" do
    test "drops decimals without rounding" do
      assert "1" == Dec.to_string(Dec.truncate(Dec.new("1.9", 1)))
    end

    test "handles already integer" do
      assert "1" == Dec.to_string(Dec.truncate(Dec.new("1.0", 1)))
    end

    test "returns precision 0" do
      assert %Dec{precision: 0} = Dec.truncate(Dec.new("1.9", 1))
    end

    test "truncates multiple decimals" do
      assert "123" == Dec.to_string(Dec.truncate(Dec.new("123.456", 3)))
    end
  end

  describe "clamp/3" do
    test "returns value when within bounds" do
      assert "5.0" == Dec.to_string(Dec.clamp(Dec.new(5, 1), Dec.new(0, 1), Dec.new(10, 1)))
    end

    test "returns min when below bounds" do
      assert "0.0" == Dec.to_string(Dec.clamp(Dec.new(-5, 1), Dec.new(0, 1), Dec.new(10, 1)))
    end

    test "returns max when above bounds" do
      assert "10.0" == Dec.to_string(Dec.clamp(Dec.new(15, 1), Dec.new(0, 1), Dec.new(10, 1)))
    end

    test "handles floating point bounds" do
      result = Dec.clamp(Dec.new("5.5", 1), Dec.new("3.0", 1), Dec.new("8.5", 1))
      assert Dec.eq?(result, Dec.new("5.5", 1))
    end

    test "clamps at exact min" do
      assert %Dec{} = Dec.clamp(Dec.new(0, 0), Dec.new(0, 0), Dec.new(10, 0))
    end

    test "clamps at exact max" do
      assert %Dec{} = Dec.clamp(Dec.new(10, 0), Dec.new(0, 0), Dec.new(10, 0))
    end
  end

  describe "scale/2" do
    test "scales up by increasing precision" do
      result = Dec.scale(Dec.new("1.23", 2), 2)
      assert result.magnitude == 12_300
      assert result.precision == 4
    end

    test "scales down by decreasing precision" do
      result = Dec.scale(Dec.new("123.0", 1), -1)
      assert result.magnitude == 123
      assert result.precision == 0
    end

    test "scales with no change" do
      result = Dec.scale(Dec.new("1.23", 2), 0)
      assert result.magnitude == 123
      assert result.precision == 2
    end

    test "handles positive scale" do
      result = Dec.scale(Dec.new("1", 0), 1)
      assert result.magnitude == 10
      assert result.precision == 1
    end

    test "handles negative scale" do
      result = Dec.scale(Dec.new("100.0", 1), -1)
      assert result.magnitude == 100
      assert result.precision == 0
    end

    test "clears display on scale" do
      dec = Dec.new("1.23", 2, true)
      result = Dec.scale(dec, 1)
      assert result.display == nil
    end
  end

  ## ----------------------------------------------------------------------------
  ## Comparison Functions
  ## ----------------------------------------------------------------------------

  describe "lt?/2" do
    test "returns true when first is less" do
      assert Dec.lt?(Dec.new(5, 2), Dec.new(10, 2))
    end

    test "returns false when first is greater" do
      refute Dec.lt?(Dec.new(10, 2), Dec.new(5, 2))
    end

    test "returns false when equal" do
      refute Dec.lt?(Dec.new(5, 2), Dec.new(5, 2))
    end

    test "handles different precisions" do
      refute Dec.lt?(Dec.new("5.0", 1), Dec.new("5.00", 2))
    end
  end

  describe "le?/2" do
    test "returns true when first is less" do
      assert Dec.le?(Dec.new(5, 2), Dec.new(10, 2))
    end

    test "returns true when equal" do
      assert Dec.le?(Dec.new(5, 2), Dec.new(5, 2))
    end

    test "returns false when greater" do
      refute Dec.le?(Dec.new(10, 2), Dec.new(5, 2))
    end
  end

  describe "gt?/2" do
    test "returns true when first is greater" do
      assert Dec.gt?(Dec.new(10, 2), Dec.new(5, 2))
    end

    test "returns false when first is less" do
      refute Dec.gt?(Dec.new(5, 2), Dec.new(10, 2))
    end

    test "returns false when equal" do
      refute Dec.gt?(Dec.new(5, 2), Dec.new(5, 2))
    end
  end

  describe "ge?/2" do
    test "returns true when first is greater" do
      assert Dec.ge?(Dec.new(10, 2), Dec.new(5, 2))
    end

    test "returns true when equal" do
      assert Dec.ge?(Dec.new(5, 2), Dec.new(5, 2))
    end

    test "returns false when less" do
      refute Dec.ge?(Dec.new(5, 2), Dec.new(10, 2))
    end
  end

  describe "eq?/2" do
    test "returns true when equal" do
      assert Dec.eq?(Dec.new(5, 2), Dec.new(5, 2))
    end

    test "returns false when not equal" do
      refute Dec.eq?(Dec.new(5, 2), Dec.new(6, 2))
    end

    test "handles different precisions" do
      assert Dec.eq?(Dec.new("5.0", 1), Dec.new("5.00", 2))
    end

    test "returns true for same magnitude and precision" do
      assert Dec.eq?(Dec.verbatim_new(500, 2), Dec.verbatim_new(500, 2))
    end
  end

  describe "ne?/2" do
    test "returns false when equal" do
      refute Dec.ne?(Dec.new(5, 2), Dec.new(5, 2))
    end

    test "returns true when not equal" do
      assert Dec.ne?(Dec.new(5, 2), Dec.new(6, 2))
    end
  end

  describe "min/2" do
    test "returns the minimum" do
      a = Dec.new(5, 2)
      assert ^a = Dec.min(a, Dec.new(10, 2))
    end

    test "returns first when equal" do
      a = Dec.new(5, 2)
      assert ^a = Dec.min(a, Dec.new(5, 2))
    end

    test "handles different precisions" do
      a = Dec.new("5.0", 1)
      assert ^a = Dec.min(a, Dec.new("5.00", 2))
    end
  end

  describe "max/2" do
    test "returns the maximum" do
      b = Dec.new(10, 2)
      assert ^b = Dec.max(Dec.new(5, 2), b)
    end

    test "returns first when equal" do
      a = Dec.new(5, 2)
      assert ^a = Dec.max(a, Dec.new(5, 2))
    end

    test "handles different precisions" do
      b = Dec.new("6.00", 2)
      assert ^b = Dec.max(Dec.new("5.0", 1), b)
    end
  end

  describe "cmp/2" do
    test "returns -1 when first is less" do
      assert -1 == Dec.cmp(Dec.new(5, 2), Dec.new(10, 2))
    end

    test "returns 0 when equal" do
      assert 0 == Dec.cmp(Dec.new(5, 2), Dec.new(5, 2))
    end

    test "returns 1 when first is greater" do
      assert 1 == Dec.cmp(Dec.new(10, 2), Dec.new(5, 2))
    end
  end

  describe "compare/2" do
    test "returns :lt when first is less" do
      a = Dec.new(5, 2)
      b = Dec.new(10, 2)
      assert Dec.compare(a, b) == :lt
    end

    test "returns :eq when equal" do
      a = Dec.new(5, 2)
      b = Dec.new(5, 2)
      assert Dec.compare(a, b) == :eq
    end

    test "returns :gt when first is greater" do
      a = Dec.new(10, 2)
      b = Dec.new(5, 2)
      assert Dec.compare(a, b) == :gt
    end

    test "handles nil values" do
      a = Dec.new(5, 2)
      assert Dec.compare(nil, nil) == :eq
      assert Dec.compare(nil, a) == :lt
      assert Dec.compare(a, nil) == :gt
    end

    test "handles same magnitude and precision" do
      a = Dec.verbatim_new(500, 2)
      b = Dec.verbatim_new(500, 2)
      assert Dec.compare(a, b) == :eq
    end
  end

  ## ----------------------------------------------------------------------------
  ## Utility Functions
  ## ----------------------------------------------------------------------------

  describe "zero?/1" do
    test "returns true for zero" do
      assert Dec.zero?(Dec.new(0, 2))
    end

    test "returns false for non-zero" do
      refute Dec.zero?(Dec.new(5, 2))
    end
  end

  describe "positive?/1" do
    test "returns true for positive" do
      assert Dec.positive?(Dec.new(5, 2))
    end

    test "returns false for zero" do
      refute Dec.positive?(Dec.new(0, 2))
    end

    test "returns false for negative" do
      refute Dec.positive?(Dec.verbatim_new(-5, 2))
    end
  end

  describe "negative?/1" do
    test "returns true for negative" do
      assert Dec.negative?(Dec.verbatim_new(-5, 2))
    end

    test "returns false for positive" do
      refute Dec.negative?(Dec.new(5, 2))
    end

    test "returns false for zero" do
      refute Dec.negative?(Dec.new(0, 2))
    end
  end

  describe "abs/1" do
    test "returns absolute value of positive" do
      assert %Dec{magnitude: 500} = Dec.abs(Dec.new(5, 2))
    end

    test "returns absolute value of negative" do
      assert %Dec{magnitude: 500} = Dec.abs(Dec.verbatim_new(-500, 2))
    end

    test "returns zero for zero" do
      assert %Dec{magnitude: 0} = Dec.abs(Dec.new(0, 2))
    end
  end

  describe "round/2-3" do
    test "rounds to specified precision" do
      assert %Dec{magnitude: 123, precision: 2} = Dec.round(Dec.new("1.23456", 5), 2)
    end

    test "sets display when flag is true" do
      assert %Dec{display: "1.23"} = Dec.round(Dec.new("1.23456", 5), 2, true)
    end

    test "doesn't set display when flag is false" do
      assert %Dec{display: nil} = Dec.round(Dec.new("1.23456", 5), 2, false)
    end
  end

  ## ----------------------------------------------------------------------------
  ## Display Functions
  ## ----------------------------------------------------------------------------

  describe "set_display/1" do
    test "generates display from magnitude and precision" do
      dec = Dec.verbatim_new(1234, 2)
      result = Dec.set_display(dec)
      assert result.display == "12.34"
    end

    test "keeps existing display if not nil" do
      dec = Dec.new("12.34", 2)
      result = Dec.set_display(dec)
      assert result.display == "12.34"
    end
  end

  describe "get_display/1" do
    test "returns existing display" do
      dec = Dec.new("12.34", 2)
      assert Dec.get_display(dec) == "12.34"
    end

    test "generates display from magnitude and precision" do
      dec = Dec.verbatim_new(1234, 2)
      assert Dec.get_display(dec) == "12.34"
    end

    test "handles zero" do
      dec = Dec.verbatim_new(0, 2)
      assert Dec.get_display(dec) == "0.00"
    end

    test "handles integer precision" do
      dec = Dec.verbatim_new(100, 0)
      assert Dec.get_display(dec) == "100"
    end

    test "handles leading zeros for decimals" do
      dec = Dec.verbatim_new(1, 2)
      assert Dec.get_display(dec) == "0.01"
    end

    test "handles decimal in middle of string" do
      # Test case where magnitude has more digits than precision
      # e.g., magnitude=12345 with precision=2 should display as "123.45"
      dec = Dec.verbatim_new(12_345, 2)
      assert Dec.get_display(dec) == "123.45"
    end

    test "handles decimal after few digits" do
      dec = Dec.verbatim_new(123, 4)
      assert Dec.get_display(dec) == "0.0123"
    end
  end

  describe "get_display/2" do
    test "drops trailing zeros" do
      dec = Dec.new("1.23000", 5)
      result = Dec.get_display(dec, 2)
      assert result == "1.23"
    end

    test "maintains minimum precision" do
      dec = Dec.new("1.23000", 5)
      result = Dec.get_display(dec, 3)
      assert result == "1.230"
    end
  end

  ## ----------------------------------------------------------------------------
  ## Accessor Functions
  ## ----------------------------------------------------------------------------

  describe "precision/1" do
    test "returns the precision" do
      assert 2 == Dec.precision(Dec.new(100, 2))
    end
  end

  describe "magnitude/1" do
    test "returns the magnitude" do
      assert 10_000 == Dec.magnitude(Dec.new(100, 2))
    end
  end

  ## ----------------------------------------------------------------------------
  ## Guard Functions
  ## ----------------------------------------------------------------------------

  describe "is_dec/1" do
    test "returns true for valid Dec" do
      dec = Dec.new(100, 2)
      assert Dec.is_dec(dec)
    end

    test "returns false for non-Dec" do
      refute Dec.is_dec("not a dec")
      refute Dec.is_dec(123)
      refute Dec.is_dec(nil)
    end
  end

  ## ----------------------------------------------------------------------------
  ## Macros
  ## ----------------------------------------------------------------------------

  describe "zero/0" do
    test "creates Dec representing 0.0" do
      result = Dec.zero()
      assert Dec.to_string(result) == "0"
      assert result.precision == 0
      assert result.display == "0"
    end
  end

  describe "one/0" do
    test "creates Dec representing 1.0" do
      result = Dec.one()
      assert Dec.to_string(result) == "1"
      assert result.precision == 0
      assert result.display == "1"
    end
  end

  describe "two/0" do
    test "creates Dec representing 2.0" do
      result = Dec.two()
      assert Dec.to_string(result) == "2"
      assert result.precision == 0
      assert result.display == "2"
    end
  end

  ## ----------------------------------------------------------------------------
  ## Protocol Implementations
  ## ----------------------------------------------------------------------------

  describe "String.Chars" do
    test "converts to string using String.Chars protocol" do
      dec = Dec.new("12.34", 2)
      assert to_string(dec) == "12.34"
    end
  end

  describe "Inspect" do
    test "outputs copyable format" do
      dec = Dec.new("12.34", 2)
      result = inspect(dec)
      assert result == "Dec.new(\"12.34\", 2)"
    end

    test "includes precision in output" do
      dec = Dec.new("100", 0)
      result = inspect(dec)
      assert result == "Dec.new(\"100\", 0)"
    end

    test "is copy-pasteable" do
      original = Dec.new("12.34", 2)
      output = inspect(original)

      # Evaluate the inspect output to recreate the Dec
      recreated = Code.eval_string(output) |> elem(0)

      assert recreated.magnitude == original.magnitude
      assert recreated.precision == original.precision
    end
  end

  if Code.ensure_loaded(Jason) == :ok do
    describe "Jason.Encoder" do
      test "encodes Dec as JSON string" do
        dec = Dec.new("12.34", 2)
        {:ok, json} = Jason.encode(dec)
        assert json == "\"12.34\""
      end
    end
  end

  ## ----------------------------------------------------------------------------
  ## Edge Cases and Special Values
  ## ----------------------------------------------------------------------------

  describe "edge cases" do
    test "handles very large magnitudes" do
      large = Dec.new(999_999_999_999, 2)
      assert Dec.magnitude(large) == 99_999_999_999_900
    end

    test "handles zero magnitude" do
      zero = Dec.new(0, 5)
      assert Dec.zero?(zero)
      assert Dec.to_string(zero) == "0.00000"
    end

    test "handles large precision" do
      dec = Dec.new("0.123456789", 9)
      assert dec.precision == 9
      assert Dec.to_string(dec) == "0.123456789"
    end

    test "handles string with leading zeros" do
      dec = Dec.from_string("00.0100")
      assert dec.magnitude == 100
      assert dec.precision == 4
    end

    test "mult with zero" do
      a = Dec.new(100, 2)
      b = Dec.new(0, 2)
      result = Dec.mult(a, b)
      assert Dec.zero?(result)
    end

    test "add then subtract returns to original" do
      original = Dec.new("12.34", 2)
      added = Dec.add(original, Dec.new(5, 2))
      result = Dec.sub(added, Dec.new(5, 2))
      assert Dec.eq?(result, original)
    end

    test "normalize preserves numeric value across different precisions" do
      dec1 = Dec.new("12.3", 1)
      dec2 = Dec.normalize(dec1, 2)
      dec3 = Dec.normalize(dec2, 1)
      assert Dec.eq?(dec1, dec3)
    end
  end

  describe "int_pow10" do
    test "positive powers of 10" do
      assert Dec.int_pow10(0) == 1
      assert Dec.int_pow10(1) == 10
      assert Dec.int_pow10(2) == 100
      assert Dec.int_pow10(3) == 1000
    end

    test "negative powers of 10 return float" do
      result = Dec.int_pow10(-1)
      assert is_float(result)
      assert_in_delta result, 0.1, 0.0001
    end

    test "large positive powers" do
      assert Dec.int_pow10(5) == 100_000
      assert Dec.int_pow10(10) == 10_000_000_000
    end
  end

  describe "do_normalize edge cases" do
    test "normalize with same precision returns early" do
      dec = Dec.new("12.34", 2)
      result = Dec.normalize(dec, 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "normalize increasing precision" do
      dec = Dec.new("12.3", 1)
      result = Dec.normalize(dec, 3)
      assert result.magnitude == 12_300
      assert result.precision == 3
    end

    test "normalize decreasing with rounding up" do
      dec = Dec.new("1.456", 3)
      result = Dec.normalize(dec, 2)
      assert result.magnitude == 146
      assert result.precision == 2
    end

    test "normalize with zero magnitude" do
      dec = Dec.new(0, 1)
      result = Dec.normalize(dec, 3)
      assert result.magnitude == 0
      assert result.precision == 3
    end
  end

  describe "from_string edge cases" do
    test "from_string with no decimal and high precision" do
      result = Dec.from_string("123", 3)
      assert result.magnitude == 123_000
      assert result.precision == 3
    end

    test "from_string rounding down" do
      result = Dec.from_string("1.234", 2)
      assert result.magnitude == 123
      assert result.precision == 2
    end

    test "from_string with many decimal places" do
      result = Dec.from_string("0.123456789", 5)
      assert result.magnitude == 12_346
      assert result.precision == 5
    end

    test "from_string without decimal point but with precision" do
      result = Dec.from_string("100", 2)
      assert result.magnitude == 10_000
      assert result.precision == 2
    end

    test "from_string with empty string" do
      result = Dec.from_string("", 0)
      assert result.magnitude == 0
      assert result.precision == 0
    end

    test "from_string with single digit after decimal" do
      result = Dec.from_string("5.5", 2)
      assert result.magnitude == 550
      assert result.precision == 2
    end
  end

  describe "get_display with minp parameter" do
    test "drops all trailing zeros" do
      dec = Dec.new("1.00000", 5)
      result = Dec.get_display(dec, 0)
      assert result == "1"
    end

    test "keeps minimum required precision" do
      dec = Dec.new("1.20000", 5)
      result = Dec.get_display(dec, 1)
      assert result == "1.2"
    end

    test "keeps trailing zeros when minp requires it" do
      dec = Dec.new("1.20000", 5)
      result = Dec.get_display(dec, 4)
      assert result == "1.2000"
    end

    test "returns original when no trailing zeros" do
      dec = Dec.new("1.234", 3)
      result = Dec.get_display(dec, 0)
      assert result == "1.234"
    end

    test "handles all zeros" do
      dec = Dec.new("0.00000", 5)
      result = Dec.get_display(dec, 0)
      assert result == "0"
    end

    test "minp equal to precision returns full display" do
      dec = Dec.new("1.50000", 5)
      result = Dec.get_display(dec, 5)
      # When minp equals precision, it returns the full display
      assert result == "1.50000"
    end
  end

  describe "normalization with force flag" do
    test "normalize! allows lossless precision increase" do
      dec = Dec.new("12.3400", 4)
      result = Dec.normalize!(dec, 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "normalize with zero allows rounding" do
      dec = Dec.new("12.3456", 4)
      result = Dec.normalize(dec, 2)
      assert result.magnitude == 1235
      assert result.precision == 2
    end

    test "normalize creates display when lossless" do
      dec = Dec.verbatim_new(1234, 2)
      result = Dec.normalize(dec, 2)
      assert result.precision == 2
    end
  end

  describe "add_decimal all branches" do
    test "decimal point at position 0" do
      dec = Dec.verbatim_new(1, 1)
      assert Dec.get_display(dec) == "0.1"
    end

    test "decimal point in middle" do
      dec = Dec.verbatim_new(123, 1)
      assert Dec.get_display(dec) == "12.3"
    end

    test "decimal point matches string length" do
      dec = Dec.verbatim_new(123, 0)
      assert Dec.get_display(dec) == "123"
    end

    test "decimal point past string end" do
      dec = Dec.verbatim_new(1, 3)
      assert Dec.get_display(dec) == "0.001"
    end

    test "decimal point with zero magnitude" do
      dec = Dec.verbatim_new(0, 2)
      assert Dec.get_display(dec) == "0.00"
    end

    test "split at exact position with no remainder" do
      dec = Dec.verbatim_new(10, 1)
      assert Dec.get_display(dec) == "1.0"
    end
  end

  describe "comparison with mixed precisions" do
    test "lt? with different precisions" do
      a = Dec.new("5.0", 1)
      b = Dec.new("5.00", 2)
      refute Dec.lt?(a, b)
      refute Dec.lt?(b, a)
    end

    test "cmp with different precisions equal" do
      a = Dec.new("5.0", 1)
      b = Dec.new("5.00", 2)
      assert Dec.cmp(a, b) == 0
    end

    test "min with same value different precision" do
      a = Dec.new("5.0", 1)
      b = Dec.new("5.00", 2)
      result = Dec.min(a, b)
      assert result == a
    end

    test "max with same value different precision" do
      a = Dec.new("5.0", 1)
      b = Dec.new("5.00", 2)
      result = Dec.max(a, b)
      assert result == a
    end
  end

  describe "division edge cases" do
    test "divide with zero precision" do
      a = Dec.new("10", 0)
      b = Dec.new("3", 0)
      result = Dec.div(a, b, 0)
      assert result.precision == 0
    end

    test "divide resulting in rounding" do
      a = Dec.new("7", 1)
      b = Dec.new("2", 1)
      result = Dec.div(a, b, 1)
      assert result.precision == 1
    end
  end

  describe "multiplication edge cases" do
    test "multiply with decreasing precision" do
      a = Dec.new("2.5", 1)
      b = Dec.new("2.0", 1)
      result = Dec.mult(a, b, 0)
      assert result.precision == 0
    end

    test "multiply with increasing precision" do
      a = Dec.new("2.5", 1)
      b = Dec.new("2.0", 1)
      result = Dec.mult(a, b, 2)
      assert result.precision == 2
    end

    test "multiply with same precision" do
      a = Dec.new("2.0", 1)
      b = Dec.new("3.0", 1)
      result = Dec.mult(a, b, 1)
      assert result.precision == 1
    end
  end

  describe "set_display with existing display" do
    test "keeps existing display" do
      dec = Dec.new("12.34", 2)
      result = Dec.set_display(dec)
      assert result.display == "12.34"
    end

    test "sets display only when nil" do
      dec = Dec.verbatim_new(1234, 2)
      assert dec.display == nil
      result = Dec.set_display(dec)
      assert result.display == "12.34"
    end
  end

  describe "new! error cases" do
    test "new! with float type" do
      result = Dec.new!(1.5, 2)
      assert result.magnitude == 150
      assert result.precision == 2
    end

    test "new! with integer type" do
      result = Dec.new!(100, 2)
      assert result.magnitude == 10_000
      assert result.precision == 2
    end

    test "new! rejects non-matching precision change" do
      decimal = Decimal.new("0.123")

      assert_raise ArgumentError, fn ->
        Dec.new!(decimal, 1)
      end
    end
  end

  describe "from_decimal variants" do
    test "from_decimal with display flag false" do
      decimal = Decimal.new("12.34")
      result = Dec.from_decimal(decimal, 2, false)
      assert result.precision == 2
      assert result.display == nil
    end

    test "from_decimal with display flag true" do
      decimal = Decimal.new("12.34")
      result = Dec.from_decimal(decimal, 2, true)
      assert result.precision == 2
      assert result.display != nil
    end
  end

  describe "add with zero values" do
    test "add zero to number" do
      a = Dec.new(100, 2)
      b = Dec.new(0, 2)
      result = Dec.add(a, b)
      assert Dec.eq?(result, a)
    end

    test "add number to zero" do
      a = Dec.new(0, 2)
      b = Dec.new(100, 2)
      result = Dec.add(a, b)
      assert Dec.eq?(result, b)
    end

    test "add zero to zero" do
      a = Dec.new(0, 2)
      b = Dec.new(0, 2)
      result = Dec.add(a, b)
      assert Dec.zero?(result)
    end
  end

  describe "sub with zero values" do
    test "sub zero from number" do
      a = Dec.new(100, 2)
      b = Dec.new(0, 2)
      result = Dec.sub(a, b)
      assert Dec.eq?(result, a)
    end

    test "sub number from zero" do
      a = Dec.new(0, 2)
      b = Dec.new(100, 2)
      result = Dec.sub(a, b)
      assert result.magnitude == -10_000
    end
  end

  describe "normalize float paths" do
    test "normalize float to various precisions" do
      result = Dec.normalize(1.23, 1)
      assert result.magnitude == 12
      assert result.precision == 1
    end

    test "normalize! float" do
      result = Dec.normalize!(1.23, 2)
      assert result.magnitude == 123
      assert result.precision == 2
    end

    test "normalize float with high precision" do
      result = Dec.normalize(0.123456789, 5)
      assert result.precision == 5
    end
  end

  describe "comparison edge cases with nil" do
    test "compare nil with nil returns eq" do
      assert Dec.compare(nil, nil) == :eq
    end

    test "compare nil with dec returns lt" do
      dec = Dec.new(0, 2)
      assert Dec.compare(nil, dec) == :lt
    end

    test "compare dec with nil returns gt" do
      dec = Dec.new(0, 2)
      assert Dec.compare(dec, nil) == :gt
    end

    test "compare same magnitude and precision returns eq" do
      a = Dec.verbatim_new(1234, 2)
      b = Dec.verbatim_new(1234, 2)
      assert Dec.compare(a, b) == :eq
    end
  end

  describe "cmp and compare consistency" do
    test "cmp negative matches compare lt" do
      a = Dec.new(1, 2)
      b = Dec.new(10, 2)
      assert Dec.cmp(a, b) == -1
      assert Dec.compare(a, b) == :lt
    end

    test "cmp zero matches compare eq" do
      a = Dec.new(5, 2)
      b = Dec.new(5, 2)
      assert Dec.cmp(a, b) == 0
      assert Dec.compare(a, b) == :eq
    end

    test "cmp positive matches compare gt" do
      a = Dec.new(10, 2)
      b = Dec.new(1, 2)
      assert Dec.cmp(a, b) == 1
      assert Dec.compare(a, b) == :gt
    end
  end

  describe "abs with various values" do
    test "abs of positive" do
      dec = Dec.new(100, 2)
      result = Dec.abs(dec)
      assert result.magnitude == 10_000
    end

    test "abs of negative" do
      dec = Dec.verbatim_new(-1000, 2)
      result = Dec.abs(dec)
      assert result.magnitude == 1000
    end

    test "abs of zero" do
      dec = Dec.new(0, 2)
      result = Dec.abs(dec)
      assert Dec.zero?(result)
    end

    test "abs preserves precision" do
      dec = Dec.verbatim_new(-1234, 2)
      result = Dec.abs(dec)
      assert result.precision == 2
    end
  end

  describe "round with various precisions" do
    test "round to lower precision" do
      dec = Dec.new("1.23456", 5)
      result = Dec.round(dec, 2)
      assert result.magnitude == 123
      assert result.precision == 2
    end

    test "round to higher precision" do
      dec = Dec.new("1.2", 1)
      result = Dec.round(dec, 3)
      assert result.magnitude == 1200
      assert result.precision == 3
    end

    test "round with display true" do
      dec = Dec.new("1.23456", 5)
      result = Dec.round(dec, 2, true)
      assert result.display == "1.23"
    end

    test "round same precision" do
      dec = Dec.new("1.23", 2)
      result = Dec.round(dec, 2)
      assert result.magnitude == 123
      assert result.precision == 2
    end
  end

  describe "is_dec guard function" do
    test "is_dec with valid Dec" do
      dec = Dec.new(100, 2)
      assert Dec.is_dec(dec) == true
    end

    test "is_dec with struct but wrong type" do
      struct = %{__struct__: Some, magnitude: 100, precision: 2}
      refute Dec.is_dec(struct)
    end

    test "is_dec with wrong magnitude type" do
      struct = %Dec{magnitude: "100", precision: 2, display: nil}
      refute Dec.is_dec(struct)
    end

    test "is_dec with negative precision" do
      struct = %Dec{magnitude: 100, precision: -1, display: nil}
      refute Dec.is_dec(struct)
    end
  end

  describe "do_normalize all branches" do
    test "normalize to same precision returns early" do
      result = Dec.normalize(Dec.verbatim_new(1234, 2), 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "normalize increasing precision multiplies" do
      result = Dec.normalize(Dec.verbatim_new(1234, 2), 4)
      assert result.magnitude == 123_400
      assert result.precision == 4
    end

    test "normalize decreasing with rounding" do
      # 1.2340 rounded to 2 decimals is 1.23 (magnitude 123)
      result = Dec.normalize(Dec.verbatim_new(12_340, 4), 2)
      assert result.magnitude == 123
      assert result.precision == 2
    end

    test "normalize decreasing with rounding needed" do
      # 1.2356 rounded to 2 decimals is 1.24 (magnitude 124)
      result = Dec.normalize(Dec.verbatim_new(12_356, 4), 2)
      assert result.magnitude == 124
      assert result.precision == 2
    end

    test "normalize! rejects any precision decrease with potential loss" do
      assert_raise ArgumentError, fn ->
        Dec.normalize!(Dec.verbatim_new(12_340, 4), 2)
      end
    end

    test "normalize! accepts precision increase" do
      result = Dec.normalize!(Dec.verbatim_new(1234, 2), 4)
      assert result.magnitude == 123_400
      assert result.precision == 4
    end
  end

  describe "s2d string parsing all branches" do
    test "s2d with empty string" do
      result = Dec.from_string("", 2)
      assert result.magnitude == 0
      assert result.precision == 2
    end

    test "s2d with zero precision strips decimal" do
      result = Dec.from_string("12.5", 0)
      assert result.magnitude == 12
      assert result.precision == 0
    end

    test "s2d with decimal point and matching precision" do
      result = Dec.from_string("12.34", 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "s2d with decimal point and higher precision" do
      result = Dec.from_string("12.3", 2)
      assert result.magnitude == 1230
      assert result.precision == 2
    end

    test "s2d with decimal point and lower precision rounding down" do
      result = Dec.from_string("12.344", 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "s2d with decimal point and lower precision rounding up" do
      result = Dec.from_string("12.345", 2)
      assert result.magnitude == 1235
      assert result.precision == 2
    end

    test "s2d with no decimal point and positive precision" do
      result = Dec.from_string("100", 2)
      assert result.magnitude == 10_000
      assert result.precision == 2
    end

    test "s2d with no decimal point and zero precision" do
      result = Dec.from_string("100", 0)
      assert result.magnitude == 100
      assert result.precision == 0
    end
  end

  describe "div branches" do
    test "div with prec > 0 path" do
      a = Dec.new(10, 2)
      b = Dec.new(3, 2)
      result = Dec.div(a, b, 2)
      assert result.precision == 2
      assert result.magnitude > 0
    end

    test "div with prec <= 0 path" do
      a = Dec.new(10, 1)
      b = Dec.new(3, 2)
      result = Dec.div(a, b, 1)
      assert result.precision == 1
    end

    test "div rounding with rem >= 5" do
      # 20/3 = 6.666... rounds to 6.7 (magnitude 67)
      a = Dec.new("20", 1)
      b = Dec.new("3", 1)
      result = Dec.div(a, b, 1)
      assert result.magnitude == 67
      assert result.precision == 1
    end

    test "div rounding up with higher dividend" do
      a = Dec.new("22", 1)
      b = Dec.new("3", 1)
      result = Dec.div(a, b, 1)
      assert result.magnitude == 73
      assert result.precision == 1
    end
  end

  describe "mult branches" do
    test "mult with digits > 0" do
      a = Dec.new("2.5", 1)
      b = Dec.new("3.5", 1)
      result = Dec.mult(a, b, 0)
      assert result.precision == 0
    end

    test "mult with digits < 0" do
      a = Dec.new("2", 2)
      b = Dec.new("3", 2)
      result = Dec.mult(a, b, 4)
      assert result.precision == 4
      assert result.magnitude == 60_000
    end

    test "mult with digits == 0" do
      a = Dec.new("2.0", 1)
      b = Dec.new("3.0", 1)
      result = Dec.mult(a, b, 2)
      assert result.precision == 2
    end
  end

  describe "cmp and compare all outcomes" do
    test "cmp negative" do
      a = Dec.new(1, 2)
      b = Dec.new(10, 2)
      assert Dec.cmp(a, b) == -1
    end

    test "cmp zero" do
      a = Dec.new(5, 2)
      b = Dec.new(5, 2)
      assert Dec.cmp(a, b) == 0
    end

    test "cmp positive" do
      a = Dec.new(10, 2)
      b = Dec.new(5, 2)
      assert Dec.cmp(a, b) == 1
    end

    test "compare all three return values" do
      less = Dec.new(1, 2)
      equal = Dec.new(5, 2)
      greater = Dec.new(10, 2)

      assert Dec.compare(less, equal) == :lt
      assert Dec.compare(equal, equal) == :eq
      assert Dec.compare(greater, equal) == :gt
    end
  end

  describe "get_display special cases" do
    test "get_display with display already cached" do
      dec = Dec.new("12.34", 2)
      result = Dec.get_display(dec)
      assert result == "12.34"
    end

    test "get_display generates from magnitude" do
      dec = Dec.verbatim_new(12_340, 3)
      result = Dec.get_display(dec)
      assert result == "12.340"
    end

    test "get_display with zero precision" do
      dec = Dec.verbatim_new(100, 0)
      result = Dec.get_display(dec)
      assert result == "100"
    end

    test "get_display with high precision" do
      dec = Dec.verbatim_new(1_234_567, 5)
      result = Dec.get_display(dec)
      assert result == "12.34567"
    end
  end

  describe "from_string with display flag" do
    test "from_string with display true sets display" do
      result = Dec.from_string("12.34", 2, true)
      assert result.display == "12.34"
    end

    test "from_string with display false keeps nil" do
      result = Dec.from_string("12.34", 2, false)
      assert result.display == nil
    end
  end

  describe "new variants all paths" do
    test "new from string" do
      result = Dec.new("12.34")
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "new from float" do
      result = Dec.new(1.5, 2)
      assert result.magnitude == 150
      assert result.precision == 2
    end

    test "new from Decimal" do
      decimal = Decimal.new("12.34")
      result = Dec.new(decimal, 2)
      assert result.magnitude == 1234
      assert result.precision == 2
    end

    test "new from integer" do
      result = Dec.new(100, 2)
      assert result.magnitude == 10_000
      assert result.precision == 2
    end
  end

  describe "copy-paste Inspect format" do
    test "inspect format for various values" do
      tests = [
        {Dec.new("0", 0), "Dec.new(\"0\", 0)"},
        {Dec.new("100.50", 2), "Dec.new(\"100.50\", 2)"},
        {Dec.new("0.001", 3), "Dec.new(\"0.001\", 3)"}
      ]

      Enum.each(tests, fn {dec, expected} ->
        result = inspect(dec)
        assert result == expected
      end)
    end
  end

  ## ----------------------------------------------------------------------------
  ## Complex Scenarios
  ## ----------------------------------------------------------------------------

  describe "real-world scenarios" do
    test "financial calculation: calculate 15% tip on $45.99" do
      bill = Dec.new("45.99", 2)
      percent = Dec.new("0.15", 2)
      tip = Dec.mult(bill, percent, 2)
      total = Dec.add(bill, tip)

      # 45.99 * 0.15 = 6.8985 → 6.90
      # 45.99 + 6.90 = 52.89
      assert Dec.to_string(total) == "52.89"
    end

    test "currency conversion with rounding" do
      usd = Dec.new("100.00", 2)
      rate = Dec.new("1.085", 3)
      eur = Dec.div(usd, rate, 2)

      assert eur.precision == 2
    end

    test "stock price averaging" do
      price1 = Dec.new("150.25", 2)
      price2 = Dec.new("148.75", 2)
      price3 = Dec.new("151.50", 2)

      sum = price1 |> Dec.add(price2) |> Dec.add(price3)
      count = Dec.new(3, 0)
      average = Dec.div(sum, count, 2)

      assert average.precision == 2
    end

    test "comparison chain for sorting" do
      prices = [
        Dec.new("12.34", 2),
        Dec.new("5.67", 2),
        Dec.new("89.01", 2),
        Dec.new("23.45", 2)
      ]

      sorted = Enum.sort(prices, &Dec.lt?/2)

      assert sorted == [
               Dec.new("5.67", 2),
               Dec.new("12.34", 2),
               Dec.new("23.45", 2),
               Dec.new("89.01", 2)
             ]
    end
  end
end
