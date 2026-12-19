---
name: commit
description: Write a commit message in this project's Changed / Reason format and commit. Use when the user asks to commit.
---

Commit the current changes with a message in this project's format.

1. Run `git status --short` and `git diff --cached`.
   - If something is staged, commit only what is staged.
   - If nothing is staged, list the changed files and ask the user which to
     include, then `git add` exactly those. Never stage files that likely hold
     secrets (.env, credentials, `.claude/settings.local.json`).
2. Read the diff of what will be committed (`git diff --cached`) so the
   message describes the real change, not a guess.
3. Write the message in English, in this form:

   ```
   <Summary line: imperative, under ~60 characters, no period>

   - Changed
       <what changed, one line per item, indented 4 spaces>
   - Reason
       <why it changed, indented 4 spaces>

   <attribution trailer, if the session gives one>
   ```

   Example:

   ```
   Move sim outputs to sim/results

   - Changed
       sim/Makefile runs xvlog/xelab/xsim inside sim/results/
       make clean removes sim/results/
   - Reason
       Keep logs and waveforms out of the source folder so stale results
       are not mistaken for current ones
   ```

4. Commit with `git commit -F -` and a heredoc so the indentation is kept.
5. Show `git log -1 --stat`. Do not push.
