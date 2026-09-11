defmodule PworldleWeb.GuesserLive.GameServerComponents do
  @moduledoc """
  Function components for GameServer mode.
  """

  use PworldleWeb, :html

  alias Phoenix.HTML.Form
  alias Phoenix.LiveView.JS
  alias Pworldle.Country
  alias Pworldle.GameServer
  alias Pworldle.GameServer.Player

  attr :animate, :atom, values: [true, false, :on_hover], default: false
  attr :class, :string, default: ""

  def globeule(assigns) do
    assigns =
      update(assigns, :animate, fn
        :on_hover -> "group-hover:animate-globe-cycle"
        true -> "animate-globe-cycle"
        _ -> ""
      end)

    ~H"""
    <div class="flex w-fit h-fit rounded-full bg-gradient-to-l from-sky-600 to-sky-300 group">
      <.icon
        name="hero-globe-americas-solid hero-globe-asia-australia-solid hero-globe-europe-africa-solid"
        class={"scale-[1.231] bg-gradient-to-r from-primary to-secondary #{@animate} #{@class}"}
      />
    </div>
    """
  end

  attr :game_server, GameServer
  attr :rest, :global

  def globeule_trophy(assigns) do
    ~H"""
    <div
      class="relative flex flex-col items-center group cursor-pointer"
      {@rest}
    >
      <.icon
        name="hero-trophy"
        class="size-8 bg-primary z-10 group-hover:translate-y-0.5 transition-all"
      />
      <div class="absolute -top-1 group-hover:-translate-y-2 transition-all">
        <.globeule animate={!!@game_server || :on_hover} class="size-5" />
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :game_server, GameServer
  attr :size, :atom, values: [:sm, :lg], default: :lg

  # rename to code
  def game_server_name(%{game_server: %GameServer{}} = assigns) do
    assigns =
      assign(
        assigns,
        case assigns.size do
          :sm ->
            [
              container_class: "p-1 pt-0",
              label_class: "scale-90 tracking tighter",
              name_class: "text-md",
              icon_size: "size-5"
            ]

          :lg ->
            [container_class: "p-2 pt-0.5", label_class: "px-1", name_class: "text-3xl", icon_size: "size-6"]
        end
      )

    ~H"""
    <fieldset class={"#{@container_class} border-2 border-primary/70 bg-sky-200 rounded-lg font-mono"}>
      <legend class={"#{@label_class} italic text-primary/70 text-xs"}>Game Server</legend>
      <div class="relative group">
        <p
          id={@id}
          class={"#{@name_class} flex gap-1 items-center text-primary/70 tracking-widest game-server-name cursor-pointer"}
          phx-hook="CopyToClipboard"
        >
          {@game_server.name}
          <.icon
            id={"#{@id}-clipboard-icon"}
            name="hero-clipboard-document-list"
            class={"#{@icon_size} hidden group-hover:flex"}
          />
        </p>
        <span
          id={"#{@id}-copied-message"}
          class="pointer-events-none absolute -top-6 left-1/2 -translate-x-1/2 scale-90 whitespace-nowrap rounded bg-primary px-2 py-0.5 text-xs text-white opacity-0 transition-all duration-200 ease-out"
        >
          Copied
        </span>
      </div>
    </fieldset>
    """
  end

  def game_server_name(assigns), do: ~H""

  attr :game_server, GameServer
  attr :loading, :boolean, default: false
  attr :join_form, Form, required: true
  attr :start_form, Form, required: true

  def game_server_modal_content(%{loading: true} = assigns) do
    ~H"""
    <.globeule class="size-20" animate />
    <p>setting up your server...</p>
    """
  end

  def game_server_modal_content(%{game_server: %GameServer{}} = assigns) do
    assigns = assign(assigns, :is_host?, GameServer.player_is_host?(assigns.game_server, self()))

    ~H"""
    <p>Server {if @is_host?, do: "created", else: "joined"} successfully.</p>
    <div class="flex flex-col items-center gap-2">
      <p>Share this code with your friends so they can join the server:</p>
      <.game_server_name id="mini-game-server-name" game_server={@game_server} />
    </div>
    <%= if @is_host? do %>
      <div class="absolute bottom-4 right-4">
        <.tooltip>
          <:text>shut down server</:text>
          <.icon
            name="hero-archive-box-x-mark-solid"
            class="size-6 hover:scale-110 cursor-pointer bg-danger"
            phx-click={"shut-down-server" |> JS.push() |> hide_modal("game-server-modal")}
          />
        </.tooltip>
      </div>
    <% else %>
      <div class="absolute bottom-4 left-4">
        <.tooltip>
          <:text>leave the server</:text>
          <.icon
            name="hero-arrow-left-start-on-rectangle"
            class="size-6 hover:scale-110 cursor-pointer bg-danger"
            phx-click={"leave-server" |> JS.push() |> hide_modal("game-server-modal")}
          />
        </.tooltip>
      </div>
    <% end %>
    """
  end

  def game_server_modal_content(assigns) do
    ~H"""
    <div class="absolute top-6 left-5">
      <button
        id="modal-back-button"
        phx-click={JS.hide() |> JS.hide(to: ".modal-form") |> JS.show(to: "#join-or-start")}
        type="button"
        class="flex-none opacity-20 hover:opacity-40 hidden"
      >
        <.icon name="hero-arrow-left" class="size-5" />
      </button>
    </div>
    <div id="join-or-start">
      <div class="flex flex-col gap-4 items-center text-center">
        <p>Join a game server to compete with friends! Who can guess each country the fastest?</p>
        <div class="flex gap-4 items-center">
          <.button
            class="bg-primary hover:bg-primary text-white"
            phx-click={
              JS.show(to: "#start-server-form")
              |> JS.show(to: "#modal-back-button")
              |> JS.hide(to: "#join-or-start")
              |> JS.focus(to: "#start_server_player_name")
            }
          >
            Start a Server
          </.button>
          or
          <.button
            class="bg-secondary hover:bg-primary text-white"
            phx-click={
              JS.show(to: "#join-server-form")
              |> JS.show(to: "#modal-back-button")
              |> JS.hide(to: "#join-or-start")
              |> JS.focus(to: "#join_server_game_server_name")
            }
          >
            Join a Server
          </.button>
        </div>
      </div>
    </div>
    <.simple_form
      id="start-server-form"
      for={@start_form}
      phx-change="change-game-server-settings"
      phx-submit="new-game-server"
      class="modal-form hidden"
    >
      <div class="flex flex-col gap-4 items-center">
        <p>Start up a new server, then share the server code with friends.</p>
        <div class="flex gap-4">
          <.input field={@start_form[:player_name]} placeholder="your name" autocomplete="off" />
          <.input
            field={@start_form[:rounds]}
            label={"#{Form.input_value(@start_form, :rounds)} rounds"}
            type="range"
            min={1}
            max={20}
          />
        </div>
        <.button class="h-10 bg-secondary hover:bg-primary text-white" type="submit">
          Start a Server
        </.button>
      </div>
    </.simple_form>
    <.simple_form
      id="join-server-form"
      for={@join_form}
      phx-change="change-game-server-settings"
      phx-submit="join-game-server"
      class="modal-form hidden"
    >
      <div class="flex flex-col gap-4 items-center">
        <p>Join a friend's server by entering the server name in here.</p>
        <div class="flex gap-4">
          <.input
            field={@join_form[:game_server_name]}
            placeholder="server name"
            autocomplete="off"
          />
          <.input field={@join_form[:player_name]} placeholder="your name" autocomplete="off" />
        </div>
        <.button class="h-10 bg-secondary hover:bg-primary text-white" type="submit">
          Join the Server
        </.button>
      </div>
    </.simple_form>
    """
  end

  def list_scoreboard(game_server) do
    game_server.players
    |> Map.values()
    |> Enum.with_index(1)
  end

  def list_ranked_scoreboard(game_server) do
    players = Map.values(game_server.players)

    game_server
    |> rank_players()
    |> then(fn winners ->
      flattened = Enum.flat_map(winners, &elem(&1, 1))
      zeros = for player <- players, player not in flattened, do: {0, [player]}
      winners ++ zeros
    end)
    |> Enum.reduce({[], 1}, fn {_wins, players}, {acc, ordinal} ->
      players_with_rank = Enum.map(players, &{&1, ordinal})
      {acc ++ players_with_rank, ordinal + 1}
    end)
    |> elem(0)
  end

  def rank_players(game_server) do
    game_server.results
    |> Stream.reject(&is_nil(elem(&1, 1).winner))
    |> Stream.map(&elem(&1, 1).winner)
    |> Enum.frequencies()
    |> Enum.group_by(&elem(&1, 1), &elem(&1, 0))
    |> Enum.sort_by(&elem(&1, 0), :desc)
  end

  attr :id, :string, default: nil
  attr :game_server, GameServer
  attr :class, :string, default: ""
  attr :player_mapper, {:fun, 1}, default: &__MODULE__.list_scoreboard/1
  attr :ordinals, :boolean, default: false
  attr :game_over, :boolean, default: false
  attr :img_click, {:fun, 1}, default: nil

  def scoreboard(%{game_server: %GameServer{}} = assigns) do
    ~H"""
    <div
      id={@id}
      class={"font-mono bg-gray-400/95 rounded-lg border-2 border-gray-600 text-gray-700 flex flex-col divide-y divide-gray-500 #{@class}"}
    >
      <div class="flex justify-between items-center">
        <span class="p-1">Round {@game_server.current_round}</span>
        <span class="text-xs flex flex-col items-center border-l border-gray-500 p-1">
          <p>{@game_server.total_rounds}</p>
          <p>Rounds</p>
        </span>
      </div>
      <ul class="p-1">
        <li
          :for={{%Player{} = player, i} <- @player_mapper.(@game_server)}
          class="flex items-center p-1 gap-1 h-8 w-full"
        >
          <p :if={@ordinals}>{i}.</p>
          <.player_avatar player={player} game_server={@game_server} />
          <div class="flex h-6 items-center w-full">
            <.tooltip :for={{round, country} <- get_player_wins(@game_server, player)}>
              <:text>
                <div class="text-center">
                  <p class="underline">Round {round}</p>
                  <p>
                    {if String.length(country.name) > 32,
                      do: List.first(country.aliases),
                      else: country.name}
                  </p>
                </div>
              </:text>
              <img
                class="w-6 country-thumbnail cursor-pointer hover:w-7 hover:h-7 transition-all p-0.5"
                src={PworldleWeb.GuesserLive.image_path(country)}
                phx-click={@img_click && @img_click.(country)}
              />
            </.tooltip>
          </div>
        </li>
      </ul>
      <div
        :if={@game_over}
        class="flex gap-1 items-center justify-end w-full p-1 group cursor-pointer"
        phx-click={show_modal("game-over-modal")}
      >
        <.link class="text-xs group-hover:underline">See Results</.link>
        <.icon name="hero-arrow-right" class="size-4 group-hover:translate-x-0.5 transition-all" />
      </div>
    </div>
    """
  end

  def scoreboard(assigns), do: ~H""

  attr :player, Player
  attr :game_server, GameServer, required: true
  attr :class, :string, default: ""

  def player_avatar(%{player: nil} = assigns), do: ~H""

  def player_avatar(assigns) do
    assigns = assign_new(assigns, :host?, &(&1.player.role == :host))

    ~H"""
    <span
      style={avatar_style(@player.avatar_color)}
      class={"relative flex gap-1 px-1 rounded-md items-center #{@class}"}
    >
      <div :if={@host?} class="absolute -top-2 -left-2 cursor-pointer">
        <.tooltip class="relative">
          <div class="absolute top-1 left-1 bg-sky-200 size-3 rounded-full" />
          <:text>host</:text>
          <.icon name="hero-check-badge-solid" class="size-5 bg-sky-600" />
        </.tooltip>
      </div>
      <div class="relative">
        <.icon
          name="hero-user"
          class="size-5"
        />
        <span
          :if={@player.pid == self()}
          class="absolute -bottom-1.5 -left-1 font-semibold tracking-tighter leading-tight text-xs bg-gray-700 text-gray-200 px-1 py-0 rounded-sm scale-75"
        >YOU</span>
      </div>
      <span class="max-w-32 truncate">{@player.name}</span>
      <div :if={@player.pid in @game_server.players_forfeit} class="absolute -top-2 -right-3">
        <.tooltip>
          <:text>{@player.name} gave up this round</:text>
          <.icon
            name="hero-flag-solid"
            class="bg-white size-5 -rotate-6 cursor-pointer hover:scale-110"
          />
        </.tooltip>
      </div>
    </span>
    """
  end

  @spec get_player_wins(GameServer.t(), Player.t()) :: [{integer(), Country.t()}]
  defp get_player_wins(game_server, %Player{pid: player_pid}) do
    for {round, %{winner: %Player{pid: ^player_pid}, answer: country}} <- game_server.results do
      {round, country}
    end
  end

  defp avatar_style("#" <> hex_color = color) do
    # Convert hex to RGB
    {r, _} = hex_color |> String.slice(0, 2) |> Integer.parse(16)
    {g, _} = hex_color |> String.slice(2, 2) |> Integer.parse(16)
    {b, _} = hex_color |> String.slice(4, 2) |> Integer.parse(16)

    # Calculate relative luminance using the formula from WCAG
    # https://www.w3.org/WAI/GL/wiki/Relative_luminance
    color_luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255

    contrast_factor = if color_luminance > 0.5, do: -100, else: 100
    rgb_text_color = contrast(r, g, b, contrast_factor)

    """
    color: rgb(#{rgb_text_color});
    background-color: #{color};
    border: 1px solid rgb(#{rgb_text_color});
    """
  end

  defp contrast(r, g, b, factor) do
    "#{r + factor} #{g + factor} #{b + factor}"
  end
end
