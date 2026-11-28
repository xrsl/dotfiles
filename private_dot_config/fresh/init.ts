// `e` (~/.zshrc) sets FRESH_TREE=1: open the file explorer beside the named file(s), keep focus
// on the file. Focusing opens it without toggling (`e .` already has it open). Plain
// `fresh`/$EDITOR (git commit) leaves it closed.
editor.on("plugins_loaded", () => {
  if (editor.getEnv("FRESH_TREE")) {
    editor.executeAction("focus_file_explorer");
    editor.executeAction("focus_editor");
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
