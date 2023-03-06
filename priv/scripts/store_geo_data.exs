alias Pworldle.Countries
alias Pworldle.Apis.RestCountries
alias Pworldle.Repo
alias Pworldle.Country

countries = Countries.list_countries()
# af = Countries.get_country!(82)
api = RestCountries.get()

query = fn c, api ->
  %{ latlng: latlng, maps: %{ googleMaps: google_maps}, cca3: cca3 } = Enum.find(api, fn data -> data.cca2 === String.upcase(c.code) end)
  # IO.inspect(%{latlng: latlng, google_maps: google_maps, cca3: cca3})
  Repo.update!(Country.changeset(c, %{latlng: latlng, google_maps: google_maps, cca3: cca3}))
end

Enum.each(countries, &query.(&1, api))
