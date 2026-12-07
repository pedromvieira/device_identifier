defmodule DeviceIdentifier.Result do
  @moduledoc """
  Result structs returned by `DeviceIdentifier.parse/1,2` and `DeviceIdentifier.parse_client/1,2`.

  Unresolved fields use `:unknown` (never `nil`) as the sentinel value to match
  `UAInspector.Result` semantics.

  ## Examples

      iex> res = %DeviceIdentifier.Result{}
      iex> {res.browser_family, res.os_family, res.client, res.device, res.os}
      {:unknown, :unknown, :unknown, :unknown, :unknown}

  """

  defmodule BotProducer do
    @moduledoc """
    Producer information for a detected bot.
    """

    @type t :: %__MODULE__{
            name: String.t() | :unknown,
            url: String.t() | :unknown
          }

    defstruct name: :unknown, url: :unknown
  end

  defmodule Bot do
    @moduledoc """
    Result struct returned when a User-Agent matches a known bot.
    """

    @type t :: %__MODULE__{
            user_agent: String.t() | nil,
            name: String.t() | :unknown,
            category: String.t() | :unknown,
            url: String.t() | :unknown,
            producer: BotProducer.t() | :unknown
          }

    defstruct user_agent: nil,
              name: :unknown,
              category: :unknown,
              url: :unknown,
              producer: :unknown
  end

  defmodule Client do
    @moduledoc """
    Client (browser, mobile app, library, feed reader, PIM, or media player) metadata.
    """

    @type t :: %__MODULE__{
            type: String.t() | :unknown,
            name: String.t() | :unknown,
            version: String.t() | :unknown,
            engine: String.t() | :unknown,
            engine_version: String.t() | :unknown
          }

    defstruct type: :unknown,
              name: :unknown,
              version: :unknown,
              engine: :unknown,
              engine_version: :unknown
  end

  defmodule Device do
    @moduledoc """
    Hardware device metadata.
    """

    @type t :: %__MODULE__{
            type: String.t() | :unknown,
            brand: String.t() | :unknown,
            model: String.t() | :unknown
          }

    defstruct type: :unknown,
              brand: :unknown,
              model: :unknown
  end

  defmodule OS do
    @moduledoc """
    Operating system metadata.
    """

    @type t :: %__MODULE__{
            name: String.t() | :unknown,
            version: String.t() | :unknown,
            platform: String.t() | :unknown
          }

    defstruct name: :unknown,
              version: :unknown,
              platform: :unknown
  end

  @type t :: %__MODULE__{
          user_agent: String.t() | nil,
          browser_family: String.t() | :unknown,
          client: Client.t() | :unknown,
          device: Device.t() | :unknown,
          os: OS.t() | :unknown,
          os_family: String.t() | :unknown
        }

  defstruct user_agent: nil,
            browser_family: :unknown,
            client: :unknown,
            device: :unknown,
            os: :unknown,
            os_family: :unknown
end
