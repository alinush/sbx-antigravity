# syntax=docker/dockerfile:1
# Antigravity CLI (`agy`) on the shell-docker template, which carries the
# sandbox platform floor (bash, the agent user, git, a CA store) plus Docker,
# gh, jq, Python and Node.
#
# This does what https://antigravity.google/cli/install.sh does, minus the
# shell-rc edits: read the platform manifest, download the binary, check its
# SHA-512 against the manifest, install it. The binary lives in the agent's
# ~/.local/bin, so `agy update` (and agy's background self-update) can
# replace it without root. A link in /usr/local/bin puts it on PATH.
FROM dhi.io/sbx-templates:shell-docker

ARG TARGETARCH
ARG AGY_MANIFEST_BASE=https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests

USER root
RUN set -eu; \
    case "${TARGETARCH:-$(uname -m)}" in \
      amd64|x86_64) arch=amd64 ;; \
      arm64|aarch64) arch=arm64 ;; \
      *) echo "unsupported arch: ${TARGETARCH:-$(uname -m)}" >&2; exit 1 ;; \
    esac; \
    manifest=$(curl -fsSL "${AGY_MANIFEST_BASE}/linux_${arch}.json"); \
    url=$(printf '%s' "$manifest" | jq -r .url); \
    sha512=$(printf '%s' "$manifest" | jq -r .sha512); \
    version=$(printf '%s' "$manifest" | jq -r .version); \
    test -n "$url" && test "$url" != null && test -n "$sha512" && test "$sha512" != null; \
    echo "agy ${version} from ${url}"; \
    tmp=$(mktemp -d); \
    curl -fsSL -o "$tmp/payload" "$url"; \
    echo "${sha512}  $tmp/payload" | sha512sum -c -; \
    case "$url" in \
      *.tar.gz*) tar -xzf "$tmp/payload" -C "$tmp" antigravity; bin="$tmp/antigravity" ;; \
      *) bin="$tmp/payload" ;; \
    esac; \
    install -d -o agent -g agent /home/agent/.local /home/agent/.local/bin; \
    install -m 0755 -o agent -g agent "$bin" /home/agent/.local/bin/agy; \
    ln -sf /home/agent/.local/bin/agy /usr/local/bin/agy; \
    rm -rf "$tmp"

USER agent
ENV BROWSER=xdg-open
WORKDIR /home/agent/workspace
# The alias passes its own flags after `--`, which replace CMD.
ENTRYPOINT ["agy"]
CMD ["--dangerously-skip-permissions"]
