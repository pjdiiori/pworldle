defmodule PworldleWeb.GuesserLive.SwiftUI do
  use PworldleNative, [:render_component, format: :swiftui]

  alias Phoenix.HTML.Form

  def render(assigns, _interface) do
    ~LVN"""
    <ScrollView>
      <VStack>
        <.flash :if={@guess.correct?} id="flash" kind={:info} title="Correct!">
          <Text>
            The country is {@country.name}
          </Text>
        </.flash>
        <.flash :if={@reveal} id="flash" kind={:info} title="Better Luck Next Time!">
          <Text>
            The country is {@country.name}
          </Text>
        </.flash>

        <VStack>
          <Image
            name={String.downcase(@country.code)}
            style="
              resizable();
              aspectRatio(contentMode: .fit);
              frame(width: 256);
              padding(.bottom, 32);
              shadow(color: .black.opacity(0.5), radius: 5, x: 10, y: 10);
            "
          />

          <VStack style="background(Color.gray.opacity(0.1)); border(Color.gray.opacity(0.1)); clipShape(.rect(cornerRadius: 12));">
            <VStack spacing="20" style="background(Color.gray.opacity(0.0)); padding(20);">
              <Text style="font(.title2); bold(true)">
                What Country is This?
              </Text>
              <.form id="guess-form" for={@form} phx-change="change" phx-submit="guess">
                <HStack spacing="8">
                  <.input
                    style="frame(width: 200); background(Color.gray.opacity(0.2)); clipShape(.rect(cornerRadius: 8));"
                    field={@form[:country]}
                    type="Picker"
                    label="Select a country..."
                    prompt="Select a country..."
                    placeholder="Select a country..."
                    options={@options}
                    disabled={@guess.correct?}
                  />
                  <.button
                    type="submit"
                    phx-click="guess"
                    phx-value-country={Form.input_value(@form, :country)}
                    style="
                          frame(width: 75);
                          font(.system(size: 16, weight: .bold, design: .rounded));
                          padding(10);
                          background(Color.green.opacity(0.7));
                          foregroundStyle(.white);
                          clipShape(.rect(cornerRadius: 8));
                        "
                  >
                    Guess
                  </.button>
                </HStack>
              </.form>
              <VStack style="animation(.default)">
                <VStack
                  :if={@reveal}
                  id={"reveal-#{@country.name}"}
                  style="
                        background(Color.gray.opacity(0.1));
                        clipShape(.rect(cornerRadius: 8));
                        padding(4);
                        transition(.asymmetric(insertion: .push(from: .top), removal: .move(edge: .top)));
                      "
                >
                  <HStack style="justifyContent(.spaceBetween) padding(8)">
                    <Link
                      destination={@country.google_maps}
                      style="font(.subheadline); bold(true); foregroundStyle(.blue)"
                    >
                      {@country.name}
                    </Link>
                    <Text style="font(.title)">🌎</Text>
                  </HStack>
                </VStack>
                <VStack
                  :for={guess <- @guesses}
                  id={"guess-#{guess.guessed_country.name}"}
                  style="
                        background(Color.gray.opacity(0.1));
                        clipShape(.rect(cornerRadius: 8));
                        padding(4);
                        transition(.asymmetric(insertion: .push(from: .top), removal: .move(edge: .top)));
                      "
                >
                  <HStack style="justifyContent(.spaceBetween) padding(8)">
                    <%= if guess.correct? do %>
                      <Link
                        destination={@guess.guessed_country.google_maps}
                        style="font(.subheadline); bold(true); foregroundStyle(.blue)"
                      >
                        {guess.guessed_country.name}
                      </Link>
                    <% else %>
                      <Text style="font(.subheadline); bold(true);">
                        {guess.guessed_country.name}
                      </Text>
                    <% end %>
                    <Text style="font(.caption); foregroundStyle(.secondary)">
                      {guess.distance.km.value} {guess.distance.km.units} • {guess.distance.p.value} {guess.distance.p.units}
                    </Text>
                    <Text style="font(.title)">{pick_emoji(guess.bearing, guess.correct?)}</Text>
                  </HStack>
                </VStack>
              </VStack>

              <HStack>
                <.button
                  phx-click="dismiss"
                  style="
                        font(.system(size: 16, weight: .bold, design: .rounded));
                        padding(10);
                        background(Color.yellow.opacity(0.7));
                        foregroundStyle(.white);
                        clipShape(.rect(cornerRadius: 8))
                      "
                >
                  New Country
                </.button>
                <.button
                  phx-click="reveal"
                  style="
                        font(.system(size: 16, weight: .bold, design: .rounded));
                        padding(10);
                        background(Color.orange.opacity(0.7));
                        foregroundStyle(.white);
                        clipShape(.rect(cornerRadius: 8))
                      "
                >
                  I Give Up
                </.button>
              </HStack>
            </VStack>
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
