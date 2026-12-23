# dotfiles

Personal configuration files and Claude Code customizations.

## Contents

- **[claude-skills/](claude-skills/README.md)** -- Claude Code setup: global instructions, security agents, security and engineering skills, slash commands, and git guardrail hooks
- **starship.toml** -- [Starship](https://starship.rs) prompt configuration

## Install

```sh
# Claude Code config -> ~/.claude (replaces same-named skills, agents, commands and hooks)
./claude-skills/install.sh

# Starship prompt (overwrites any existing config)
mkdir -p ~/.config && cp starship.toml ~/.config/starship.toml
```

The installer doesn't touch `settings.json` or an existing `CLAUDE.md`; merge those by hand as described in the [claude-skills README](claude-skills/README.md#installation).
