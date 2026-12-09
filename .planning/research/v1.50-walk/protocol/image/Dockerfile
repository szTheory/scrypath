# Walker image: pinned Elixir, Hex and Rebar, the pinned Claude Code CLI, a compiled Phoenix skeleton with no search library.
# Built only from this directory plus proxy/, skeleton/, tasks/ and managed-settings.json in a scratch context (never the repository root).
ARG ELIXIR_IMAGE
ARG NODE_IMAGE
ARG CLAUDE_CODE_PIN
ARG CLAUDE_CODE_INTEGRITY

FROM ${NODE_IMAGE} AS cli
ARG CLAUDE_CODE_PIN
ARG CLAUDE_CODE_INTEGRITY
RUN got="$(npm view "${CLAUDE_CODE_PIN}" dist.integrity)" \
 && test "$got" = "${CLAUDE_CODE_INTEGRITY}" \
 && npm install -g "${CLAUDE_CODE_PIN}" \
 && /usr/local/bin/claude --version

FROM ${ELIXIR_IMAGE}
ENV ERL_FLAGS="+JMsingle true" LANG=C.UTF-8
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates git jq postgresql-client procps less inotify-tools \
 && rm -rf /var/lib/apt/lists/*
COPY --from=cli /usr/local/lib/node_modules/@anthropic-ai /opt/anthropic
COPY --from=cli /usr/local/bin/node /usr/local/bin/node
RUN ln -s /opt/anthropic/claude-code/bin/claude.exe /usr/local/bin/claude
RUN useradd -m -u 1000 -s /bin/bash walker \
 && mkdir -p /home/walker/.claude-walk /etc/claude-code /out \
 && chown walker:walker /home/walker/.claude-walk /out
COPY managed-settings.json /etc/claude-code/managed-settings.json
RUN chown root:root /etc/claude-code/managed-settings.json && chmod 644 /etc/claude-code/managed-settings.json
USER walker
RUN mix local.hex --force && mix local.rebar --force
WORKDIR /work
COPY --chown=walker:walker skeleton/ /work/
COPY --chown=walker:walker tasks/ /work/tasks/
RUN mix deps.get \
 && MIX_ENV=dev mix deps.compile && MIX_ENV=test mix deps.compile \
 && MIX_ENV=dev mix compile && MIX_ENV=test mix compile
RUN git config --global user.email walker@example.invalid && git config --global user.name walker \
 && git config --global init.defaultBranch main \
 && git init -q && git add -A && git commit -q -m "skeleton"
USER root
RUN mkdir -p /grade && chown walker:walker /grade
COPY walk-incident /usr/local/bin/walk-incident
RUN chmod 755 /usr/local/bin/walk-incident
USER walker
LABEL scrypath.task="p200-walk"
CMD ["sleep", "infinity"]
