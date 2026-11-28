// `e` (~/.zshrc) sets FRESH_TREE=1: open the file explorer beside the named file(s), keep focus
// on the file. Focusing opens it without toggling (`e .` already has it open). Plain
// `fresh`/$EDITOR (git commit) leaves it closed. The focus round-trip drops vi mode's keymap
// while the plugin still thinks it is on, so re-arm it once the queued actions have run.
editor.on("plugins_loaded", async () => {
  if (editor.getEnv("FRESH_TREE")) {
    editor.executeAction("focus_file_explorer");
    editor.executeAction("focus_editor");
    await editor.delay(0);
    const vi = editor.getPluginApi("vi-mode");
    if (vi?.isEnabled()) {
      vi.disable();
      vi.enable();
    }
  }
  // `eh` (~/.config/zsh/functions/eh): FRESH_REVIEW=worktree opens the uncommitted-changes review,
  // any other value is a git range (A..B) for the range review.
  const review = editor.getEnv("FRESH_REVIEW");
  if (!review) return;
  if (review === "worktree") {
    editor.executeAction("start_review_diff");
    return;
  }
  // fresh has no range-review action that takes an argument; its review plugin
  // listens for a confirmed "review-range" prompt, so fill one and confirm it.
  editor.startPromptWithInitial("Review range:", "review-range", review);
  editor.executeAction("prompt_confirm");
});
