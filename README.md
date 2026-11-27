# dots

Hyprland / waybar / nvim / fish setup.

```sh
git clone git@github.com:SimonThalvorsen/dots.git ~/dots
~/dots/sync.sh        # -n for a dry run

# once per machine: enable the notes reminder timer (see below)
systemctl --user daemon-reload
systemctl --user enable --now notes-nudge.timer
```

`config/` mirrors `~/.config` and `bin/` mirrors `~/.local/bin`. `sync.sh`
symlinks each file into place and backs up anything it would overwrite to
`~/.config-backup/<timestamp>/`.
To add a new file: move it into `config/<same path>` or `bin/`, then rerun `sync.sh`.

## Notes commands (`bin/`)

Day/week work notes in `$NOTES_DIR` (default `~/northern.tech/docs`), layout
`<iso-year>/W<week>/{week.md,YYYY-MM-DD.md}`, plus `projects/<name>.md` for
long-lived epics (tag day-note lines with `#<name>` or a tag from the file's
`Tag:` line; `Parent: <name>` makes a sub-project). Every command has `-h`.

| command | what |
|---|---|
| `,today [DATE]` | open the day note; new notes carry over open todos |
| `,week [-s\|-e] [WEEK\|DATE]` | open the week doc; `-s` hours vs target + done list |
| `,standup [DATE]` | paste-ready standup from yesterday/today |
| `,proj [NAME [-l]]` | fzf picker over projects (sub-projects nested); open/create one; `-l` timeline of tagged lines, incl. sub-projects |
| `,ask [-w N-M] "question"` | ask a local Ollama model about the notes |
| `,nudge [--notify]` | remind if today's note is missing, empty or not edited for 2h |

`,nudge` runs in every new fish shell (`config/fish/conf.d/notes.fish`) and as a
desktop notification via `notes-nudge.timer` (weekdays 12:00 and 16:00). It only
speaks on weekdays between 08:00 and 17:00; tune with `NUDGE_STALE`,
`NUDGE_FROM`, `NUDGE_UNTIL`.
After editing the timer: `systemctl --user daemon-reload`.
