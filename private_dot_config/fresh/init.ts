// `e` (~/.zshrc) sets FRESH_TREE=1: open the file explorer beside the named file(s), keep focus
// on the file. Focusing opens it without toggling (`e .` already has it open). Plain
// `fresh`/$EDITOR (git commit) leaves it closed.
// Ctrl+Shift+G (config.json): VS Code's Source Control view. Hide the file explorer and show
// the review with its changed-files panel. No API reports the explorer's state, but focusing
// always opens it, so focus then toggle always closes it. The files panel is a toggle too:
// flip it only when this press opens the review, so a second press just switches back to it.
// The review builds after start_review_diff returns, so wait for it (up to 3 s). Its tab title
// is "*Review Diff*", but listBuffers() sees only the group's virtual panels, "*diff*" and
// "*files*" among them, so look for those.
const reviewOpen = () => {
  const names = editor.listBuffers().filter((b) => b.is_virtual).map((b) => b.name);
  return names.includes("*diff*") && names.includes("*files*");
};
// `eh` skips the explorer trick: `fresh --no-restore` starts with it closed, and opening it
// scans the tree, which held the review back about 0.4 s. `eh FILE` skips the files panel too:
// `eh`'s filter keys open it, and it closes it again after.
const openReview = async (closeExplorer, files) => {
  const wasOpen = reviewOpen();
  if (closeExplorer) {
    editor.executeAction("focus_file_explorer");
    editor.executeAction("toggle_file_explorer");
  }
  editor.executeAction("start_review_diff");
  if (wasOpen || !files) return;
  for (let i = 0; i < 150 && !reviewOpen(); i++) await editor.delay(20);
  editor.executeAction("review_toggle_files_panel");
};
globalThis.review_changes = () => openReview(true, true);
// The empty [No Name] tab beside an `eh` review stays: closing it makes fresh open a fresh one,
// as it keeps one ordinary buffer open and the review's virtual panels don't count.
editor.registerCommand("Review Changes", "Review Diff with the changed-files list, no explorer", "review_changes");

// Ctrl+E (config.json): in the review, show or hide its changed-files list (the review's `F`);
// anywhere else, the file explorer.
const REVIEW_PANELS = ["*sticky*", "*toolbar*", "*diff*", "*files*", "*comments*"];
globalThis.toggle_sidebar = () => {
  const active = editor.listBuffers().find((b) => b.id === editor.getActiveBufferId());
  const inReview = active?.is_virtual && REVIEW_PANELS.includes(active.name);
  editor.executeAction(inReview ? "review_toggle_files_panel" : "toggle_file_explorer");
};
editor.registerCommand("Toggle Sidebar", "Review's files list in a review, else the file explorer", "toggle_sidebar");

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
    openReview(false, !editor.getEnv("FRESH_REVIEW_FILE")); // Ctrl+Shift+G's view
    return;
  }
  // fresh has no range-review action that takes an argument; its review plugin
  // listens for a confirmed "review-range" prompt, so fill one and confirm it.
  editor.startPromptWithInitial("Review range:", "review-range", review);
  editor.executeAction("prompt_confirm");
});
