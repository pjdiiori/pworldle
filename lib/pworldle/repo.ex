defmodule Pworldle.Repo do
  use Ecto.Repo,
    otp_app: :pworldle,
    adapter: Ecto.Adapters.Postgres
end
