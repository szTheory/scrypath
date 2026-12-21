defmodule ScrypathOps.Catalog.Frames do
  @moduledoc false

  # The library's default frame is a centred column, which shrinks a component to fit its text. An
  # area, a screen and a flow fill their width in the product, so their frame stretches them too.
  @full_width_style "display: flex; flex-direction: column; align-items: stretch; margin: 0; gap: 5px; padding: 5px;"

  # A screen and a flow are judged as a whole page, so their frame is a laptop-shaped viewport even
  # when the state is short (an empty or missing-backend page). The iframe sizes itself to the
  # content, and the shell's own `min-height: 100vh` fills this frame. 16:10 is the common laptop
  # ratio; 40rem keeps the floor usable in a narrow window. No padding: the product's canvas reaches
  # the frame edge, and the page floor is the product's own, so a short state reads as the page.
  @screen_style "display: flex; flex-direction: column; align-items: stretch; margin: 0; aspect-ratio: 16 / 10; min-height: 40rem; background: var(--ops-bg, #f8f4f2);"

  @doc "The frame for an area: full width, as tall as its content."
  @spec full_width() :: {:iframe, keyword()}
  def full_width, do: {:iframe, style: @full_width_style}

  @doc "The frame for a screen or a flow: full width at a typical laptop ratio and height."
  @spec screen() :: {:iframe, keyword()}
  def screen, do: {:iframe, style: @screen_style}
end
