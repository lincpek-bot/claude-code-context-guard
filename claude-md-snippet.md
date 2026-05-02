## Compaction Awareness

When context window reaches **70%+**, proactively warn the user: state the current %, recommend `/compact`, and note what context to preserve. At **85%+**, make it the FIRST thing you say in your response. Statusline shows live % with color indicators; PreCompact hook plays Sosumi + macOS notification when auto-compaction triggers.
