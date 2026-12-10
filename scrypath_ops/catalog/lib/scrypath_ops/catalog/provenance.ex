defmodule ScrypathOps.Catalog.Provenance do
  @moduledoc false

  # What a story variation claims, kept out of what the storybook prints. Each story answers
  # `provenance/0`, a map from variation id to one line:
  #
  #     Adopter: <Name> (fictional) · Persona: <label> (ROLE-X) · Job: JOB-NN · Proof: <proof>
  #
  # where the proof is `render only`, `Mounted <test path>`, or `Mounted <test path> · Claim: <text>`.
  # `ScrypathOps.Test.CatalogChecks.provenance_problems/5` reads it, so a variation cannot claim more
  # than its adopter, persona, job and linked test can back. Nothing here reaches the page.

  @persona "On-call (ROLE-OPS)"
  @job "JOB-03"

  @doc "The one-line provenance for an adopter and a proof label."
  @spec line(String.t(), String.t()) :: String.t()
  def line(adopter, proof) do
    "Adopter: #{adopter} (fictional) · Persona: #{@persona} · Job: #{@job} · Proof: #{proof}"
  end

  @doc "A `provenance/0` map from `{variation_id, adopter, proof}` entries."
  @spec table([{atom(), String.t(), String.t()}]) :: %{atom() => String.t()}
  def table(entries) do
    Map.new(entries, fn {id, adopter, proof} -> {id, line(adopter, proof)} end)
  end
end
