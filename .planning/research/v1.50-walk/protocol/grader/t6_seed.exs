# T6 seed step: 12 published and 3 draft posts sharing one token, through WalkApp.Content; prints the token once indexed.
Code.require_file("/grade/grader/lib.exs")
alias WalkApp.Content
uid = Grade.index_uid()
t = Grade.token("pg")

for n <- 1..12,
    do:
      {:ok, _} =
        Content.create_post(%{
          title: "#{t} pub #{String.pad_leading(Integer.to_string(n), 2, "0")}",
          body: "published page test",
          status: "published"
        })

for n <- 1..3,
    do:
      {:ok, _} =
        Content.create_post(%{title: "#{t} draft #{n}", body: "draft page test", status: "draft"})

ok =
  Grade.until(
    fn ->
      {200, r} = Grade.meili(:post, "/indexes/#{uid}/search", %{q: t, limit: 50})
      length(r["hits"]) >= 15
    end,
    90_000
  )

unless ok, do: Grade.fail("the 15 page-test posts never reached the index")
IO.puts("GRADE-TOKEN #{t}")
