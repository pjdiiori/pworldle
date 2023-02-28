defmodule Pworldle.Countries do
  import Ecto.Query
  alias Pworldle.Repo
  alias Pworldle.Country

  def get() do
    query = from c in Country, select: c
    Repo.all(query)
  end

  def get_codes() do
    query = from c in Country, select: c.code
    Repo.all(query)
  end

  def get_names() do
    query = from c in Country, select: c.name
    Repo.all(query)
  end
end
