defmodule DeviceIdentifier.RuleIndex do
  @moduledoc """
  Literal prefilter that skips rules which cannot match a User-Agent.

  Most Matomo rules contain literal text that every match must include, such as
  `Googlebot` in `Googlebot(?:-Mobile)?/(\\d+[.\\d]*)`. `required_literals/1`
  derives such a set of literals from a pattern: every match of the pattern
  contains at least one literal of the set (compared case-insensitively). A
  rule whose literals are all absent from the User-Agent cannot match, so the
  parsers do not run its regex.

  `build/1` indexes the literals of one or more rule lists by their first
  three bytes. `scan/2` looks up every position of the lowercased User-Agent
  in that index once and returns the rules whose literals occur.
  `find_value/6` runs the caller's matcher on those candidates (plus the rules
  without derivable literals) in the original rule order. The first rule that
  matches is therefore the same rule a full scan finds, and the results stay
  identical.

  `DeviceIdentifier.Compiler` builds one index over all top-level rule lists
  (`:rule_index`) and one per device brand with many models (`:models_index`).
  `prepare/2` caches the scan of a User-Agent in the database map, so one
  `DeviceIdentifier.parse/2` call scans the User-Agent once for all parsers.

  The prefilter applies to pure-ASCII subjects only. Caseless Unicode matching
  lets non-ASCII characters match ASCII pattern letters (for example the Kelvin
  sign matches `k`), so a subject with any non-ASCII byte takes the full scan.
  """

  @key_size 3

  @typedoc "Identifies a rule: the key of its rule list and its position in that list."
  @type rule_ref :: {term(), non_neg_integer()}

  @typedoc "A literal and the rules that require it."
  @type entry :: {String.t(), [rule_ref()]}

  @typedoc "The candidate rule positions of each rule list, by key."
  @type scan :: %{term() => [non_neg_integer()]}

  @type t :: %__MODULE__{
          lists: %{term() => {tuple(), [non_neg_integer()]}},
          grams: %{String.t() => [entry()]},
          gram_sizes: [pos_integer()]
        }

  defstruct lists: %{}, grams: %{}, gram_sizes: []

  @doc """
  Builds an index over one or more rule lists.

  Each element of `lists` is `{key, sources, rules}`, where `sources` holds the
  regex source of each rule of `rules` in the same order.

  ## Examples

      iex> index = DeviceIdentifier.RuleIndex.build([{:bots, ["Googlebot", "\\\\d+"], [:google, :digits]}])
      iex> index.lists.bots
      {{:google, :digits}, [1]}

  """
  @spec build([{term(), [String.t()], [term()]}]) :: t()
  def build(lists) when is_list(lists) do
    analyzed =
      for {key, sources, rules} <- lists do
        unless length(sources) == length(rules),
          do: raise(ArgumentError, "sources and rules differ in length for #{inspect(key)}")

        literals = sources |> Enum.map(&required_literals/1) |> Enum.with_index()
        {key, rules, literals}
      end

    by_literal =
      for {key, _rules, literals} <- analyzed,
          {required, idx} when is_list(required) <- literals,
          literal <- required,
          reduce: %{} do
        acc -> Map.update(acc, literal, [{key, idx}], &[{key, idx} | &1])
      end

    grams =
      Enum.reduce(by_literal, %{}, fn {literal, refs}, acc ->
        entry = {literal, Enum.reverse(refs)}
        gram = binary_part(literal, 0, min(byte_size(literal), @key_size))
        Map.update(acc, gram, [entry], &[entry | &1])
      end)

    gram_sizes = grams |> Map.keys() |> Enum.map(&byte_size/1) |> Enum.uniq() |> Enum.sort()

    lists =
      Map.new(analyzed, fn {key, rules, literals} ->
        always = for {nil, idx} <- literals, do: idx
        {key, {List.to_tuple(rules), always}}
      end)

    %__MODULE__{lists: lists, grams: grams, gram_sizes: gram_sizes}
  end

  @doc """
  Returns `db` with the scan of `subject` cached, so that the parsers that look
  up rules for the same subject with `find_rule/5` scan it only once.
  """
  @spec prepare(map(), String.t()) :: map()
  def prepare(%{rule_index: %__MODULE__{} = index} = db, subject) when is_binary(subject),
    do: Map.put(db, :rule_scan, {subject, scan(index, subject)})

  def prepare(db, _subject), do: db

  @doc """
  Like `find_value/6` for the list `key` of a compiled database `db`.

  Uses the `:rule_index` of `db` and the scan cached by `prepare/2` when it was
  made for `subject`. A database without an index (for example, a hand-built
  one) runs `fun` on every rule of `rules`.
  """
  @spec find_rule(map(), term(), [term()], String.t(), (term() -> term())) :: term()
  def find_rule(%{rule_index: %__MODULE__{} = index} = db, key, rules, subject, fun) do
    scan =
      case db do
        %{rule_scan: {^subject, scan}} -> scan
        _ -> nil
      end

    find_value(index, key, rules, subject, scan, fun)
  end

  def find_rule(_db, _key, rules, _subject, fun), do: Enum.find_value(rules, fun)

  @doc """
  Returns the first truthy result of `fun` applied to the rules of list `key`
  in order, like `Enum.find_value/2`.

  `fun` runs only on the rules that can match `subject`, so it must return a
  falsy value for every rule whose regex does not match `subject`. `scan` is
  the result of `scan/2` for `subject`, or `nil` to scan here. When `index` is
  `nil` or the subject is not pure ASCII, `fun` runs on every rule of `rules`.
  """
  @spec find_value(t() | nil, term(), [term()], String.t(), scan() | :all | nil, (term() ->
                                                                                    term())) ::
          term()
  def find_value(nil, _key, rules, _subject, _scan, fun), do: Enum.find_value(rules, fun)

  def find_value(%__MODULE__{} = index, key, rules, subject, nil, fun),
    do: find_value(index, key, rules, subject, scan(index, subject), fun)

  def find_value(_index, _key, rules, _subject, :all, fun), do: Enum.find_value(rules, fun)

  def find_value(%__MODULE__{lists: lists}, key, _rules, _subject, scan, fun) do
    {rules, always} = Map.fetch!(lists, key)
    find_in(candidate_ids(scan, key, always), rules, fun)
  end

  defp candidate_ids(scan, key, always) do
    case scan do
      %{^key => ids} -> :lists.umerge(always, :lists.usort(ids))
      _ -> always
    end
  end

  defp find_in([], _rules, _fun), do: nil

  defp find_in([id | rest], rules, fun) do
    case fun.(elem(rules, id)) do
      result when result in [nil, false] -> find_in(rest, rules, fun)
      result -> result
    end
  end

  @doc """
  Finds the literals of `index` in `subject`.

  Returns the positions of the rules, by list key, whose literals occur in
  `subject` (unsorted, rules without literals excluded), or `:all` when the
  subject is not pure ASCII.

  ## Examples

      iex> index = DeviceIdentifier.RuleIndex.build([{:bots, ["Googlebot", "bingbot", "x[0-9]"], [:a, :b, :c]}])
      iex> DeviceIdentifier.RuleIndex.scan(index, "Mozilla/5.0 (compatible; Googlebot/2.1)")
      %{bots: [0]}
      iex> DeviceIdentifier.RuleIndex.scan(index, "Mozilla/5.0")
      %{}

  """
  @spec scan(t(), String.t()) :: scan() | :all
  def scan(%__MODULE__{} = index, subject) when is_binary(subject) do
    case ascii_downcase(subject) do
      :non_ascii ->
        :all

      lower ->
        lower
        |> scan_positions(0, byte_size(lower), index.grams, index.gram_sizes, [])
        |> Enum.reduce(%{}, &group_ref/2)
    end
  end

  defp group_ref({key, id}, acc) do
    case acc do
      %{^key => ids} -> %{acc | key => [id | ids]}
      _ -> Map.put(acc, key, [id])
    end
  end

  defp scan_positions(_lower, size, size, _grams, _sizes, acc), do: acc

  defp scan_positions(lower, pos, size, grams, sizes, acc) do
    acc = scan_sizes(sizes, lower, pos, size, grams, acc)
    scan_positions(lower, pos + 1, size, grams, sizes, acc)
  end

  defp scan_sizes([], _lower, _pos, _size, _grams, acc), do: acc

  defp scan_sizes([gram_size | rest], lower, pos, size, grams, acc)
       when pos + gram_size <= size do
    gram = binary_part(lower, pos, gram_size)

    case grams do
      %{^gram => entries} ->
        scan_sizes(rest, lower, pos, size, grams, collect_entries(entries, lower, pos, size, acc))

      _ ->
        scan_sizes(rest, lower, pos, size, grams, acc)
    end
  end

  defp scan_sizes(_sizes, _lower, _pos, _size, _grams, acc), do: acc

  defp collect_entries([], _lower, _pos, _size, acc), do: acc

  defp collect_entries([{lit, refs} | rest], lower, pos, size, acc) do
    lit_size = byte_size(lit)

    if pos + lit_size <= size and binary_part(lower, pos, lit_size) == lit do
      collect_entries(rest, lower, pos, size, refs ++ acc)
    else
      collect_entries(rest, lower, pos, size, acc)
    end
  end

  defp ascii_downcase(subject) do
    if ascii?(subject), do: String.downcase(subject, :ascii), else: :non_ascii
  end

  defp ascii?(<<char, rest::binary>>) when char < 128, do: ascii?(rest)
  defp ascii?(<<>>), do: true
  defp ascii?(_subject), do: false

  @doc """
  Returns a list of lowercase literals such that every match of `pattern`
  (compiled with `:caseless`) contains at least one of them, or `nil` when no
  such list can be derived.

  The analysis is conservative: constructs it does not model are treated as
  matching anything, and unsupported syntax yields `nil`.

  ## Examples

      iex> DeviceIdentifier.RuleIndex.required_literals("Googlebot(?:-Mobile)?/(\\\\d+)")
      ["googlebot"]

      iex> DeviceIdentifier.RuleIndex.required_literals("(?:Chrome|CriOS)/(\\\\d+)")
      ["chrome", "crios"]

      iex> DeviceIdentifier.RuleIndex.required_literals("[a-z]+")
      nil

  """
  @spec required_literals(String.t()) :: [String.t()] | nil
  def required_literals(pattern) when is_binary(pattern) do
    chars = String.to_charlist(pattern)

    case parse_alternatives(chars, 0) do
      {alternatives, []} -> alternatives_literals(alternatives)
      _ -> nil
    end
  catch
    :unsupported -> nil
  end

  # Parser. A sequence is a reversed list of items:
  #   {:char, codepoint} - a literal character
  #   :break             - anything without a known literal (classes, assertions, ...)
  #   {:group, alts}     - a group; alts is a list of sequences

  defp parse_alternatives(chars, depth), do: parse_sequence(chars, depth, [], [])

  defp parse_sequence([], 0, seq, alts), do: {Enum.reverse([seq | alts]), []}
  defp parse_sequence([], _depth, _seq, _alts), do: throw(:unsupported)

  defp parse_sequence([?) | rest], depth, seq, alts) when depth > 0,
    do: {Enum.reverse([seq | alts]), rest}

  defp parse_sequence([?) | _rest], 0, _seq, _alts), do: throw(:unsupported)

  defp parse_sequence([?| | rest], depth, seq, alts),
    do: parse_sequence(rest, depth, [], [seq | alts])

  defp parse_sequence([quant | _] = chars, depth, seq, alts) when quant in [?*, ?+, ??, ?{] do
    {min, rest} = parse_quantifier(chars)
    parse_sequence(rest, depth, apply_quantifier(seq, min), alts)
  end

  defp parse_sequence(chars, depth, seq, alts) do
    {items, rest} = parse_atom(chars, depth)
    parse_sequence(rest, depth, items ++ seq, alts)
  end

  # Returns {items_reversed, rest}.
  defp parse_atom([?. | rest], _depth), do: {[:break], rest}
  defp parse_atom([?^ | rest], _depth), do: {[:break], rest}
  defp parse_atom([?$ | rest], _depth), do: {[:break], rest}
  defp parse_atom([?[ | rest], _depth), do: {[:break], skip_class(rest)}
  defp parse_atom([?\\ | rest], _depth), do: parse_escape(rest)
  defp parse_atom([?( | rest], depth), do: parse_group(rest, depth)
  defp parse_atom([char | rest], _depth), do: {[{:char, char}], rest}

  defp parse_escape([]), do: throw(:unsupported)

  defp parse_escape([?Q | rest]) do
    {literal, rest} = take_quoted(rest, [])
    {literal |> Enum.map(&{:char, &1}) |> Enum.reverse(), rest}
  end

  defp parse_escape([?E | rest]), do: {[], rest}

  defp parse_escape([char | rest]) when char in ~c"dDwWsShHvVRNXCbBAzZGK",
    do: {[:break], rest}

  defp parse_escape([char | rest]) when char in ~c"tnrfea", do: {[:break], rest}

  defp parse_escape([char, ?{ | rest]) when char in ~c"pPxogk",
    do: {[:break], skip_until(rest, ?})}

  defp parse_escape([char, ?< | rest]) when char in ~c"gk", do: {[:break], skip_until(rest, ?>)}
  defp parse_escape([char, ?' | rest]) when char in ~c"gk", do: {[:break], skip_until(rest, ?')}
  defp parse_escape([?g | rest]), do: {[:break], skip_digits(skip_sign(rest))}
  defp parse_escape([char, _ | rest]) when char in ~c"pPc", do: {[:break], rest}

  defp parse_escape([?x | rest]), do: {[:break], skip_hex(rest, 2)}

  defp parse_escape([digit | rest]) when digit in ?0..?9, do: {[:break], skip_digits(rest)}

  defp parse_escape([char | _rest]) when char in ?a..?z or char in ?A..?Z,
    do: throw(:unsupported)

  defp parse_escape([char | rest]), do: {[{:char, char}], rest}

  defp take_quoted([], acc), do: {Enum.reverse(acc), []}
  defp take_quoted([?\\, ?E | rest], acc), do: {Enum.reverse(acc), rest}
  defp take_quoted([char | rest], acc), do: take_quoted(rest, [char | acc])

  defp skip_until([], _close), do: throw(:unsupported)
  defp skip_until([close | rest], close), do: rest
  defp skip_until([_ | rest], close), do: skip_until(rest, close)

  defp skip_sign([?- | rest]), do: rest
  defp skip_sign([?+ | rest]), do: rest
  defp skip_sign(rest), do: rest

  defp skip_digits([digit | rest]) when digit in ?0..?9, do: skip_digits(rest)
  defp skip_digits(rest), do: rest

  defp skip_hex(rest, 0), do: rest

  defp skip_hex([char | rest], count)
       when char in ?0..?9 or char in ?a..?f or char in ?A..?F,
       do: skip_hex(rest, count - 1)

  defp skip_hex(rest, _count), do: rest

  # Character classes: `]` right after `[` or `[^` is a literal member.
  defp skip_class([?^, ?] | rest]), do: skip_class_body(rest)
  defp skip_class([?^ | rest]), do: skip_class_body(rest)
  defp skip_class([?] | rest]), do: skip_class_body(rest)
  defp skip_class(rest), do: skip_class_body(rest)

  defp skip_class_body([]), do: throw(:unsupported)
  defp skip_class_body([?] | rest]), do: rest
  defp skip_class_body([?\\, ?Q | _rest]), do: throw(:unsupported)

  defp skip_class_body([?\\, char, ?{ | rest]) when char in ~c"pPxo",
    do: skip_class_body(skip_until(rest, ?}))

  defp skip_class_body([?\\, _char | rest]), do: skip_class_body(rest)

  defp skip_class_body([?[, ?: | rest]) do
    skip_class_body(skip_posix(rest))
  end

  defp skip_class_body([_ | rest]), do: skip_class_body(rest)

  defp skip_posix([?:, ?] | rest]), do: rest
  defp skip_posix([]), do: throw(:unsupported)
  defp skip_posix([_ | rest]), do: skip_posix(rest)

  defp parse_group([?? | rest], depth), do: parse_extended_group(rest, depth)
  defp parse_group([?* | _rest], _depth), do: throw(:unsupported)
  defp parse_group(rest, depth), do: group(rest, depth)

  defp group(rest, depth) do
    {alts, rest} = parse_alternatives(rest, depth + 1)
    {[{:group, alts}], rest}
  end

  defp lookaround(rest, depth) do
    {_alts, rest} = parse_alternatives(rest, depth + 1)
    {[:break], rest}
  end

  defp parse_extended_group([?: | rest], depth), do: group(rest, depth)
  defp parse_extended_group([?> | rest], depth), do: group(rest, depth)
  defp parse_extended_group([?| | rest], depth), do: group(rest, depth)
  defp parse_extended_group([?= | rest], depth), do: lookaround(rest, depth)
  defp parse_extended_group([?! | rest], depth), do: lookaround(rest, depth)
  defp parse_extended_group([?<, ?= | rest], depth), do: lookaround(rest, depth)
  defp parse_extended_group([?<, ?! | rest], depth), do: lookaround(rest, depth)
  defp parse_extended_group([?# | rest], _depth), do: {[:break], skip_until(rest, ?))}
  defp parse_extended_group([?P, ?< | rest], depth), do: group(skip_name(rest, ?>), depth)
  defp parse_extended_group([?< | rest], depth), do: group(skip_name(rest, ?>), depth)
  defp parse_extended_group([?' | rest], depth), do: group(skip_name(rest, ?'), depth)
  defp parse_extended_group(rest, depth), do: parse_flags(rest, depth, [])

  defp skip_name([close | rest], close), do: rest

  defp skip_name([char | rest], close)
       when char in ?a..?z or char in ?A..?Z or char in ?0..?9 or char == ?_,
       do: skip_name(rest, close)

  defp skip_name(_rest, _close), do: throw(:unsupported)

  # Inline options such as `(?i)`, `(?-i)` or `(?i:...)`. Extended mode
  # (`x`) changes how whitespace and `#` are read, so it is not supported.
  defp parse_flags([?) | rest], _depth, _flags), do: {[], rest}
  defp parse_flags([?: | rest], depth, _flags), do: group(rest, depth)

  defp parse_flags([char | rest], depth, flags) when char in ~c"imnsJU-^",
    do: parse_flags(rest, depth, [char | flags])

  defp parse_flags(_rest, _depth, _flags), do: throw(:unsupported)

  # Quantifiers. Returns {min, rest}; any lazy (`?`) or possessive (`+`)
  # suffix is consumed. A `{` that is not a strict `{n}`, `{n,}` or `{n,m}`
  # quantifier is not supported.
  defp parse_quantifier([?* | rest]), do: {0, skip_quantifier_suffix(rest)}
  defp parse_quantifier([?+ | rest]), do: {1, skip_quantifier_suffix(rest)}
  defp parse_quantifier([?? | rest]), do: {0, skip_quantifier_suffix(rest)}

  defp parse_quantifier([?{ | rest]) do
    case take_digits(rest, []) do
      {[], _rest} ->
        throw(:unsupported)

      {min_digits, [?} | rest]} ->
        {List.to_integer(min_digits), skip_quantifier_suffix(rest)}

      {min_digits, [?, | rest]} ->
        case take_digits(rest, []) do
          {_max, [?} | rest]} -> {List.to_integer(min_digits), skip_quantifier_suffix(rest)}
          _ -> throw(:unsupported)
        end

      _ ->
        throw(:unsupported)
    end
  end

  defp take_digits([digit | rest], acc) when digit in ?0..?9, do: take_digits(rest, [digit | acc])
  defp take_digits(rest, acc), do: {Enum.reverse(acc), rest}

  defp skip_quantifier_suffix([?? | rest]), do: rest
  defp skip_quantifier_suffix([?+ | rest]), do: rest
  defp skip_quantifier_suffix(rest), do: rest

  # A quantifier applies to the last item. With a minimum of zero the item is
  # optional and requires nothing. Otherwise the item is required at least
  # once, but repetitions may follow it, so the literal run ends after it.
  defp apply_quantifier([], _min), do: throw(:unsupported)
  defp apply_quantifier([_item | seq], 0), do: [:break | seq]
  defp apply_quantifier([:break | _] = seq, _min), do: seq
  defp apply_quantifier([{:char, _} | _] = seq, _min), do: [:break | seq]

  defp apply_quantifier([{:group, alts} | seq], _min),
    do: [:break, {:required, alternatives_literals(alts)}, :break | seq]

  # Literal derivation.

  defp alternatives_literals(alternatives) do
    Enum.reduce_while(alternatives, [], fn seq, acc ->
      case sequence_literals(seq) do
        nil -> {:halt, nil}
        literals -> {:cont, acc ++ literals}
      end
    end)
    |> case do
      nil -> nil
      [] -> nil
      literals -> Enum.uniq(literals)
    end
  end

  defp sequence_literals(reversed_seq) do
    reversed_seq
    |> Enum.reverse()
    |> inline_groups()
    |> candidate_sets([], [])
    |> best_set()
  end

  # A group with one alternative is spliced into the sequence so literal runs
  # continue across it.
  defp inline_groups(items) do
    Enum.flat_map(items, fn
      {:group, [single]} -> single |> Enum.reverse() |> inline_groups()
      {:group, alts} -> [{:required, alternatives_literals(alts)}]
      item -> [item]
    end)
  end

  defp candidate_sets([], run, sets), do: add_run(run, sets)

  defp candidate_sets([{:char, char} | rest], run, sets) when char < 128,
    do: candidate_sets(rest, [downcase_ascii(char) | run], sets)

  defp candidate_sets([{:char, _} | rest], run, sets),
    do: candidate_sets(rest, [], add_run(run, sets))

  defp candidate_sets([:break | rest], run, sets),
    do: candidate_sets(rest, [], add_run(run, sets))

  defp candidate_sets([{:required, nil} | rest], run, sets),
    do: candidate_sets(rest, [], add_run(run, sets))

  defp candidate_sets([{:required, literals} | rest], run, sets),
    do: candidate_sets(rest, [], [literals | add_run(run, sets)])

  defp add_run([], sets), do: sets
  defp add_run(run, sets), do: [[run |> Enum.reverse() |> List.to_string()] | sets]

  defp best_set([]), do: nil

  defp best_set(sets) do
    Enum.max_by(sets, fn set ->
      {set |> Enum.map(&byte_size/1) |> Enum.min() |> min(8), -length(set)}
    end)
  end

  defp downcase_ascii(char) when char in ?A..?Z, do: char + 32
  defp downcase_ascii(char), do: char
end
