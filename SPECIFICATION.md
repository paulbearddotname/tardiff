# tardiff Specification

This document specifies what `tardiff` does, and the qualities its design relies on.
It describes behaviour, not how any particular version is written.

## Purpose

`tardiff` shows the differences between the contents of two tar archives, as `diff` would show them between two directories.
It lets a reader review or patch the changes between two releases without unpacking them by hand.

## Terms

- **Archive A**, **archive B**: the two tar files compared, `TAR_A` and `TAR_B`.
  A is the "before" side and B the "after" side.
- **Member**: a file, directory or link stored in an archive.
- **Workspace**: a private temporary directory that holds both extracted archives for the length of one run.
- **Comparison tool**: the system's `diff`, which `tardiff` runs to compare the extracted trees.

## Invocation

```text
tardiff [-h] [-aBbiNquw] [-I RE]... [-U NUM] [-x PAT]... [-s STRIP]
        [-- [DIFF_OPTION...] [--]] TAR_A TAR_B
```

### tardiff's own options

| Option | Effect |
| --- | --- |
| `-h` | Print the usage text to standard error and exit with status 0. |
| `-s STRIP` | Remove `STRIP` leading path components from every member when extracting. |

### Comparison options

These are passed to the comparison tool, in the order given, with the same meaning they have there.

| Option | Effect |
| --- | --- |
| `-a` | Compare every file as text. |
| `-B` | Ignore changes that only add or remove blank lines. |
| `-b` | Ignore changes in the amount of white space. |
| `-i` | Ignore case. |
| `-I RE` | Ignore changes whose lines all match `RE`. Repeatable. |
| `-N` | Treat a file missing from one archive as empty. |
| `-q` | Only say which files differ. |
| `-u` | Show a unified diff with 3 lines of context. |
| `-U NUM` | Show a unified diff with `NUM` lines of context. |
| `-w` | Ignore all white space. |
| `-x PAT` | Skip files and directories whose names match `PAT`. Repeatable. |

### Passing other options through

- A first `--` ends `tardiff`'s options.
- Everything between it and the archives is passed to the comparison tool unchanged, after the comparison options above.
- A second `--` after those options is optional, marks their end, and is dropped.
- The archives are always the last two arguments.
- Without a first `--`, exactly two arguments must remain after the options.

Every option value, whether given to `tardiff` or passed through, reaches the comparison tool exactly as typed, whatever characters it contains.
`--` given as an option's value, such as `-x --`, is that value, not a separator.

`tardiff` does not check option values or combinations itself.
The comparison tool checks `NUM` and the combinations, and the extraction checks `STRIP`.

## Validation

Each failure prints a message to standard error and exits with status 2.

| Condition | Message |
| --- | --- |
| Unknown option, too few arguments, extra arguments without `--`, or an empty archive name | the usage text |
| An archive that does not exist | `<file> not found` |
| An archive that is a directory | `<file> is a directory` |
| An archive that can't be read | `<file> is not readable` |
| An archive that can't be extracted, or a bad `STRIP` | the extraction's own message |
| An option or value the comparison tool rejects | the comparison tool's own message |

## Behaviour

1. A new workspace is created in the system's temporary directory, honouring `TMPDIR`, with an `a` directory and a `b` directory inside it.
2. Archive A is extracted in full into `a`, and archive B into `b`.
   - Compressed archives are recognised and decompressed by the extraction, where the system supports their format.
   - Owners stored in the archives are not restored, even when run as root.
   - With `-s`, leading path components are removed from every member.
   - Members are extracted with the extraction's own protections against absolute paths and `..`.
3. Every extracted file and directory is made readable and writable, and directories searchable, by the user running `tardiff`.
   This lets members stored without those permissions be compared and removed.
4. The two trees are compared recursively from inside the workspace, so every path in the output starts with `a/` or `b/`.
   A unified diff can therefore be applied with one leading component stripped, as with output from `git diff`.
5. The workspace is removed.

## Output

- Standard output carries only the comparison tool's output.
- Messages and the usage text go to standard error.
- Identical archives produce no output, unless a pass-through option asks for it.

## Exit status

| Status | Meaning |
| --- | --- |
| 0 | The archives' contents are the same, after any options that ignore changes. |
| 1 | The archives' contents differ. |
| 2 | Trouble: bad arguments, an unreadable archive, a failed extraction, an error from the comparison tool, or an interrupting signal. |

These are the comparison tool's own statuses, so `tardiff` can be used as a test, as in `if tardiff A B`.

## Non-functional requirements

### Whole extraction, not streaming

- Both archives are extracted in full before anything is compared.
  The archives are not read as streams and compared member by member.
- Disk use is the extracted size of both archives together, for the length of the run.
- Memory use is whatever the extraction and the comparison tool need.
  `tardiff` itself holds no listing of members.

### Comparison by directory walk

- The extracted trees are matched by path by the comparison tool's recursive walk.
  `tardiff` builds no listing or join of its own.
- Only content is compared.
  Permissions, owners and modification times are not.

### Clean-up

- The workspace is removed however the run ends: success, difference, error, or a hang-up, interrupt or termination signal.
- The archives are never changed.
- Nothing is written outside the workspace.

### Safety

- Option values are passed as data, and are never run or interpreted as commands.
- The workspace is private to the run, with a unique name.

### Portability

- Runs with any POSIX shell, including dash, bash and BusyBox.
- Works with the GNU, BSD (macOS) and BusyBox versions of the comparison and extraction tools, within the options each supports.
- An option the installed comparison tool doesn't support is reported by it, and `tardiff` exits with status 2.

## Limitations

- The workspace needs room for both archives extracted.
- Differences in permissions, owners or modification times are not shown.
- The comparison tool follows symbolic links.
  Where it supports one, a pass-through option can compare the links themselves.
- Archives can't be read from standard input.
- An archive whose name starts with `-` must be given with a leading `./`.
- Archives from untrusted sources rely on the extraction's own protections, so `tardiff` should not be run as root on them.
