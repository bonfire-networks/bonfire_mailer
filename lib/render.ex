defmodule Bonfire.Mailer.Render do
  alias Bonfire.Common.Utils
  alias Bonfire.Common.Types
  use Bonfire.Common.Config
  use Arrows
  import Untangle

  def default_layout, do: Config.get([__MODULE__, :default_layout], Bonfire.UI.Common.Email.Basic)

  def new_templated(mod, assigns, opts \\ []) do
    Bonfire.Mailer.new()
    |> templated(mod, assigns, opts)
  end

  def templated(%{} = email, mod, assigns, opts \\ []) do
    template = opts[:template] || filename_for_module_template(mod)
    layout = opts[:layout] || default_layout()

    email
    |> Bonfire.Mailer.html_body(render_templated("mjml", mod, assigns, template, layout, opts))
    |> Bonfire.Mailer.text_body(render_templated("text", mod, assigns, template, layout, opts))
  end

  # TODO: put the following functions somewhere else?

  def render_templated(format, mod, assigns, template \\ nil, layout \\ nil, opts \\ [])

  def render_templated("mjml" = format, mod, assigns, template, layout, _opts) do
    case render_to_string(mod, template || filename_for_module_template(mod), format, assigns) do
      nil ->
        nil

      binary ->
        maybe_with_layout(format, binary, assigns, layout)
        |> to_binary()
        |> mjml_to_html()
    end
    |> debug()
  end

  def render_templated(format, mod, assigns, template, layout, _opts) do
    case render_to_string(mod, template || filename_for_module_template(mod), format, assigns) do
      nil ->
        nil

      binary ->
        maybe_with_layout(format, binary, assigns, layout)
        |> to_binary()
    end
    |> debug()
  end

  def maybe_with_layout(_format, inner_content, _assigns, nil), do: inner_content

  def maybe_with_layout(format, inner_content, assigns, layout) do
    assigns =
      Map.merge(assigns, %{
        inner_content: inner_content
      })
      |> debug()
      |> render_to_string(layout, format, ...)
  end

  def render_to_string(mod, format, assigns) do
    render_to_string(mod, filename_for_module_template(mod), format, assigns)
  end

  #   def render_to_string(mod, template, format, assigns) do
  #     Phoenix.Template.render_to_string(mod, "#{template}_#{format}", format, assigns)
  #   end
  def render_to_string(mod, template, format, assigns) do
    template_fn = "#{template}_#{format}"

    case Types.maybe_to_atom!(template_fn) do
      nil ->
        warn(
          template_fn,
          "No such template known (there should be a function defined with that name in module `#{mod}`)"
        )

        nil

      template_fn ->
        Utils.maybe_apply(mod, template_fn, [assigns], fallback_return: "")
    end
  end

  defp to_binary(%struct{} = rendered) when struct == Phoenix.LiveView.Rendered,
    do:
      rendered
      |> Phoenix.HTML.html_escape()
      |> Phoenix.HTML.safe_to_string()

  # |> Phoenix.HTML.Safe.to_iodata() |> IO.iodata_to_binary()
  defp to_binary(rendered) when is_binary(rendered), do: rendered
  defp to_binary(_), do: ""

  # said out loud when it fails, since a caller falling back to something else would otherwise hide why
  defp mjml_to_html(mjml_binary) do
    case Mjml.to_html(mjml_binary) do
      {:ok, html} -> html
      other -> error(other, "Could not turn MJML into HTML")
    end
  end

  defp filename_for_module_template(module) do
    module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
  end
end
