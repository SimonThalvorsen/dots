# Nudge in new interactive shells (weekdays) when today's work note is missing
# or nothing has been logged yet. Silent once the Log has an entry. See ,nudge -h
status is-interactive; or return
command -q ,nudge; and ,nudge
