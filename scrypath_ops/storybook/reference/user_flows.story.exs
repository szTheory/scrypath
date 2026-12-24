defmodule ScrypathOps.Catalog.Stories.UserFlows do
  # The experience model (task contexts and jobs to evaluate) from the maintained reference, plus the
  # flow stories this catalog holds. The page reads the reference at render time, so an edit shows on
  # the next refresh and there is no second copy to drift. A page story renders in the storybook's own
  # frame, not in an iframe, so it carries its own layout
  # (`ScrypathOps.Catalog.ReferenceLayout`).
  use PhoenixStorybook.Story, :page

  alias ScrypathOps.Catalog.Jobs
  alias ScrypathOps.Catalog.ReferenceLayout

  def doc, do: "The jobs the operator screens serve, and the walks the catalog draws for them."

  def render(assigns) do
    assigns =
      Phoenix.Component.assign(assigns,
        model: Jobs.load(),
        flows: Jobs.flows(),
        css: ReferenceLayout.css()
      )

    ~H"""
    <style phx-no-curly-interpolation>
      <%= Phoenix.HTML.raw(@css) %>
    </style>
    <div id="catalog-user-flows" class="catalog-reference">
      <p class="catalog-reference__lead">
        Each screen serves a job someone is trying to finish. This page renders the maintained
        experience model, which names the task contexts and the jobs the interface is checked
        against, and lists the flow stories that walk one job across the screens it touches.
      </p>

      <%= case @model do %>
        <% {:ok, model} -> %>
          <nav class="catalog-reference__index" aria-label="Job model sections">
            <a href="#catalog-role-contexts">Task contexts</a>
            <a href="#catalog-jobs">Jobs</a>
            <a href="#catalog-flow-stories">Flow stories</a>
          </nav>

          <section id="catalog-role-contexts" aria-labelledby="catalog-role-contexts-title">
            <h2 id="catalog-role-contexts-title">Task contexts</h2>
            <p>
              Contexts, not separate people: one operator may hold more than one of these on the
              same day.
            </p>
            <dl class="catalog-reference__roles">
              <div :for={role <- model.roles} class="catalog-reference__role">
                <dt><code class="ops-inline-code">{role.id}</code> {role.context}</dt>
                <dd>{role.trying}</dd>
                <dd class="catalog-reference__note">{role.evidence}</dd>
              </div>
            </dl>
          </section>

          <section id="catalog-jobs" aria-labelledby="catalog-jobs-title">
            <h2 id="catalog-jobs-title">Jobs</h2>
            <p>
              Each job reads the same way: when it starts, what the person is trying to do, what
              that makes possible, and what proves it finished.
            </p>
            <div class="catalog-reference__jobs">
              <article :for={job <- model.jobs} class="catalog-reference__job">
                <p class="catalog-reference__job-when">
                  <code class="ops-inline-code">{job.id}</code> {job.when}
                </p>
                <dl class="catalog-reference__job-facts">
                  <div>
                    <dt>Help me</dt>
                    <dd>{job.help}</dd>
                  </div>
                  <div>
                    <dt>So I can</dt>
                    <dd>{job.so}</dd>
                  </div>
                  <div>
                    <dt>Done means</dt>
                    <dd>{job.done}</dd>
                  </div>
                </dl>
              </article>
            </div>
          </section>

          <section id="catalog-flow-stories" aria-labelledby="catalog-flow-stories-title">
            <h2 id="catalog-flow-stories-title">Flow stories</h2>
            <p>
              A flow story walks one job, one step per frame, over the real screens. The sidebar
              lists them under Flows.
            </p>
            <ul class="catalog-reference__flows">
              <li :for={flow <- @flows}>
                <a href={"/storybook#{flow.path}"}>{flow.name}</a>
              </li>
            </ul>
            <p :if={@flows == []} class="catalog-reference__note">
              No flow story is loaded in this catalog.
            </p>
          </section>
        <% {:error, :missing} -> %>
          <p class="catalog-reference__lead">
            The experience model is not on this checkout, so there is nothing to show. The page
            reads <code class="ops-inline-code">.planning/reference/OPERATOR-UI-QUALITY.md</code>.
          </p>
      <% end %>
    </div>
    """
  end
end
