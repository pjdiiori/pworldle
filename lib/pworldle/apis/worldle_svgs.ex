defmodule Pworldle.Apis.WorldleSvgs do
  @base_url "https://worldle.teuteuf.fr/images/countries/"

  def get_svg(country_code) do
    url = @base_url <> String.downcase(country_code) <> "/vector.svg"
    {:ok, %{body: body}} = HTTPoison.get(url)

    body
  end
end
