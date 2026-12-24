defmodule ScrypathOps.Catalog.Indexes.Start do
  # The root of the storybook tree: only the landing page's place and label. The Reference folder
  # (the two docs) and the five tier folders carry their own indexes (reference 0, flows 1 down to
  # primitives 5); the landing page goes first and reads "Start here", the heading the page uses.
  use PhoenixStorybook.Index

  def entry("welcome"), do: [name: "Start here", index: -1]
end
