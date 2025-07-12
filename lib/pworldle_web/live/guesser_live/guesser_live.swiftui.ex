defmodule PworldleWeb.GuesserLive.SwiftUI do
  use PworldleNative, [:render_component, format: :swiftui]

  def render(assigns, _interface) do
    ~LVN"""
    <ScrollView>
      <VStack style="padding(16)">
        <.flash :if={@guess.correct?} kind={:info} title="Correct!">
          <Text>
            The country is
            <Link href={@guess.guessed_country.google_maps} target="_blank">
              {@country.name}
            </Link>
          </Text>
        </.flash>

        <VStack style="maxWidth(400); alignment(.center)">
          <Image
            name={String.downcase(@country.code)}
            style="foregroundStyle(.teal); resizable(); aspectRatio(contentMode: .fit); frame(width: 256); cornerRadius(8); padding(.bottom, 32); shadow(color: .black.opacity(0.5), radius: 5, x: 10, y: 10);"
          />

          <VStack style="backgroundColor(.white); cornerRadius(12); shadow(radius: 8); border(color: .gray.opacity(0.2))">
            <VStack style="backgroundColor(.blue); cornerRadius(12, corners: [.topLeading, .topTrailing]); padding(16)">
              <Text style="color(.white); font(.title2); bold(true); alignment(.center)">
                What Country is This?
              </Text>
            </VStack>

            <VStack>
              <.form id="guess-form" for={@form} phx-change="change" phx-submit="guess">
                <.input
                  style="width(100)"
                  field={@form[:country]}
                  type="Picker"
                  label="Select a country..."
                  options={@options}
                  disabled={@guess.correct?}
                />

                <.button type="submit" phx-click="guess" phx-value-country={@form[:country].value}>
                  Guess
                </.button>
              </.form>
            </VStack>

            <.table rows={@guesses} id="guess-table" style="frame(maxWidth: .infinity)">
              <:col :let={guess} label="" style="font(.headline)">
                <Text>{guess.guessed_country.name}</Text>
              </:col>
              <:col :let={guess} label="" style="alignment(.center)">
                <Text>{guess.distance.km.value} {guess.distance.km.units}</Text>
              </:col>
              <:col :let={guess} label="" style="alignment(.center)">
                <Text style="font(.title)">{pick_emoji(guess.bearing, guess.correct?)}</Text>
              </:col>
              <:col :let={guess} label="" style="alignment(.center)">
                <Text>{guess.distance.p.value} {guess.distance.p.units}</Text>
              </:col>
            </.table>

            <HStack style="spacing(16)">
              <.button
                phx-click="dismiss"
                style="frame(maxWidth: .infinity); backgroundColor(.gray.opacity(0.2)); color(.blue); bold(true); padding(12); cornerRadius(8)"
              >
                Randomize
              </.button>
              <.button
                phx-click="reveal"
                style="frame(maxWidth: .infinity); backgroundColor(.red); color(.white); bold(true); padding(12); cornerRadius(8)"
              >
                I Give Up
              </.button>
            </HStack>
          </VStack>
        </VStack>
      </VStack>
    </ScrollView>
    """
  end

  defp pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end
end
