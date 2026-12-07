defmodule DeviceIdentifier.SyncTest do
  use ExUnit.Case, async: true

  alias DeviceIdentifier.Sync

  doctest DeviceIdentifier.Sync

  @moduletag :tmp_dir

  defp build_tar_gz(tmp_dir, entries) do
    tar_path = Path.join(tmp_dir, "mock_archive.tar.gz")

    charlist_entries =
      Enum.map(entries, fn {path, content} ->
        {String.to_charlist(path), content}
      end)

    :ok = :erl_tar.create(String.to_charlist(tar_path), charlist_entries, [:compressed])
    File.read!(tar_path)
  end

  defp list_files(dir) do
    dir
    |> Path.join("**/*")
    |> Path.wildcard(match_dot: true)
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&Path.relative_to(&1, dir))
    |> Enum.sort()
  end

  test "extract_regexes/2 extracts only regexes/**/*.yml and LICENSE", %{tmp_dir: tmp_dir} do
    archive =
      build_tar_gz(tmp_dir, [
        {"device-detector-6.5.0/regexes/bots.yml", "- name: Bot\n"},
        {"device-detector-6.5.0/regexes/client/browsers.yml", "- name: Browser\n"},
        {"device-detector-6.5.0/LICENSE", "LGPL-3.0\n"},
        {"device-detector-6.5.0/DeviceDetector.php", "<?php\n"},
        {"device-detector-6.5.0/Tests/fixtures/smartphone.yml", "- user_agent: foo\n"},
        {"device-detector-6.5.0/Tests/DeviceDetectorTest.php", "<?php\n"},
        {"device-detector-6.5.0/README.md", "# Ignore\n"}
      ])

    target = Path.join(tmp_dir, "regexes_out")
    assert {:ok, 3} = Sync.extract_regexes(archive, target)

    assert list_files(target) == [
             "LICENSE",
             "bots.yml",
             "client/browsers.yml"
           ]

    assert File.read!(Path.join(target, "LICENSE")) == "LGPL-3.0\n"
    assert File.read!(Path.join(target, "bots.yml")) == "- name: Bot\n"
  end

  test "extract_fixtures/2 extracts only Tests/**/fixtures/**/*.yml and LICENSE", %{
    tmp_dir: tmp_dir
  } do
    archive =
      build_tar_gz(tmp_dir, [
        {"device-detector-6.5.0/regexes/bots.yml", "- name: Bot\n"},
        {"device-detector-6.5.0/LICENSE", "LGPL-3.0\n"},
        {"device-detector-6.5.0/Tests/fixtures/smartphone.yml", "- user_agent: foo\n"},
        {"device-detector-6.5.0/Tests/Parser/Client/fixtures/browser.yml", "- user_agent: bar\n"},
        {"device-detector-6.5.0/Tests/DeviceDetectorTest.php", "<?php\n"},
        {"device-detector-6.5.0/DeviceDetector.php", "<?php\n"}
      ])

    target = Path.join(tmp_dir, "fixtures_out")
    assert {:ok, 3} = Sync.extract_fixtures(archive, target)

    assert list_files(target) == [
             "LICENSE",
             "Parser/Client/fixtures/browser.yml",
             "fixtures/smartphone.yml"
           ]
  end

  test "rejects path traversal entries without writing outside target_dir", %{tmp_dir: tmp_dir} do
    archive =
      build_tar_gz(tmp_dir, [
        {"device-detector-6.5.0/regexes/../../escape.yml", "evil\n"}
      ])

    target = Path.join(tmp_dir, "safe_out")

    assert {:error, {:unsafe_path, "device-detector-6.5.0/regexes/../../escape.yml"}} =
             Sync.extract_regexes(archive, target)

    refute File.exists?(Path.join(tmp_dir, "escape.yml"))
  end

  test "sync/1 and sync_fixtures/1 work with a custom fetcher", %{tmp_dir: tmp_dir} do
    archive =
      build_tar_gz(tmp_dir, [
        {"device-detector-6.5.0/regexes/bots.yml", "- name: Bot\n"},
        {"device-detector-6.5.0/LICENSE", "LGPL-3.0\n"},
        {"device-detector-6.5.0/Tests/fixtures/bots.yml", "- user_agent: Googlebot\n"}
      ])

    regex_dir = Path.join(tmp_dir, "synced_regexes")
    fixture_dir = Path.join(tmp_dir, "synced_fixtures")

    fetcher = fn url ->
      send(self(), {:fetched, url})
      {:ok, archive}
    end

    assert {:ok, %{files: 2, path: ^regex_dir, version: "6.4.0", synced_at: _}} =
             Sync.sync(version: "6.4.0", path: regex_dir, fetcher: fetcher)

    assert_received {:fetched,
                     "https://github.com/matomo-org/device-detector/archive/refs/tags/6.4.0.tar.gz"}

    assert {:ok, %{files: 2, path: ^fixture_dir, version: "custom", synced_at: _}} =
             Sync.sync_fixtures(
               url: "https://mirror.example.com/custom.tar.gz",
               path: fixture_dir,
               fetcher: fetcher
             )

    assert_received {:fetched, "https://mirror.example.com/custom.tar.gz"}
    assert list_files(regex_dir) == ["LICENSE", "METADATA.json", "bots.yml"]
    assert list_files(fixture_dir) == ["LICENSE", "METADATA.json", "fixtures/bots.yml"]
    assert {:ok, %{"version" => "6.4.0"}} = Sync.read_metadata(regex_dir)
    assert {:ok, %{"version" => "custom"}} = Sync.read_metadata(fixture_dir)
  end

  test "sync_fixtures/1 uses GitHub tree + raw downloads when :url is not set", %{
    tmp_dir: tmp_dir
  } do
    fixture_dir = Path.join(tmp_dir, "github_fixtures")

    tree_payload =
      JSON.encode!(%{
        "truncated" => false,
        "tree" => [
          %{"path" => "LICENSE", "type" => "blob"},
          %{"path" => "Tests/fixtures", "type" => "tree"},
          %{"path" => "Tests/fixtures/bots.yml", "type" => "blob"},
          %{"path" => "Tests/Parser/Client/fixtures/browser.yml", "type" => "blob"},
          %{"path" => "Tests/DeviceDetectorTest.php", "type" => "blob"},
          %{"path" => "DeviceDetector.php", "type" => "blob"}
        ]
      })

    fetcher = fn url ->
      send(self(), {:fetched, url})

      cond do
        String.ends_with?(url, "/git/trees/6.5.0?recursive=1") ->
          {:ok, tree_payload}

        String.ends_with?(url, "/6.5.0/LICENSE") ->
          {:ok, "LGPL-3.0\n"}

        String.ends_with?(url, "/6.5.0/Tests/fixtures/bots.yml") ->
          {:ok, "- user_agent: Googlebot\n"}

        String.ends_with?(url, "/6.5.0/Tests/Parser/Client/fixtures/browser.yml") ->
          {:ok, "- user_agent: Mozilla/5.0\n"}

        true ->
          {:error, {:unexpected_url, url}}
      end
    end

    assert {:ok, %{files: 3, path: ^fixture_dir, version: "6.5.0"}} =
             Sync.sync_fixtures(version: "6.5.0", path: fixture_dir, fetcher: fetcher)

    assert_received {:fetched,
                     "https://api.github.com/repos/matomo-org/device-detector/git/trees/6.5.0?recursive=1"}

    assert list_files(fixture_dir) == [
             "LICENSE",
             "METADATA.json",
             "Parser/Client/fixtures/browser.yml",
             "fixtures/bots.yml"
           ]
  end

  test "returns error on corrupt tar binary", %{tmp_dir: tmp_dir} do
    target = Path.join(tmp_dir, "corrupt_out")
    assert {:error, _reason} = Sync.extract_regexes("not a valid tar.gz", target)
    assert {:error, _reason} = Sync.extract_fixtures("not a valid tar.gz", target)
  end
end
