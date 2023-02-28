# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     Pworldle.Repo.insert!(%Pworldle.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.
alias Pworldle.Apis.RestCountries
alias Pworldle.Repo
alias Pworldle.Country

RestCountries.get("all")
|> Enum.map(&Map.take(&1, [:name, :cca2]))
|> Enum.each(fn %{name: %{common: name}, cca2: code} ->
  Repo.insert!(%Country{name: name, code: code})
end)
