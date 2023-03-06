defmodule Pworldle.Apis.RestCountries do
  @base_url "https://restcountries.com/v3.1/"

  # all
  def get(endpoint \\ "all") do
    {:ok, %{body: body}} = HTTPoison.get(@base_url <> endpoint)

    with {:ok, response} <- Jason.decode(body, keys: :atoms) do
      response
    end
  end
end
