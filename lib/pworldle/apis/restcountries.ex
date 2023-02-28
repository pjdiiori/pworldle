defmodule Pworldle.Apis.RestCountries do
  @base_url "https://restcountries.com/v3.1/"

  def get(endpoint) do
    {:ok, %{body: body}} = HTTPoison.get(@base_url <> endpoint)

    with {:ok, response} <- Jason.decode(body, keys: :atoms) do
      response
    end
  end
end
