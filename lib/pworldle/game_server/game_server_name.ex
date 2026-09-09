defmodule Pworldle.GameServerName do
  @moduledoc false
  use Puid, chars: :alphanum_upper, bits: 32

  @type t() :: Puid.t()
end
