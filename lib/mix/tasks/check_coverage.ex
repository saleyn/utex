defmodule Mix.Tasks.CheckCoverage do
  @moduledoc "Verify test count meets minimum threshold (indicates good coverage)"
  use Mix.Task

  @minimum_tests 300

  def run(_args) do
    # Run tests and capture output
    {output, exit_code} = System.cmd("mix", ["test"], [])

    # Check exit code
    if exit_code == 0 do
      # Extract test count from output
      count_line =
        output
        |> String.split("\n")
        |> Enum.find(fn line ->
          String.match?(line, ~r/Result:/)
        end)

      if count_line do
        # Extract numbers from "Result: 327 passed (47 doctests, 280 tests)"
        passed = extract_count(count_line, "passed")

        if passed >= @minimum_tests do
          IO.puts("")

          IO.puts(
            "✓ Coverage check passed: #{passed} tests executed (threshold: #{@minimum_tests})"
          )

          IO.puts("  Adequate test coverage maintained")
        else
          raise "Coverage check failed: Only #{passed} tests (minimum: #{@minimum_tests})"
        end
      else
        raise "Could not determine test count from output"
      end
    else
      raise "Tests failed, coverage check skipped"
    end
  end

  defp extract_count(line, keyword) do
    case Regex.run(~r/(\d+)\s+#{keyword}/, line) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end
  end
end
