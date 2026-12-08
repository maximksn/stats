# maximksn/stats

A fork of [exelban/stats](https://github.com/exelban/stats) with a shared "Value format" for menu bar widgets.

## Branches

- `master` mirrors `upstream/master` and is never committed to.
- `feature/value-format` holds the change as one commit on top of upstream, plus this file.

## Updating from upstream

```bash
git fetch upstream
git switch master && git merge --ff-only upstream/master && git push origin master
git switch feature/value-format && git rebase master
```

Conflicts, if any, are small: the feature lives in two new files (`Kit/ValueFormat.swift`, `Tests/ValueFormat.swift`); existing files only get short hooks (Speed, Memory, Mini and Stack widgets, the Network, Disk, RAM and Sensors modules, and 8 lines in `project.pbxproj`).

## Value format

Every widget that prints a number in the menu bar has a **Value format** section in its settings:

| Option | Values | Default |
|---|---|---|
| Unit | Auto, KB, MB, GB, TB (Speed and Memory widgets) | Auto |
| Decimal places | Auto, 0–3 | Auto (the widget's previous rounding) |
| Width | Fit to value, Reserve space | Fit to value (previous behaviour) |
| Monospaced digits | on, off | off |

"Reserve space" sizes the widget once for the widest value it can show and never shrinks or grows it. With a fixed unit the Speed widget also reserves room for the module's maximum speed (Network 10 Gbit/s, Disk 16 GB/s).

For Network and Disk, "Unit" is the same setting as the module's existing "Unit" option. For Stack widgets, "Monospaced digits" replaces the old "Monospaced font" switch and keeps its value.

## Build and test

```bash
xcodebuild test -scheme Stats -destination 'platform=macOS' -only-testing:Tests/ValueFormatTests -only-testing:Tests/ValueFormatRenderTests CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=
```

Set `TEST_RUNNER_VF_RENDER_DIR=/some/dir` to also save PNG renders of each widget.
