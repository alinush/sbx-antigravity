# sbx-antigravity

Run Google's [Antigravity CLI](https://antigravity.google/) (`agy`) inside a [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`) sandbox, with a one-word shell command: `dantigravity`.

## Why

`agy` works best when it doesn't stop to ask permission for every file edit and shell command (`--dangerously-skip-permissions`). Doing that on your own machine is risky. In a sandbox the agent can only see and change the project directory you started it from, so the sandbox is the safety boundary instead of the permission prompts.

`sbx` has built-in sandboxes for several coding agents, but not for Antigravity. This repo adds one as an `sbx` kit.

## What's in it

`antigravity/` is an `sbx` kit (format v3):

- `antigravity.dockerfile` builds the sandbox image. It starts from Docker's hardened `shell-docker` image (bash, git, Docker, gh, jq, Python, Node) and installs the latest `agy` the way Google's `install.sh` does: it reads Google's release manifest, downloads the binary and checks its SHA-512. The binary goes in the agent's `~/.local/bin`, so `agy update` can replace it later without root.
- `antigravity.yaml` declares the sandbox and the network hosts `agy` needs: Google sign-in, Google APIs and the `agy` updater.

The kit is used straight from this directory. `sbx` builds the image on first use and caches it. Nothing is pulled from a registry other than the base image.

## The `dantigravity` command

```bash
# Run Antigravity (agy) in a Docker sandbox scoped to the current directory.
dantigravity() {
    local kit="$HOME/repos/sbx-antigravity/antigravity"   # where you cloned this repo

    # Update agy inside the sandbox first. If that fails, start the installed
    # version anyway, unless the update was interrupted (Ctrl-C).
    sbx run "$kit" -- update || {
        local status=$?
        [ "$status" -ge 128 ] && return "$status"
        echo "Could not update agy. Starting the installed version." >&2
    }

    sbx run "$kit" -- --dangerously-skip-permissions --model gemini-4-neon-xhigh "$@"
}
```

Run `dantigravity` from a project directory. It does two things:

1. **Creates or reuses a sandbox for that directory.** The first time, `sbx` builds the image (about a minute) and creates a sandbox named `antigravity-<dirname>`, with the directory mounted read-write. Later runs in the same directory reuse it, so `agy`'s sign-in, settings and history persist.
2. **Updates `agy`, then starts it** with permission prompts off and the model set to Gemini 4 Neon at its highest effort level. Any extra arguments go to `agy`, for example `dantigravity -c` to continue the last conversation.

The "d" stands for Docker: it's `agy`, sandboxed.

## Install

1. Install [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) and sign in with `sbx login`.
2. Clone this repo:

   ```bash
   git clone https://github.com/alinush/sbx-antigravity ~/repos/sbx-antigravity
   ```

3. Add the `dantigravity` function above to `~/.bashrc` (or `~/.zshrc`). If you cloned somewhere else, change the `kit=` line. Then open a new shell.
4. Run `dantigravity` in a project directory.
5. Sign in on first use. `agy` prints a Google sign-in link. Open it in your normal browser and finish the sign-in there. The link returns to `https://antigravity.google/oauth-callback`, not to a port on your machine, so it doesn't need to reach into the sandbox. Each sandbox keeps its own sign-in, so each new project directory asks once.

To run the kit without the function:

```bash
sbx run ~/repos/sbx-antigravity/antigravity -- --dangerously-skip-permissions
```

## Choosing a model

`agy` names its Neon models with the effort level built in: `gemini-4-neon-low`, `-medium`, `-high` and `-xhigh`. Change `--model` in the function to pick another. Run `agy models` in the sandbox (after signing in) to see what your account offers.

## Maintenance

- Check the kit after editing it: `sbx kit validate ./antigravity`.
- An existing sandbox keeps the image it was created with. To pick up kit changes in a project, remove its sandbox (`sbx ls`, then `sbx rm <name>`); the next run creates a new one.
- `sbx` marks the kit format as experimental. The spec and examples are at https://github.com/docker/sandbox-kit-spec; `examples/gemini` is the closest relative of this kit.
- The manifest URL in the dockerfile comes from Google's `install.sh`. If image builds start failing, check whether that script changed.
