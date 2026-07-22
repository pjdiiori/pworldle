# hack to make the formatter work for LVN sigils and neex files:
# go to: deps/phoenix_live_view/lib/phoenix_live_view/html_formatter.ex
# and update this function:
# def features(_opts) do
#   [sigils: [:H, :LVN], extensions: [".heex", ".neex"]]
# end
[
  import_deps: [:phoenix],
  plugins: [Styler, Phoenix.LiveView.HTMLFormatter],
  inputs: ["*.{heex,ex,exs,neex}", "{config,lib,test}/**/*.{heex,ex,exs,neex}"],
  sigil: :H
]
