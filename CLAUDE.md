# pySagra – notes for Claude

The project is developed on two machines (Windows PC and MacBook), each with its own
Claude session. These rules travel with the repository, so both sessions follow them.

## Language

- Everything in the code is written in English: Python, SQL, forms (`.ui`) and any other
  source file, including identifiers, comments, docstrings, log messages and the texts
  shown to the user.
- Italian is applied only through the translations: the user-visible texts are wrapped in
  `_tr()` (or are translatable strings in the `.ui` forms) and translated in
  `Translation/ts/pySagra_it.ts`.
- The English text is the translation key: changing it in the code means changing the
  `<source>` in the `.ts` too, or the Italian translation is lost.
- The only Italian content outside the translations is the localized material: the
  Italian help (`Documentation/it`) and the `it_IT` reports.

## Git workflow

- `main` is the only long-lived branch and its history stays linear.
- For a piece of work, create a short-lived branch from an up-to-date `main`,
  make the changes and test them.
- When the work is done and the user asks to commit or finish it: commit on the branch,
  switch to `main`, merge with `git merge --ff-only <branch>` and delete the branch.
  If the fast-forward fails because `main` has moved on, rebase the branch on `main`
  first. Never create merge commits.
- Push (`git push origin main`) only when the user asks for it.
- Before starting, `git pull` on `main`: the other machine may have pushed in the
  meantime.
- Commit messages: in English, a short summary line (e.g. `report fixes`,
  `Copy tool: price lists, settings, ESC/POS printers`), then, for larger changes,
  a list of the main points.
- Commit the generated files together with their sources, as `makeall.bat`/`makeall.zsh`
  produce them: `App/Ui/*.py` from the `.ui` forms, `Translation/pySagra_it.qm` from the
  `.ts`, `resources_rc.py` from `resources.qrc`.
