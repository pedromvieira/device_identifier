defmodule DeviceIdentifier.RuleIndexTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Regex, as: UARegex
  alias DeviceIdentifier.RuleIndex

  doctest DeviceIdentifier.RuleIndex

  describe "required_literals/1" do
    test "joins literal runs across single-alternative groups" do
      assert RuleIndex.required_literals("(?:Chrome)/(\\d+)") == ["chrome/"]
      assert RuleIndex.required_literals("Opera Mini(?:/att)?/?(\\d+)") == ["opera mini"]
    end

    test "returns the union of the alternatives" do
      assert RuleIndex.required_literals("Googlebot|bingbot") == ["googlebot", "bingbot"]
      assert RuleIndex.required_literals("Fire(?:fox|bird)") == ["fire"]
      assert RuleIndex.required_literals("(?:fox|bird)/(\\d+)") == ["fox", "bird"]
    end

    test "returns nil when an alternative has no literal" do
      assert RuleIndex.required_literals("Googlebot|[a-z]+bot") == ["googlebot", "bot"]
      assert RuleIndex.required_literals("Googlebot|\\d+") == nil
    end

    test "drops optional items and ends runs after repeated items" do
      assert RuleIndex.required_literals("Tab(?:let)?s") == ["tab"]
      assert RuleIndex.required_literals("ab*cdef") == ["cdef"]
      assert RuleIndex.required_literals("abcd+ef") == ["abcd"]
      assert RuleIndex.required_literals("abc{2,3}xy") == ["abc"]
      assert RuleIndex.required_literals("abc{0,3}xy") == ["xy"]
      assert RuleIndex.required_literals("(?:Galaxy)+ Tab") == ["galaxy"]
      assert RuleIndex.required_literals("(?:Galaxy|Note)+ Tab") == [" tab"]
    end

    test "treats classes, escapes and assertions as breaks" do
      assert RuleIndex.required_literals("SM-[A-Z]\\d+") == ["sm-"]
      assert RuleIndex.required_literals("[\\]a-z]+Browser") == ["browser"]
      assert RuleIndex.required_literals("Safari(?!/537)") == ["safari"]
      assert RuleIndex.required_literals("(?<!like )Android") == ["android"]
      assert RuleIndex.required_literals("\\bMSIE\\b") == ["msie"]
      assert RuleIndex.required_literals("Crx\\x41Browser") == ["browser"]
      assert RuleIndex.required_literals("\\p{L}+Phone") == ["phone"]
    end

    test "reads escaped punctuation and quoted text as literals" do
      assert RuleIndex.required_literals("Version\\/(\\d+)\\.") == ["version/"]
      assert RuleIndex.required_literals("\\Qa.b\\E") == ["a.b"]
    end

    test "splits runs at non-ASCII characters" do
      assert RuleIndex.required_literals("Fedoraé") == ["fedora"]
      assert RuleIndex.required_literals("붉은별") == nil
    end

    test "reads named groups, atomic groups and inline options" do
      assert RuleIndex.required_literals("(?<name>Kindle)") == ["kindle"]
      assert RuleIndex.required_literals("(?P<name>Kindle)") == ["kindle"]
      assert RuleIndex.required_literals("(?>Kindle)") == ["kindle"]
      assert RuleIndex.required_literals("(?i)Kindle") == ["kindle"]
      assert RuleIndex.required_literals("(?-i:Kindle)") == ["kindle"]
    end

    test "returns nil for unsupported syntax" do
      assert RuleIndex.required_literals("(?x)Kin dle") == nil
      assert RuleIndex.required_literals("a{,3}bc") == nil
      assert RuleIndex.required_literals("(?(1)a|b)") == nil
      assert RuleIndex.required_literals("(*UCP)abc") == nil
      assert RuleIndex.required_literals("unbalanced)") == nil
      assert RuleIndex.required_literals("") == nil
    end

    test "every match of a pattern contains one of its literals" do
      cases = [
        {"(?:Chrome|CriOS)/(\\d+)", ["Mozilla CriOS/12", "chrome/1", "CHROME/99"]},
        {"Tab(?:let)?s?", ["Tablets", "tab", "TABLET"]},
        {"(?:SAMSUNG|Galaxy)[ _-]?(SM-[A-Z]\\d+)", ["Samsung SM-A1", "galaxy_SM-X9"]},
        {"Nexus (?:7|10)|Pixel C", ["Nexus 7", "pixel c"]},
        {"(?:Opera|OPR)[/ ](?:9.80.*Version/)?(\\d+)", ["OPR/90", "Opera/9.80 x Version/12"]}
      ]

      for {pattern, subjects} <- cases, subject <- subjects do
        mp = UARegex.compile!(pattern)
        literals = RuleIndex.required_literals(pattern)

        assert UARegex.match?(mp, subject), "#{pattern} should match #{subject}"

        assert Enum.any?(literals, &String.contains?(String.downcase(subject), &1)),
               "no literal of #{inspect(literals)} in #{subject}"
      end
    end
  end

  describe "find_value/6" do
    setup do
      sources = ["Googlebot", "bot", "\\d+", "Chrome"]
      rules = Enum.map(sources, &%{source: &1, regex: UARegex.compile!(&1)})
      %{index: RuleIndex.build([{:list, sources, rules}]), rules: rules}
    end

    defp first_match(index, rules, subject) do
      RuleIndex.find_value(index, :list, rules, subject, nil, fn rule ->
        if UARegex.match?(rule.regex, subject), do: rule.source
      end)
    end

    test "returns the first matching rule in rule order", %{index: index, rules: rules} do
      for subject <- ["Googlebot/2.1", "x bot", "Chrome/1", "Chrome", "nothing", "x 12"] do
        expected = Enum.find_value(rules, &if(UARegex.match?(&1.regex, subject), do: &1.source))
        assert first_match(index, rules, subject) == expected
        assert first_match(nil, rules, subject) == expected
      end
    end

    test "checks every rule for a non-ASCII subject", %{index: index, rules: rules} do
      assert RuleIndex.scan(index, "Chröme 1") == :all
      assert first_match(index, rules, "Chröme 1") == "\\d+"
    end

    test "uses the scan cached by prepare/2 for the same subject only", %{rules: rules} do
      indexed = [hd(rules), List.last(rules)]
      db = %{rule_index: RuleIndex.build([{:list, ["Googlebot", "Chrome"], indexed}])}
      prepared = RuleIndex.prepare(db, "Googlebot")

      assert {"Googlebot", %{list: [0]}} = prepared.rule_scan

      matcher = fn subject ->
        fn rule -> if UARegex.match?(rule.regex, subject), do: rule.source end
      end

      assert RuleIndex.find_rule(prepared, :list, [], "Chrome", matcher.("Chrome")) == "Chrome"

      assert RuleIndex.find_rule(prepared, :list, [], "Googlebot", matcher.("Googlebot")) ==
               "Googlebot"

      assert RuleIndex.find_rule(%{}, :list, rules, "Chrome", matcher.("Chrome")) == "Chrome"
    end
  end
end
