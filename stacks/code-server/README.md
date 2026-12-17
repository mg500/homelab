# code-server

The home of the user `abc` is `/config`: tools under `~/.local`, login (`~/.claude`), extensions and repos under `/config/workspace` survive image updates.

Once in the terminal:

```sh
curl -fsSL https://claude.ai/install.sh | bash     # Claude Code, updates itself
curl -LsSf https://astral.sh/uv/install.sh | sh    # uv, Python via `uv python install` (image has no Python)
```

- Start sessions in `tmux`, then they survive closing the tab.
- Do not mount secrets of other services or the Docker socket: the agent sees everything in `/config`.
