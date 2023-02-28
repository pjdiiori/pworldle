alias Pworldle.Country
alias Pworldle.Countries
alias Pworldle.Apis.WorldleSvgs

image_dir = "priv/static/images/countries/"

save_image = fn country_code ->
  svg = WorldleSvgs.get_svg(country_code)
  path = image_dir <> String.downcase(country_code) <> ".svg"

  with {:ok, file} <- File.open(path, [:utf8, :write]) do
    IO.write(file, svg)
    File.close(file)
    IO.puts("wrote file " <> path)
  else
    {:error, reason} -> IO.puts(reason)
  end
end

Countries.get_codes()
|> Enum.each(&save_image.(&1))
