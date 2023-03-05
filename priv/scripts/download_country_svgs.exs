alias Pworldle.Country
alias Pworldle.Countries
alias Pworldle.Apis.WorldleSvgs

image_dir = "priv/static/images/countries/"

save_image = fn country = %Country{} ->
  svg = WorldleSvgs.get_svg(country.code)
  path = image_dir <> String.downcase(country.code) <> ".svg"

  with {:ok, file} <- File.open(path, [:utf8, :write]) do
    IO.write(file, svg)
    File.close(file)
    IO.puts("#{country.id} #{country.name} written to #{path}")
  else
    {:error, reason} -> IO.puts(reason)
  end
end

Countries.list_countries()
|> Enum.each(&save_image.(&1))
