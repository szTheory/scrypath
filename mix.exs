defmodule Scrypath.MixProject do
  use Mix.Project

  @version "0.4.2"
  @source_url "https://github.com/szTheory/scrypath"
  @source_ref "v#{@version}"
  @hexdocs_url "https://hexdocs.pm/scrypath"
  @release_docs_url "#{@hexdocs_url}/#{@version}"

  def project do
    [
      app: :scrypath,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      docs: docs(),
      package: package(),
      homepage_url: @source_url,
      source_url: @source_url,
      source_ref: @source_ref,
      description: "Ecto-native search indexing and orchestration for Elixir apps",
      aliases: aliases(),
      # Mix 1.19 discovers both .ex and .exs files below test/. Support modules
      # are loaded explicitly by test_helper; tell Mix that those non-test files
      # are intentional without masking accidentally misnamed test files elsewhere.
      test_ignore_filters: [&support_file?/1],
      # Coverage is an inspection tool for this library, not a release gate. A
      # zero threshold keeps Mix's built-in summary informative without turning
      # a percentage into an acceptance criterion.
      test_coverage: [summary: [threshold: 0]],
      dialyzer: [
        plt_add_apps: [:mix],
        plt_file: {:no_warn, "priv/plts/scrypath.plt"}
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  def cli do
    [
      preferred_envs: [
        "verify.phase5": :test,
        "verify.phase8": :test,
        "verify.phase10": :test,
        "verify.phase11": :test,
        "verify.phase13": :test,
        "verify.phase14": :test,
        "verify.phase20": :test,
        "verify.phase22": :test,
        "verify.phase26": :test,
        "verify.phase28": :test,
        "verify.phase36": :test,
        "verify.phase37": :test,
        "verify.phase38": :test,
        "verify.phase41": :test,
        "verify.phase43": :test,
        "verify.phase82": :test,
        "verify.phase83": :test,
        "verify.phase84": :test,
        "verify.phase85": :test,
        "verify.phase91": :test,
        "verify.phase94": :test,
        "verify.phase96": :test,
        "verify.phase97": :test,
        "verify.phase98": :test,
        "verify.phase99": :test,
        "verify.phase106": :test,
        "verify.phase107": :test,
        # preferred_envs includes the phase108 task
        "verify.phase108": :test,
        "verify.phase112": :test,
        "verify.adopter": :test,
        "verify.meilisearch_smoke": :test,
        "verify.postgres": :test,
        "verify.all": :test,
        verify: :test,
        "verify.release_publish": :test,
        "verify.workspace_clean": :test,
        "verify.namespace_fence": :test,
        "verify.release_parity": :test,
        "verify.no_optional_deps": :test,
        "verify.coverage": :test,
        "verify.core": :test,
        "verify.package": :test,
        "verify.repository_contracts": :test,
        "verify.backend": :test,
        "verify.compatibility": :test,
        "verify.deep_quality": :test,
        "verify.ecommerce_mounted": :test,
        "verify.phoenix_example": :test,
        "verify.ops_ui": :test,
        "verify.ecommerce_e2e": :test,
        "verify.brand": :test,
        "brand.update": :test,
        "scrypath.index.contract_drift": :test,
        "scrypath.settings.diff": :test,
        "scrypath.settings.read": :test,
        "scrypath.settings.hot_apply": :test,
        credo: :test,
        dialyzer: :test
      ]
    ]
  end

  # Maintainer verifiers live in dev/mix/tasks and compile only under :test.
  # Dependencies compile in :prod, so Hex, git and path consumers never see them.
  defp elixirc_paths(:test), do: ["lib", "dev/mix/tasks"]
  defp elixirc_paths(_env), do: ["lib"]

  defp deps do
    [
      {:ecto, "~> 3.13"},
      {:nimble_options, "~> 1.1"},
      {:oban, "~> 2.21", optional: true},
      {:telemetry, "~> 1.0"},
      {:req, "~> 0.6.1 or ~> 0.7"},
      {:jason, "~> 1.4"},
      {:plug, "~> 1.20.4", only: :test},
      {:stream_data, "~> 1.3", only: :test},
      {:ecto_sqlite3, "~> 0.22", only: :test, runtime: false},
      {:postgrex, "~> 0.22", only: :test, runtime: false},
      {:benchee, "~> 1.5", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      test: &test_alias/1
    ]
  end

  defp test_alias(args) do
    case maybe_delegate_external_test(args) do
      :handled -> :ok
      :passthrough -> Mix.Tasks.Test.run(args)
    end
  end

  defp maybe_delegate_external_test(args) when is_list(args) do
    paths = Enum.filter(args, &test_path_arg?/1)
    passthrough_args = Enum.reject(args, &test_path_arg?/1)

    cond do
      paths != [] and Enum.all?(paths, &String.starts_with?(&1, "scrypath_ops/test/")) ->
        delegate_test_paths("scrypath_ops", paths, passthrough_args)

      paths != [] and
          Enum.all?(paths, &String.starts_with?(&1, "examples/scrypath_ecommerce/test/")) ->
        delegate_test_paths("examples/scrypath_ecommerce", paths, passthrough_args)

      true ->
        :passthrough
    end
  end

  defp delegate_test_paths(app_dir, paths, passthrough_args) do
    app_path = Path.expand(app_dir, File.cwd!())

    app_args =
      Enum.map(paths, &String.replace_prefix(&1, "#{app_dir}/", "")) ++ passthrough_args

    Mix.shell().info("==> test: delegating #{app_dir} paths into #{app_path}")

    {out, status} =
      System.cmd("mix", ["test" | app_args], cd: app_path, stderr_to_stdout: true)

    Mix.shell().info(out)

    if status != 0 do
      Mix.raise("test delegation for #{app_dir} failed with status #{status}")
    end

    :handled
  end

  defp test_path_arg?(<<"-", _::binary>>), do: false
  defp test_path_arg?(arg), do: String.ends_with?(arg, ".exs")

  defp support_file?(path) do
    String.starts_with?(path, "test/support/") and not String.ends_with?(path, "_test.exs")
  end

  defp docs do
    [
      main: "readme",
      source_url: @source_url,
      source_ref: @source_ref,
      # The README header paths are relative (brand/assets/readme/...): GitHub resolves them to
      # committed files and this mirror makes the same paths resolve inside the built docs. The
      # logo mirror serves the dark-symbol rule in the stylesheet, and dev/docs holds that
      # docs-owned stylesheet. Strings only: a Hex consumer evaluates this file without brand/,
      # and ExDoc skips a missing `assets:` source directory. `logo:` and `favicon:` do not degrade
      # that way (ExDoc copies them with File.copy!/2), so docs/0 adds them only when their files
      # exist, below.
      assets: %{
        "brand/assets/readme" => "brand/assets/readme",
        "brand/assets/logo" => "brand/assets/logo",
        "dev/docs" => "assets"
      },
      before_closing_head_tag: &before_closing_head_tag/1,
      # Verify task modules compile only under :test, so the published (:dev) docs omit them without any filter.
      # A module filter is deliberately absent because it breaks the :test docs build (Phase 183, D-07 as amended).
      # The list order sets the page order inside each sidebar group, so it must follow
      # `groups_for_extras` below (ExDoc sorts pages by group and keeps this order within a group).
      extras: [
        "README.md",
        "guides/golden-path.md",
        "guides/getting-started.md",
        "guides/overview.md",
        "guides/meilisearch-concepts.md",
        "guides/jtbd-and-user-flows.md",
        "guides/request-edge-search.md",
        "guides/composing-real-app-search.md",
        "guides/related-data-and-reindexing.md",
        "guides/multitenancy.md",
        "guides/common-mistakes.md",
        "guides/testing-your-app.md",
        "guides/phoenix-walkthrough.md",
        "guides/phoenix-contexts.md",
        "guides/phoenix-controllers-and-json.md",
        "guides/phoenix-liveview.md",
        "guides/faceted-search-with-phoenix-liveview.md",
        "guides/multi-index-search.md",
        "guides/sync-modes-and-visibility.md",
        "guides/drift-recovery.md",
        "guides/meilisearch-operations.md",
        "guides/operator-mix-tasks.md",
        "guides/relevance-tuning.md",
        "guides/per-query-tuning-pipeline.md",
        "guides/telemetry.md",
        "ARCHITECTURE.md",
        "guides/support-and-compatibility.md",
        "guides/scope-and-reopen-policy.md",
        "guides/outside-adopter-intake.md",
        "CONTRIBUTING.md",
        "docs/releasing.md",
        "docs/operator-support.md",
        "docs/search-backend-sre.md",
        "docs/local-demo-docker-dx.md"
      ],
      groups_for_extras: [
        "Getting started": [
          "README.md",
          "guides/golden-path.md",
          "guides/getting-started.md",
          "guides/overview.md",
          "guides/meilisearch-concepts.md"
        ],
        "Guides by task": [
          "guides/jtbd-and-user-flows.md",
          "guides/request-edge-search.md",
          "guides/composing-real-app-search.md",
          "guides/related-data-and-reindexing.md",
          "guides/multitenancy.md",
          "guides/common-mistakes.md",
          "guides/testing-your-app.md"
        ],
        Phoenix: [
          "guides/phoenix-walkthrough.md",
          "guides/phoenix-contexts.md",
          "guides/phoenix-controllers-and-json.md",
          "guides/phoenix-liveview.md",
          "guides/faceted-search-with-phoenix-liveview.md",
          "guides/multi-index-search.md"
        ],
        "Operate and recover": [
          "guides/sync-modes-and-visibility.md",
          "guides/drift-recovery.md",
          "guides/meilisearch-operations.md",
          "guides/operator-mix-tasks.md",
          "guides/relevance-tuning.md",
          "guides/per-query-tuning-pipeline.md",
          "guides/telemetry.md",
          "ARCHITECTURE.md"
        ],
        "Project policy": [
          "guides/support-and-compatibility.md",
          "guides/scope-and-reopen-policy.md",
          "guides/outside-adopter-intake.md"
        ],
        Maintainers: [
          "CONTRIBUTING.md",
          "docs/releasing.md",
          "docs/operator-support.md",
          "docs/search-backend-sre.md",
          "docs/local-demo-docker-dx.md"
        ]
      ]
    ]
    # ExDoc takes one logo: the light symbol. The docs-owned stylesheet swaps in the dark symbol
    # under ExDoc's own dark mode. The favicon is the light one because the pinned favicon.svg
    # carries no fill and renders black. Both files live under brand/, which is not in the Hex
    # package, so `mix docs` on an unpacked tarball builds without them instead of raising ENOENT.
    |> put_if_file(:logo, "brand/assets/logo/scrypath-symbol-light.svg")
    |> put_if_file(:favicon, "brand/assets/icon/favicon-light.svg")
  end

  defp put_if_file(opts, key, path) do
    if File.regular?(path), do: Keyword.put(opts, key, path), else: opts
  end

  # The docs-owned stylesheet loads after ExDoc's own CSS so its code-block rules win.
  defp before_closing_head_tag(:html),
    do: ~s(<link rel="stylesheet" href="assets/scrypath-exdoc.css">)

  defp before_closing_head_tag(_format), do: ""

  defp package do
    [
      licenses: ["Apache-2.0"],
      # The optional Phoenix operator app under scrypath_ops/ must never be listed in
      # files: above — it is not part of the Hex tarball (see docs/releasing.md).
      files:
        ~w(lib .formatter.exs mix.exs README.md CONTRIBUTING.md ARCHITECTURE.md CHANGELOG.md LICENSE SECURITY.md guides docs/jtbd-gap-map.md docs/releasing.md docs/operator-support.md docs/search-backend-sre.md docs/local-demo-docker-dx.md),
      links: %{
        "GitHub" => @source_url,
        "HexDocs" => @release_docs_url,
        "Changelog" => "#{@source_url}/blob/#{@source_ref}/CHANGELOG.md",
        "Guides" => "#{@release_docs_url}/readme.html"
      }
    ]
  end
end
