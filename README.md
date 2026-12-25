# Utex

A collection of utility modules for Elixir.

## Modules

### Dec — Fixed-Point Decimal Arithmetic

`Dec` provides fast, lightweight fixed-point decimal arithmetic optimized for financial price representation. It's designed for the common case: **non-negative values at fixed precision** (prices, fees, quantities, amounts).

#### When to Use Dec

- **Financial calculations** — prices, quantities, amounts, fees
- **Fixed precision** — 2 decimals for USD, 3 for cryptographic units, etc.
- **Performance matters** — Dec is faster than `Decimal` for fixed-precision operations
- **Non-negative values** — prices and quantities are typically non-negative

#### When to Use Decimal

- **Arbitrary precision** — unlimited decimal places
- **Variable precision** — operations change precision
- **Special values** — infinity, NaN support needed
- **Database integration** — Ecto support
- **Negatives are common** — balance calculations with debits/credits

#### Quick Start

```elixir
# Creation
Dec.new(100, 2)                   # $100.00
Dec.from_string("12.34")          # Precision inferred from string
Dec.new("12.34", 2)               # Explicit precision, rounds if needed

# Arithmetic (preserves precision by default)
Dec.add(Dec.new(10, 2), Dec.new(5, 2))       # $15.00
Dec.mult(Dec.new("2.5", 2), Dec.new("4", 2)) # $10.00
Dec.div(Dec.new(100, 2), Dec.new(3, 2), 2)   # $33.33

# Comparisons (fast, allocation-free)
Dec.lt?(price, max_price)
Dec.eq?(amount, expected)
Enum.sort(prices, &Dec.compare/2)

# Rounding and normalization
Dec.ceil(value)                   # Round toward +∞
Dec.floor(value)                  # Round toward -∞
Dec.normalize(value, 3)           # Adjust to 3 decimal places
```

#### Design

- **Internal representation**: Two integers (magnitude and precision)
  - `Dec.new("12.34", 2)` → `%Dec{magnitude: 1234, precision: 2}`
  - Compact and cache-friendly
- **Pure integer arithmetic**: No floating-point, no rounding errors
- **Fixed precision**: Set at creation, preserved across operations
- **Deterministic**: Same inputs always produce identical outputs

#### Features

- Arithmetic: `add/2`, `sub/2`, `mult/2`, `mult/3`, `div/2`, `div/3`, `rem/2`, `negate/1`
- Rounding: `ceil/1`, `floor/1`, `truncate/1`, `clamp/3`, `scale/2`
- Comparison: `eq?/2`, `ne?/2`, `lt?/2`, `le?/2`, `gt?/2`, `ge?/2`, `cmp/2`, `compare/2`, `min/2`, `max/2`
- Conversion: `to_string/1`, `to_float/1`, `to_decimal/1`, `from_string/1`, `from_decimal/2`
- Normalization: `normalize/2`
- Utilities: `zero?/1`, `positive?/1`, `negative?/1`, `magnitude/1`, `precision/1`

#### Performance

- **Allocation-free comparisons** — no temporary structs created
- **Constant-time power-of-10** — lookup table for exponents 0–15 (covers all practical precisions)
- **Pure integer math** — no floating-point overhead
- **Lightweight** — 2 integers per value vs. variable-size `Decimal`

#### Installation

Add to `mix.exs`:

```elixir
def deps do
  [
    {:utex, git: "https://github.com/..."}
  ]
end
```

#### Examples

**Price calculations**

```elixir
unit_price = Dec.from_string("19.99")
quantity = Dec.new(5, 0)
total = Dec.mult(unit_price, quantity)         # $99.95
tax = Dec.mult(total, Dec.from_string("0.08")) # $7.996 → $8.00
final = Dec.add(total, Dec.normalize(tax, 2))  # $107.95
```

**Rounding**

```elixir
Dec.new("1.5", 1) |> Dec.ceil()  # 2
Dec.new("1.9", 1) |> Dec.floor() # 1
Dec.new("1.5", 1) |> Dec.truncate() # 1
```

**Comparisons**

```elixir
price = Dec.from_string("12.50")
max_price = Dec.from_string("15.00")
Dec.lt?(price, max_price)  # true

Enum.sort([Dec.new("3", 0), Dec.new("1", 0), Dec.new("2", 0)], &Dec.compare/2)
# [%Dec{magnitude: 1, precision: 0}, ...]
```

#### JSON Serialization

If `Jason` or `Glazer` is included as a dependency, `Dec` implements
`Jason.Encoder` or `Glazer.JSON.Encoder`

```elixir
Dec.from_string("12.34") |> Jason.encode!()  # "\"12.34\""
```

Jason and Glazer are optional — Dec works without them.

#### Limitations

- **Non-negative focus**: While negatives are supported (for credits, refunds, balance deltas), `Dec` was designed for prices and quantities which are typically non-negative.
- **Fixed precision**: Operations preserve input precision by default. Use `normalize/2` to change it.
- **No special values**: Does not support NaN or infinity.

#### Documentation

See the `Dec` moduledoc for comprehensive documentation:

```elixir
iex> h(Dec)
```

## License

MIT
