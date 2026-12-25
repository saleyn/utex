defmodule Dec do
  import  Kernel, except: [to_string: 1, div: 2, min: 2, max: 2, abs: 1, rem: 2]
  use     TypedStruct
  alias   __MODULE__

  @moduledoc """
  Fixed-point decimal arithmetic optimized for financial price representation.

  `Dec` is designed primarily for financial calculations with **non-negative values
  at fixed precision** — the common case for prices, quantities, amounts, and fees.
  It trades arbitrary precision for speed, compactness, and simplicity.

  ## Design Goals

  `Dec` prioritizes:

  - **Deterministic arithmetic** - all operations use pure integer math, eliminating
    floating-point rounding errors
  - **Fixed precision** - precision is set once and preserved across operations,
    preventing silent precision changes
  - **Efficiency** - lightweight data structure (two integers) and O(1) arithmetic
  - **Ergonomics** - clean API for common financial operations without context structs

  ## Internal Representation

  A decimal is represented as two integers:

  - **magnitude** - the significant digits (e.g., 1234 for $12.34)
  - **precision** - decimal places (e.g., 2 for cents)

  Example: `Dec.verbatim_new(1234, 2)` represents 12.34.

  ## Dec vs Decimal

  Choose `Dec` when:

  | Feature | Dec | Decimal |
  |---------|-----|---------|
  | **Use case** | Prices, fees, quantities | Arbitrary precision math |
  | **Precision** | Fixed at creation | Variable, requires context |
  | **Negatives** | Supported (credits, refunds) | Fully supported |
  | **Speed** | Fast (integer-only) | Slower (arbitrary precision) |
  | **Memory** | 2 integers per value | Variable (depends on digits) |
  | **Special values** | None (not needed for prices) | Infinity, NaN |
  | **Serialization** | Simple | Has Ecto integration |

  **Choose `Decimal` if:**
  - Working with arbitrary-precision calculations (e.g., scientific math)
  - Precision varies between operations
  - You need NaN/infinity or database integration
  - Correctness of arbitrary inputs matters more than speed

  ## Common Operations

  ```elixir
  # Creation
  Dec.new(100, 2)                   # $100.00
  Dec.from_string("12.34")          # Precision inferred from string
  Dec.new("12.34", 2)               # Explicit precision, rounds if needed
  Dec.verbatim_new(1234, 2)         # Direct magnitude/precision, no rounding

  # Conversion
  Dec.to_string(dec)                # "12.34"
  Dec.to_decimal(dec)               # Decimal.t
  Dec.to_float(dec)                 # 12.34 (avoid if precision matters)

  # Arithmetic (preserves precision by default)
  Dec.add(price, tax)               # $12.34 + $0.75 → $13.09
  Dec.sub(total, discount)
  Dec.mult(unit_price, quantity)
  Dec.div(total, num_items)

  # Rounding
  Dec.ceil(price)                   # Round toward +∞
  Dec.floor(amount)                 # Round toward -∞
  Dec.truncate(value)               # Round toward zero
  Dec.normalize(value, 2)           # Adjust precision

  # Comparison (allocation-free)
  Dec.lt?(a, b)
  Dec.eq?(a, b)
  Enum.sort(prices, &Dec.compare/2)
  ```

  ## Limitations & Notes

  - **Non-negative numbers only**: While negatives are supported (e.g., for credits
    or balance deltas), `Dec` was designed for prices and quantities which are
    typically non-negative. Use `Decimal` if negatives are prevalent in your domain.
  - **Fixed precision**: Operations preserve the input precision by default. To
    change precision, explicitly call `normalize/2`.
  - **No special values**: Does not support NaN or infinity.
  """
  typedstruct do
    field :magnitude, integer
    field :precision, non_neg_integer
    field :display,   String.t | nil
  end

  ##----------------------------------------------------------------------------
  ## Construction Macros
  ##----------------------------------------------------------------------------

  @doc "Standard value representing 0.0"
  defmacro zero(), do: quote do: unquote(__MODULE__).verbatim_new(0, 0, true)

  @doc "Standard value representing 1.0"
  defmacro one(), do: quote do: unquote(__MODULE__).verbatim_new(1, 0, true)

  @doc "Standard value representing 2.0. Useful for calculating midpoint."
  defmacro two(), do: quote do: unquote(__MODULE__).verbatim_new(2, 0, true)

  @doc "Initialize quantity to the value of 0 (same as `new(0, 0, false)`)"
  defmacro new(), do: quote do: unquote(__MODULE__).new(0, 0)

  @doc "Guard for testing if value is a Dec"
  defguard is_dec(dec)
      when is_struct(dec, __MODULE__)
       and is_integer(dec.magnitude)
       and is_integer(dec.precision)
       and dec.precision >= 0

  ##----------------------------------------------------------------------------
  ## Construction Functions
  ##----------------------------------------------------------------------------

  @doc "Same as from_string/1"
  @spec new(String.t) :: t
  def new(str) when is_binary(str), do: from_string(str)

  @doc """
  Converts an integer/float/string/decimal and an precision to a Dec struct

  The precision must be a non-negative integer, which signifies the number of
  significant digits in the fractional part of a number.

  ## Examples

    iex> Dec.new(1, 2) |> Dec.set_display
    %Dec{magnitude: 100, precision: 2, display: "1.00"}

    iex> Dec.new(1, -2)
    ** (FunctionClauseError) no function clause matching in Dec.new/3

    iex> Dec.new("12345.6789", 2) |> Dec.set_display
    %Dec{magnitude: 1234568, precision: 2, display: "12345.68"}

    iex> Dec.new(Decimal.new("0.1600"), 2) |> Dec.set_display
    %Dec{display: "0.16", precision: 2, magnitude: 16}

    iex> Dec.new(0.1699, 2) |> Dec.set_display
    %Dec{display: "0.17", precision: 2, magnitude: 17}
  """
  @spec new(integer | Decimal.t | float | String.t, non_neg_integer, boolean) :: t
  @spec new(integer | Decimal.t | float | String.t, non_neg_integer) :: t
  def   new(magnitude, prec, disp\\false)

  ## String to Dec
  def new(str, prec, disp) when is_binary(str) and prec >= 0, do:
    from_string(str, prec, disp)

  ## Float to Dec
  def new(float, prec, disp) when is_float(float) and is_integer(prec) and prec >= 0 do
    normalize(float, prec) |> set_display(disp)
  end

  ## Decimal to Dec
  def new(%Decimal{} = dec, prec, disp) when is_integer(prec) and prec >= 0 do
    do_normalize(dec.sign * dec.coef, -dec.exp, prec, disp, true)
  end

  ## Integer to Dec
  def new(magnitude, prec, disp) when is_integer(magnitude) and prec >= 0 do
    init(magnitude * int_pow10(prec), prec, disp)
  end

  @doc """
  Same as `new(dec, prec, disp)`, except it will fail if the precision
  must be rounded

  ## Examples
    iex> Dec.new!(Decimal.new("0.1600"), 1)
    ** (ArgumentError) Change of precision in Dec<0.1600> from 4 to 1 would loose precision!
  """
  @spec new!(integer | Decimal.t | float | String.t, non_neg_integer, boolean) :: t
  @spec new!(integer | Decimal.t | float | String.t, non_neg_integer) :: t
  def new!(dec, prec, disp \\ false)

  def new!(%Decimal{} = dec, prec, disp)
      when is_integer(prec) and prec >= 0 do
    do_normalize(dec.sign * dec.coef, -dec.exp, prec, disp, false)
  end

  def new!(str, prec, disp) when is_binary(str) do
    res = from_string(str)
    do_normalize(res.magnitude, res.precision, prec, disp, false)
  end

  def new!(dec, prec, disp), do: new(dec, prec, disp)

  @doc """
  Set the magnitude and precision verbatim without any adjustments

  ## Examples
    iex> Dec.verbatim_new(1, 2, true)
    %Dec{magnitude: 1, precision: 2, display: "0.01"}
  """
  @spec verbatim_new(mag :: integer, prec :: non_neg_integer, disp :: boolean) :: t
  @spec verbatim_new(mag :: integer, prec :: non_neg_integer) :: t
  def verbatim_new(mag, prec, disp \\ false) when is_integer(mag) and prec >= 0 do
    init(mag, prec, disp)
  end

  @doc """
  Convert string to Dec by deriving the precision from the position of "."

  ## Examples

    iex> Dec.from_string("0.12")
    %Dec{display: "0.12", precision: 2, magnitude: 12}

    iex> Dec.from_string("12")
    %Dec{display: "12", precision: 0, magnitude: 12}
  """
  @spec from_string(String.t) :: t
  def from_string(str) when is_binary(str) do
    case String.split(str, ".") do
      [mag] ->
        m = String.to_integer(mag)
        %__MODULE__{magnitude: m, precision: 0, display: str}

      [mag, frac] ->
        m = :erlang.binary_to_integer(mag)
        e = :erlang.binary_to_integer(frac)
        prec = String.length(frac)
        %__MODULE__{magnitude: m * int_pow10(prec) + e, precision: prec, display: str}
    end
  end

  @doc """
  Convert string to Dec using given precision. Precision is rounded.

  ## Examples
    iex> Dec.new("123.0543", 2, true)
    %Dec{display: "123.05", precision: 2, magnitude: 12305}
  """
  @spec from_string(String.t, non_neg_integer, boolean) :: t
  @spec from_string(String.t, non_neg_integer) :: t
  def from_string(str, prec, disp \\ false)

  def from_string(s, prec, disp)
    when is_binary(s) and is_boolean(disp) and prec >= 0, do: s2d(s, prec, disp)

  @doc "Same as new(float, prec, disp)"
  def from_float(float, prec, disp \\ false) when is_float(float) and is_integer(prec),
    do: normalize(float, prec) |> set_display(disp)

  @doc "Convert decimal to Dec and allow to lose precision in conversion"
  def from_decimal(%Decimal{} = dec, prec, disp \\ false),
    do: from_float(Decimal.to_float(dec), prec, disp)

  ##----------------------------------------------------------------------------
  ## Conversion Functions
  ##----------------------------------------------------------------------------

  @doc "Output stringified value"
  def to_string(  %__MODULE__{} = q), do: set_display(q).display

  @doc "Output stringified value as char list"
  def to_charlist(%__MODULE__{} = q), do: to_string(q) |> String.to_charlist

  @doc """
  Convert the quantity to float

  ## Examples
    iex> Dec.from_string("0.01") |> Dec.to_float
    0.01
  """
  def to_float(%__MODULE__{magnitude: m, precision: e}), do: m * :math.pow(10, -e)

  @spec to_decimal(t) :: Decimal.t
  @doc """
  Converts a Dec to a Decimal

  ## Examples
    iex> Dec.new("0.12") |> Dec.to_decimal |> Decimal.to_string
    "0.12"
  """
  def to_decimal(%__MODULE__{} = dec) do
    sign = if(dec.magnitude >= 0, do: 1, else: -1)
    Decimal.new(sign, dec.magnitude, -dec.precision)
  end

  ##----------------------------------------------------------------------------
  ## Normalization Functions
  ##----------------------------------------------------------------------------

  @spec normalize(t | float, non_neg_integer) :: t
  @doc """
  Normalize the quantity precressed either as Dec{} or floating point
  number to the given precision

  ## Examples
    iex> Dec.normalize(0.16999999999, 2) |> Dec.set_display
    %Dec{display: "0.17", precision: 2, magnitude: 17}

    iex> Dec.new("0.1600") |> Dec.normalize(3)
    %Dec{display: "0.160", precision: 3, magnitude: 160}

    iex> Dec.new("0.1600", 4, true) |> Dec.normalize(1)
    %Dec{display: "0.2", precision: 1, magnitude: 2}

    iex> Dec.new("0.1600") |> Dec.normalize(2)
    %Dec{display: "0.16", precision: 2, magnitude: 16}

    iex> Dec.new("0.1600") |> Dec.normalize(1)
    %Dec{display: "0.2", precision: 1, magnitude: 2}
  """
  def normalize(%__MODULE__{precision: prec} = q, prec), do: q

  def normalize(%__MODULE__{} = q, prec) when is_integer(prec) and prec >= 0 do
    do_normalize(q.magnitude, q.precision, prec, !is_nil(q.display), true)
  end

  def normalize(q, prec) when is_float(q) and is_integer(prec) and prec >= 0 do
    new_magnitude = (q * int_pow10(prec)) |> round
    %__MODULE__{magnitude: new_magnitude, precision: prec}
  end

  @doc """
  Normalize the quantity precressed either as Dec{} or floating point
  number to the given precision

  ## Examples
    iex> Dec.normalize!(0.16999999999, 2) |> Dec.set_display
    %Dec{display: "0.17", precision: 2, magnitude: 17}

    iex> Dec.new("0.1600", 4, true) |> Dec.normalize!(3)
    %Dec{display: "0.160", precision: 3, magnitude: 160}

    iex> Dec.new("0.1600") |> Dec.normalize!(2)
    %Dec{display: "0.16", precision: 2, magnitude: 16}

    iex> Dec.new("0.1600") |> Dec.normalize!(1)
    ** (ArgumentError) Change of precision in Dec<0.1600> from 4 to 1 would loose precision!
  """
  @spec normalize!(t | float, non_neg_integer) :: t
  def normalize!(%__MODULE__{precision: prec} = q, prec), do: normalize(q, prec)

  def normalize!(%__MODULE__{} = q, prec) when is_integer(prec) and prec >= 0 do
    do_normalize(q.magnitude, q.precision, prec, !is_nil(q.display), false)
  end

  def normalize!(q, prec) when is_float(q) and is_integer(prec) and prec >= 0 do
    normalize(q, prec)
  end

  ##----------------------------------------------------------------------------
  ## Arithmetic Functions
  ##----------------------------------------------------------------------------

  @spec mult(t, t) :: t
  @spec mult(t, t, non_neg_integer) :: t
  @spec mult(t, t, non_neg_integer, boolean) :: t
  @doc """
  Multiplication of two decimals. By default, we use the first decimal's
  precision as the precision of the end result.

  ## Examples
    iex> Dec.new(10, 2) |> Dec.mult(Dec.new(5, 2)) |> Dec.to_string()
    "50.00"

    iex> Dec.new("1.5", 2) |> Dec.mult(Dec.new("2.0", 2), 1) |> Dec.to_string()
    "3.0"
  """
  def mult(%__MODULE__{} = d1, %__MODULE__{} = d2),
    do: mult(d1, d2, Kernel.max(d1.precision, d2.precision))

  def mult(%__MODULE__{} = q1, %__MODULE__{} = q2, precision, display \\ false)
      when precision >= 0
  do
    # (x/10^p1) * (y/10^p2) = (x*y) * (10^(p1+p2))
    magnitude = q1.magnitude * q2.magnitude
    digits    = q1.precision + q2.precision - precision
    magnitude =
      cond do
        digits > 0 ->
          divisor = int_pow10(digits)
          q = Kernel.div(magnitude, divisor)
          r = Kernel.rem(magnitude, divisor)
          # Round half-away-from-zero: if abs(r)*2 >= abs(divisor), adjust by sign
          if Kernel.abs(r) * 2 >= divisor do
            q + (if magnitude >= 0, do: 1, else: -1)
          else
            q
          end
        digits < 0 ->  magnitude * int_pow10(-digits)
        true       ->  magnitude
      end
    init(magnitude, precision, display)
  end

  @spec div(t, t) :: t
  @spec div(t, t, non_neg_integer) :: t
  @spec div(t, t, non_neg_integer, boolean) :: t
  @doc """
  Division of two decimals. By default, we use the first decimal's
  precision as the precision of the end result.

  ## Examples
    iex> Dec.new(100, 2) |> Dec.div(Dec.new(4, 2)) |> Dec.to_string()
    "25.00"

    iex> Dec.new(10, 2) |> Dec.div(Dec.new(3, 2), 2) |> Dec.to_string()
    "3.33"
  """
  def div(%__MODULE__{}=d1, %__MODULE__{}=d2),
    do: div(d1, d2, Kernel.max(d1.precision, d2.precision))

  @doc "Division of two quantities of the same precision"
  def div(%__MODULE__{}=d1, %__MODULE__{}=d2, precision, display \\ false)
      when precision >= 0
  do
    # We use the following formula for integer division, where the last
    # multiplication and division by 10 is done so that we can determine if
    # rounding is needed. Use this formula: (x/10^p1) / (y/10^p2) = (x *
    # 10^(p2-p1)) * 10 / y / 10
    prec   = precision + d2.precision - d1.precision + 1
    result =
      if prec > 0 do
        magnitude = d1.magnitude * int_pow10(prec)
        result    = Kernel.div(magnitude, d2.magnitude)
        # Check last digit for rounding (half-away-from-zero)
        last_digit = Kernel.abs(Kernel.rem(result, 10))
        increment = if last_digit >= 5 do
          if result >= 0, do: 1, else: -1
        else
          0
        end
        Kernel.div(result, 10) + increment
      else
        prec     = prec - 1
        numerator = d1.magnitude * int_pow10(prec)
        divisor   = d2.magnitude
        q = Kernel.div(numerator, divisor)
        r = Kernel.rem(numerator, divisor)
        # Round half-away-from-zero
        if Kernel.abs(r) * 2 >= Kernel.abs(divisor) do
          q + (if numerator >= 0, do: 1, else: -1)
        else
          q
        end
      end
    init(result, precision, display)
  end

  @spec add(t, t) :: t
  @doc """
  Addition of two quantities.

  ## Examples
    iex> Dec.new(10, 2) |> Dec.add(Dec.new(5, 2)) |> Dec.to_string()
    "15.00"

    iex> Dec.new("10.50", 2) |> Dec.add(Dec.new("5.25", 2)) |> Dec.to_string()
    "15.75"
  """
  def add(%__MODULE__{} = q1, %__MODULE__{} = q2) do
    precision = Kernel.max(q1.precision, q2.precision)
    add(q1, q2, precision)
  end

  @spec add(t, t, non_neg_integer) :: t
  def   add(%__MODULE__{} = q1, %__MODULE__{} = q2, precision)
  when is_integer(precision) and precision >= 0 do
    q1_normalized = normalize(q1, precision)
    q2_normalized = normalize(q2, precision)
    new_magnitude = q1_normalized.magnitude + q2_normalized.magnitude
    verbatim_new(new_magnitude, precision)
  end

  @spec sub(t, t) :: t
  @doc """
  Subtraction of two quantities. Negative numbers are not fully supported.

  ## Examples
    iex> Dec.new(15, 2) |> Dec.sub(Dec.new(5, 2)) |> Dec.to_string()
    "10.00"

    iex> Dec.new("20.50", 2) |> Dec.sub(Dec.new("5.25", 2)) |> Dec.to_string()
    "15.25"
  """
  def sub(%__MODULE__{} = q1, %__MODULE__{} = q2) do
    precision = Kernel.max(q1.precision, q2.precision)
    sub(q1, q2, precision)
  end

  @spec sub(t, t, non_neg_integer) :: t
  def sub(%__MODULE__{} = q1, %__MODULE__{} = q2, precision)
  when is_integer(precision) and precision >= 0 do
    q1_normalized = normalize(q1, precision)
    q2_normalized = normalize(q2, precision)
    new_magnitude = q1_normalized.magnitude - q2_normalized.magnitude
    verbatim_new(new_magnitude, precision)
  end

  @spec rem(t, t) :: t
  @doc """
  Return the remainder after division of two decimals.

  ## Examples
    iex> Dec.new(10, 2) |> Dec.rem(Dec.new(3, 2)) |> Dec.to_string()
    "1.00"

    iex> Dec.new("10.5", 1) |> Dec.rem(Dec.new("3.0", 1)) |> Dec.to_string()
    "1.5"
  """
  def rem(%__MODULE__{} = q1, %__MODULE__{} = q2) do
    # (q1 / q2) truncated, then q1 - (truncated * q2)
    prec = Kernel.max(q1.precision, q2.precision)
    n1 = normalize(q1, prec)
    n2 = normalize(q2, prec)
    quotient = Kernel.div(n1.magnitude, n2.magnitude)
    remainder = n1.magnitude - quotient * n2.magnitude
    verbatim_new(remainder, prec)
  end

  @spec negate(t) :: t
  @doc """
  Return the negation of a decimal (flip the sign).

  ## Examples
    iex> Dec.new(5, 2) |> Dec.negate() |> Dec.to_string()
    "-5.00"

    iex> Dec.verbatim_new(-100, 2) |> Dec.negate() |> Dec.to_string()
    "1.00"
  """
  def negate(%__MODULE__{magnitude: m} = q), do: struct(q, magnitude: -m)

  @spec ceil(t) :: t
  @doc """
  Round up to the nearest integer (toward positive infinity).

  ## Examples
    iex> Dec.new("1.1", 1) |> Dec.ceil() |> Dec.to_string()
    "2"

    iex> Dec.new("1.0", 1) |> Dec.ceil() |> Dec.to_string()
    "1"

    iex> Dec.new("-1.1", 1) |> Dec.ceil() |> Dec.to_string()
    "-1"
  """
  def ceil(%__MODULE__{magnitude: m, precision: p}) when p == 0, do: verbatim_new(m, 0)
  def ceil(%__MODULE__{magnitude: m, precision: p}) do
    divisor = int_pow10(p)
    quotient = Kernel.div(m, divisor)
    remainder = Kernel.rem(m, divisor)
    # Round up (toward +∞) only if there's a positive remainder
    result = if remainder > 0, do: quotient + 1, else: quotient
    verbatim_new(result, 0)
  end

  @spec floor(t) :: t
  @doc """
  Round down to the nearest integer (toward negative infinity).

  ## Examples
    iex> Dec.new("1.9", 1) |> Dec.floor() |> Dec.to_string()
    "1"

    iex> Dec.new("1.0", 1) |> Dec.floor() |> Dec.to_string()
    "1"

    iex> Dec.new("-1.9", 1) |> Dec.floor() |> Dec.to_string()
    "-2"
  """
  def floor(%__MODULE__{magnitude: m, precision: p}) when p == 0, do: verbatim_new(m, 0)
  def floor(%__MODULE__{magnitude: m, precision: p}) do
    divisor = int_pow10(p)
    quotient = Kernel.div(m, divisor)
    remainder = Kernel.rem(m, divisor)
    # Round down (toward -∞): if negative magnitude with nonzero remainder, go more negative
    result = if remainder != 0 and m < 0, do: quotient - 1, else: quotient
    verbatim_new(result, 0)
  end

  @spec truncate(t) :: t
  @doc """
  Truncate to integer by dropping decimal places without rounding (toward zero).

  ## Examples
    iex> Dec.new("1.9", 1) |> Dec.truncate() |> Dec.to_string()
    "1"

    iex> Dec.new("-1.9", 1) |> Dec.truncate() |> Dec.to_string()
    "-1"
  """
  def truncate(%__MODULE__{magnitude: m, precision: p}) when p == 0, do: verbatim_new(m, 0)
  def truncate(%__MODULE__{magnitude: m, precision: p}) do
    divisor = int_pow10(p)
    quotient = Kernel.div(m, divisor)
    verbatim_new(quotient, 0)
  end

  @spec clamp(t, t, t) :: t
  @doc """
  Constrain a decimal value between a minimum and maximum.

  ## Examples
    iex> Dec.clamp(Dec.new(5, 1), Dec.new(0, 0), Dec.new(10, 0)) |> Dec.to_string()
    "5.0"

    iex> Dec.clamp(Dec.new(-5, 1), Dec.new(0, 0), Dec.new(10, 0)) |> Dec.to_string()
    "0"

    iex> Dec.clamp(Dec.new(15, 1), Dec.new(0, 0), Dec.new(10, 0)) |> Dec.to_string()
    "10"
  """
  def clamp(%__MODULE__{} = value, %__MODULE__{} = min_val, %__MODULE__{} = max_val) do
    cond do
      lt?(value, min_val) -> min_val
      gt?(value, max_val) -> max_val
      true -> value
    end
  end

  @spec scale(t, integer) :: t
  @doc """
  Scale a decimal by multiplying by 10^n (adjusting precision accordingly).

  ## Examples
    iex> Dec.new("1.23", 2) |> Dec.scale(2) |> Dec.to_string()
    "1.2300"

    iex> Dec.new("12345", 2) |> Dec.scale(-1) |> Dec.to_string()
    "12345.0"
  """
  def scale(%__MODULE__{magnitude: m, precision: p} = q, n) when is_integer(n) do
    if n > 0 do
      new_magnitude = m * int_pow10(n)
      new_precision = p + n
      struct(q, magnitude: new_magnitude, precision: new_precision, display: nil)
    else
      new_precision = p + n
      if new_precision < 0 do
        raise ArgumentError, "Scale would result in negative precision"
      end
      divisor = int_pow10(-n)
      new_magnitude = Kernel.div(m, divisor)
      struct(q, magnitude: new_magnitude, precision: new_precision, display: nil)
    end
  end

  ##----------------------------------------------------------------------------
  ## Comparison Functions
  ##----------------------------------------------------------------------------

  @spec min(t, t) :: t
  @doc "Return the minimum of the two numbers"
  def min(%__MODULE__{} = q1, %__MODULE__{} = q2) do
    {n1, n2} = scaled_mags(q1, q2)
    n1 <= n2 && q1 || q2
  end

  @spec max(t, t) :: t
  @doc "Return the maximum of the two numbers"
  def max(%__MODULE__{} = q1, %__MODULE__{} = q2) do
    {n1, n2} = scaled_mags(q1, q2)
    n1 >= n2 && q1 || q2
  end

  @spec eq?(t, t) :: boolean
  @doc "Return true if two numbers have identical value"
  def eq?(%__MODULE__{precision: p, magnitude: m},
          %__MODULE__{precision: p, magnitude: m}), do: true

  def eq?(%__MODULE__{precision: p} = q1, %__MODULE__{precision: p} = q2), do:
    q1.magnitude == q2.magnitude

  def eq?(%__MODULE__{} = q1, %__MODULE__{} = q2) do
    {n1, n2} = scaled_mags(q1, q2)
    n1 == n2
  end

  @spec ne?(t, t) :: boolean
  @doc "Return true if two numbers don't have identical value"
  def ne?(d1, d2), do: not eq?(d1, d2)

  @spec lt?(t, t) :: boolean
  @doc "Return true if `d1` is less then `d2`"
  def lt?(d1, d2) do
    {n1, n2} = scaled_mags(d1, d2)
    n1 < n2
  end

  @spec le?(t, t) :: boolean
  @doc "Return true if `d1` is less then or equal to `d2`"
  def le?(d1, d2) do
    {n1, n2} = scaled_mags(d1, d2)
    n1 <= n2
  end

  @spec gt?(t, t) :: boolean
  @doc "Return true if `d1` is greater then `d2`"
  def gt?(d1, d2) do
    {n1, n2} = scaled_mags(d1, d2)
    n1 > n2
  end

  @spec ge?(t, t) :: boolean
  @doc "Return true if `d1` is greater then or equal to `d2`"
  def ge?(d1, d2) do
    {n1, n2} = scaled_mags(d1, d2)
    n1 >= n2
  end

  @spec cmp(t, t) :: -1 | 0 | 1
  @doc """
  Performs three-way comparison of two quantities.
  Returns -1,0,1 if the first argument is less,equal,greater than the second.
  """
  def cmp(q1, q2) do
    {n1, n2} = scaled_mags(q1, q2)
    (n1 < n2 && -1) || (n1 > n2 && 1) || 0
  end

  @spec compare(t, t) :: :lt | :eq | :gt
  @doc """
  Performs three-way comparison of two quantities.
  Returns :lt,:eq,:gt if the first argument is less,equal,greater than the second.
  """
  def compare(%Dec{magnitude: m, precision: p}, %Dec{magnitude: m, precision: p}), do: :eq
  def compare(nil, nil),                  do: :eq
  def compare(nil, dec) when is_dec(dec), do: :lt
  def compare(dec, nil) when is_dec(dec), do: :gt
  def compare(q1, q2) do
    {n1, n2} = scaled_mags(q1, q2)

    cond do
      n1 < n2 -> :lt
      n1 > n2 -> :gt
      true    -> :eq
    end
  end

  ##----------------------------------------------------------------------------
  ## Display Functions
  ##----------------------------------------------------------------------------

  @spec set_display(t) :: t
  @doc "Set the `display` as the string representation of the given quantity"
  def set_display(%__MODULE__{display: nil} = q), do:
    struct(q, display: get_display(q))

  def  set_display(dec),        do: dec
  defp set_display(dec,  true), do: set_display(dec)
  defp set_display(dec, false), do: dec

  @spec get_display(t) :: String.t
  def get_display(%__MODULE__{display: d}) when is_binary(d), do: d

  def get_display(%__MODULE__{display: nil} = dec) do
    ## generate base string
    base_str = Integer.to_string(dec.magnitude)

    ## Add decimal point (digit strings are ASCII, so byte_size == length)
    len = byte_size(base_str)
    dec_pos = len - dec.precision
    add_decimal(base_str, dec_pos, len)
  end

  @doc """
  Return a compact string representation of a Dec where trailing zeros are
  dropped when possible and the resulting number has at least `minp` precision.

  ## Example
    eix> Dec.new("1.23000") |> Dec.get_dispay(2)
    "1.23"
    eix> Dec.new("1.23000") |> Dec.get_dispay(3)
    "1.230"
  """
  @spec get_display(t, non_neg_integer) :: String.t
  def get_display(%__MODULE__{}=d, minp) when is_integer(minp) and minp >= 0, do:
    get_display(d, minp, div10(d))

  ##----------------------------------------------------------------------------
  ## Accessor Functions
  ##----------------------------------------------------------------------------

  @spec precision(t) :: non_neg_integer
  def   precision(%{precision: prec}), do: prec

  @spec magnitude(t) :: non_neg_integer
  def   magnitude(%{magnitude: mag}),  do: mag

  ##----------------------------------------------------------------------------
  ## Utility Functions
  ##----------------------------------------------------------------------------

  @spec zero?(t) :: boolean
  @doc "Return true if the value is zero"
  def zero?(%__MODULE__{magnitude: m}), do: m == 0

  @spec positive?(t) :: boolean
  @doc "Return true if the value is greater than zero"
  def positive?(%__MODULE__{magnitude: m}), do: m > 0

  @spec negative?(t) :: boolean
  @doc "Return true if the value is less than zero"
  def negative?(%__MODULE__{magnitude: m}), do: m < 0

  @spec abs(t) :: t
  @doc "Return the absolute value"
  def abs(%__MODULE__{magnitude: m} = q), do: struct(q, magnitude: Kernel.abs(m))

  @spec round(t, non_neg_integer) :: t
  @doc """
  Round the decimal to the given precision.

  Equivalent to `normalize/2` but with clearer semantics for rounding operations.

  ## Examples
    iex> Dec.new("1.23456", 5) |> Dec.round(2) |> Dec.to_string()
    "1.23"
  """
  @spec round(t, non_neg_integer, boolean) :: t
  def round(%__MODULE__{} = q, prec, disp \\ false) when is_integer(prec) and prec >= 0,
    do: normalize(q, prec) |> set_display(disp)

  ##----------------------------------------------------------------------------
  ## Private Functions
  ##----------------------------------------------------------------------------

  defp init(mag, prec, display) do
    %__MODULE__{magnitude: mag, precision: prec}
    |> set_display(display)
  end

  ## Scale both magnitudes to their common (max) precision and return them as a
  ## pair of integers. No structs are allocated, so this is cheap on the hot
  ## comparison path.
  defp scaled_mags(%{magnitude: m1, precision: p1}, %{magnitude: m2, precision: p2}) do
    p  = Kernel.max(p1, p2)
    n1 = (p != p1 && m1 * int_pow10(p - p1)) || m1
    n2 = (p != p2 && m2 * int_pow10(p - p2)) || m2
    {n1, n2}
  end

  defp s2d("",  prec, disp), do: verbatim_new(0, prec, disp)
  defp s2d(s,   0,    disp), do:
    verbatim_new(String.split(s, ".") |> hd |> String.to_integer, 0, disp)
  defp s2d(str, prec, disp) do
    len = byte_size(str)
    mag =
      case :binary.match(str, ".") do
        {pos, _} ->
          frac_len = len - pos - 1
          if (prec >= frac_len) do
            # precision is greater than the fractional part: fill with 0's
            n = :binary.replace(str, ".", "") |> String.to_integer
            n * int_pow10(prec - frac_len)
          else
            # Split string by taking digits that represent the magnitude
            pos = pos + prec + 1
            {s, t} = String.split_at(str, pos)
            n = :binary.replace(s, ".", "") |> String.to_integer
            # Round the remaining fractional part that is dropped
            case t do
              <<i, _::binary>> when i >= ?5 -> n + 1
              _ -> n
            end
          end
        :nomatch when prec > 0 ->
          String.to_integer(str) * int_pow10(prec)
        :nomatch ->
          String.to_integer(str)
      end

    verbatim_new(mag, prec, disp)
  end

  defp get_display(%{precision: p} = dec, mp, {_,r}) when p <= mp or r != 0, do:
    get_display(dec)

  defp get_display(%{precision: p}, minp, {n,_}) do
    dec = %__MODULE__{magnitude: n, precision: p-1}
    get_display(dec, minp, div10(dec))
  end

  defp div10(%{magnitude: m} = dec) do
    n = Kernel.div(dec.magnitude, 10)
    {n, m - n*10}
  end

  ## Returns an integer 10^n, except when n < 0, in which case it returns a float.
  ## Common non-negative exponents are resolved in constant time via a lookup
  ## table; larger ones fall back to recursion.
  def int_pow10(0),  do: 1
  def int_pow10(1),  do: 10
  def int_pow10(2),  do: 100
  def int_pow10(3),  do: 1_000
  def int_pow10(4),  do: 10_000
  def int_pow10(5),  do: 100_000
  def int_pow10(6),  do: 1_000_000
  def int_pow10(7),  do: 10_000_000
  def int_pow10(8),  do: 100_000_000
  def int_pow10(9),  do: 1_000_000_000
  def int_pow10(10), do: 10_000_000_000
  def int_pow10(11), do: 100_000_000_000
  def int_pow10(12), do: 1_000_000_000_000
  def int_pow10(13), do: 10_000_000_000_000
  def int_pow10(14), do: 100_000_000_000_000
  def int_pow10(15), do: 1_000_000_000_000_000
  def int_pow10(n) when n > 0, do: 10 * int_pow10(n - 1)
  def int_pow10(n), do: :math.pow(10, n)

  defp add_decimal(str, 0,  _len), do: "0." <> str
  defp add_decimal(str, len, len), do: str

  defp add_decimal(str, dec_pos, _len) when dec_pos > 0 do
    case String.split_at(str, dec_pos) do
      {start,     ""} -> start <> ".0"
      {start, ending} -> start <> "." <> ending
    end
  end

  ## case: dec_pos < 0
  defp add_decimal(base_str, dec_pos, _len) do
    leading_zeros = String.pad_leading("", Kernel.abs(dec_pos), "0")
    "0." <> leading_zeros <> base_str
  end

  ## This function avoids doing floating point math to round the Dec to the
  ## given `new_prec` precision.  When `force` is true the operation is allowed
  ## to loose precision.
  defp do_normalize(mag, prec, prec, disp, _force), do:
    verbatim_new(mag, prec, disp)
  defp do_normalize(mag, prec, new_prec, disp, _force) when prec < new_prec, do:
    verbatim_new(mag * int_pow10(new_prec-prec), new_prec, disp)
  defp do_normalize(mag, prec, new_prec, disp, force) when new_prec >= 0 do
    divisor0  = int_pow10(prec - new_prec - 1)
    divisor   = 10*divisor0
    n         = Kernel.div(mag, divisor)
    mag_diff  = mag - n * divisor
    cond do
      mag_diff === 0 ->
        # The rounded magnitude is same as the original (e.g. (1600 / 100 * 100)
        # == 1600 versus (1610 / 100 * 100) != 1610)
        verbatim_new(n, new_prec, disp)
      force ->
        # Force rounding (half-away-from-zero)
        remainer  = Kernel.rem(mag, divisor)
        last_dig  = Kernel.abs(Kernel.div(Kernel.abs(remainer), divisor0))
        n = if last_dig >= 5 do
          n + (if mag >= 0, do: 1, else: -1)
        else
          n
        end
        verbatim_new(n, new_prec, disp)
      true ->
        raise ArgumentError, message:
          "Change of precision in Dec<#{verbatim_new(mag, prec, true).display}> "
          <> "from #{prec} to #{new_prec} would loose precision!"
    end
  end
end

## Support for serializing Dec via stringification protocol
defimpl String.Chars, for: Dec do
  def to_string(q),      do: Dec.to_string(q)
end

## Support for serializing Dec via Jason encoding protocol (if available)
if Code.ensure_compiled(Jason) == {:ok, Jason} do
  defimpl Jason.Encoder, for: Dec do
    def encode(q, _opts), do: "\"" <> Dec.to_string(q) <> "\""
  end
end

## Support for serializing Dec via Glazer encoding protocol (if available)
if Code.ensure_compiled(Glazer.JSON.Encoder) == {:ok, Glazer.JSON.Encoder} do
  defimpl Glazer.JSON.Encoder, for: Dec do
    def encode(q, _opts),  do: "\"" <> Dec.to_string(q) <> "\""
  end
end

defimpl Inspect, for: Dec do
  def inspect(q, _opts) do
    display = Dec.to_string(q)
    "Dec.new(\"#{display}\", #{q.precision})"
  end
end
