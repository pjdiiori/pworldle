import Pworldle.Countries

list_countries()
|> Enum.each(&update_country(&1, %{code: String.downcase(&1.code)}))
