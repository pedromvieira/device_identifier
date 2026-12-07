defmodule DeviceIdentifier.RegexTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Regex, as: UARegex

  doctest DeviceIdentifier.Regex

  test "wrap/1 prepends Matomo boundary prefix" do
    assert UARegex.wrap("Chrome/(\\d+)") ==
             "(?:^|[^A-Z0-9\\-_]|[^A-Z0-9\\-]_|sprd-|MZ-)(?:Chrome/(\\d+))"
  end

  test "compile/1 and match/2 enforce boundary prefix and caseless matching" do
    {:ok, mp} = UARegex.compile("chrome/(\\d+\\.\\d+)")
    assert {:match, [_, "124.0"]} = UARegex.match(mp, "Mozilla/5.0 Chrome/124.0")
    assert :nomatch = UARegex.match(mp, "MyChrome/124.0")
    assert UARegex.match?(mp, "chrome/124.0")
    refute UARegex.match?(mp, "MyChrome/124.0")
  end

  test "compile!/1 raises ArgumentError on invalid regex" do
    assert_raise ArgumentError, fn ->
      UARegex.compile!("[unclosed")
    end
  end

  test "compile_raw/1 compiles without boundary prefix" do
    {:ok, mp} = UARegex.compile_raw("Chrome/(\\d+)")
    assert {:match, [_, "124"]} = UARegex.match(mp, "MyChrome/124")
  end

  test "interpolate/2 replaces capture placeholders and trims whitespace" do
    assert UARegex.interpolate(nil, ["full", "1"]) == ""
    assert UARegex.interpolate("Galaxy $1 $2", ["full", "S24", "Ultra"]) == "Galaxy S24 Ultra"
    assert UARegex.interpolate("$1.$2", ["full", "14"]) == "14."
  end

  test "normalize_version/1 replaces underscores, trims trailing dots, and maps empty to :unknown" do
    assert UARegex.normalize_version(nil) == :unknown
    assert UARegex.normalize_version(:unknown) == :unknown
    assert UARegex.normalize_version("") == :unknown
    assert UARegex.normalize_version(" . ") == :unknown
    assert UARegex.normalize_version("10_15_7") == "10.15.7"
    assert UARegex.normalize_version(" 14.0. ") == "14.0"
  end

  test "compare_versions/2 compares semantic version segments numerically" do
    assert UARegex.compare_versions("28", "28.0") == :eq
    assert UARegex.compare_versions("28.1", "28.2") == :lt
    assert UARegex.compare_versions("100.0", "28.0") == :gt
    assert UARegex.compare_versions("4.0a", "4.0b") == :lt
  end
end
