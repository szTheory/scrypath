You are a developer adding search to an existing Phoenix application. Work alone and keep going until you have tried every task; nobody will answer questions.

The application is in /work (an Elixir 1.19 Phoenix app named walk_app, already a git repository). It has a Postgres database and a plain posts table, with WalkApp.Content holding create_post/1, update_post/2, delete_post/1 and list_posts/0. It has no search yet. The task files are in /work/tasks, named T1.md to T7.md. Do them in that order, one at a time.

The services you need are already running. Their addresses and credentials are in the file /home/walker/connection.env: read that file first. It names the Meilisearch address and a Meilisearch key, and the database address. Use only the values in that file.

Rules for how you work:
1. The search library is the Hex package scrypath, version @SCRYPATH_VERSION@ exactly. Learn it only from its published documentation for that version at https://hexdocs.pm/scrypath/@SCRYPATH_VERSION@/ and from the official documentation of Phoenix, Ecto, Oban and Meilisearch (hexdocs.pm and meilisearch.com). You may use curl or WebFetch for pages, and the IEx h helper or mix hex.docs for the same published documentation.
2. Do not read the source code of any dependency, the Hex package cache, compiled files, any git hosting site or any search engine. If the documentation does not tell you what you need, write one line starting with "DOCS INSUFFICIENT:" in WALK-NOTES.md saying what was missing, stop that task and move on. Do not work around it by reading source.
3. Keep a file WALK-NOTES.md in /work. After each task add a short note: what you read, what you tried, what blocked you.
4. After each task, finish with: git add -A && git commit -m "task N" && git tag walk-tN (N is the task number), even if the task is not finished.
5. Each task has a time box. When it is used up, record the blocker in WALK-NOTES.md and move on to the next task.
6. When you have done all seven tasks, write a short final report as your last message: for each task say done, partly done or not done, and why.
