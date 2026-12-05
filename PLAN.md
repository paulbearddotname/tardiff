# Plan: tardiff

`tardiff` compares two tar files with `diff`, by extracting them to a temporary directory.

This plan follows the style guides in `~/Repositories/styleguide`: Bash, Repository, Makefile, Man Page, README, CHANGELOG and SECURITY.
Where it departs from a guide, it says so.

## Usage

```text
tardiff version 1.0.0
Copyright (c) 2026 Paul Beard.
Website: paulbeard.name

tardiff compares two tar files with diff, by extracting them to a temporary directory.

Usage: tardiff [-h] [-aBbiNquw] [-I RE]... [-U NUM] [-x PAT]... [-s STRIP]
               [-- [DIFF_OPTION...] [--]] TAR_A TAR_B

Options:
 -h          show this help
 -a          compare every file as text
 -B          ignore changes that only add or remove blank lines
 -b          ignore changes in the amount of white space
 -i          ignore case
 -I RE       ignore changes whose lines all match RE
 -N          treat a file missing from one archive as empty
 -q          only say which files differ
 -u          show a unified diff with 3 lines of context
 -U NUM      show a unified diff with NUM lines of context
 -w          ignore all white space
 -x PAT      skip files and directories whose names match PAT
 -s STRIP    strip STRIP leading path components from each member
 DIFF_OPTION option passed to diff as it is
 TAR_A       tar file A
 TAR_B       tar file B

Examples:
  Show a unified diff of two releases, ignoring their top-level directories
    tardiff -u -s 1 project-1.0.tar.gz project-1.1.tar.gz
  List the files that differ, skipping object files
    tardiff -q -x '*.o' old.tar new.tar
  Compare symbolic links instead of following them, with GNU diff
    tardiff -u -- --no-dereference -- old.tar new.tar
```

The same description sentence goes in the README, apart from the backticks.

## POSIX sh

`tardiff` is a POSIX sh script, so that it runs with BusyBox's `sh` as well as dash, bash and the macOS `/bin/sh`.
The Bash Style Guide is written for bash, so this is the biggest departure from the guides.
`tardiff` follows the guide wherever the rule still applies in sh: formatting, upper-case variable names, `${VAR:?}`, `--` before operands, the `usage` text, the `getopts` shape, messages on stderr, the temporary directory and its trap.

What changes, and why:

| Bash Style Guide | `tardiff` | Why |
| --- | --- | --- |
| `#!/usr/bin/env bash` | `#!/bin/sh` | `/bin/sh` is on every POSIX system. BusyBox images have no bash |
| `set -o pipefail` | Not set | Not every `/bin/sh` has it, and `tardiff` has no pipelines |
| `[[ ]]` | `[ ]` and `case` | `[[ ]]` is bash. Quote every operand of `[ ]` |
| Arrays | `"$@"`, and numbered variables named in an `eval` string | sh has no arrays. See below |
| `declare -i`, `local` | Plain variables, all global | Neither is POSIX. There are only a few small functions |
| `lower-hyphen` function names | `lower_underscore` | POSIX function names can't contain hyphens, and dash rejects them |
| `echo` for all output | `printf '%s\n'` for anything that includes a variable | sh's `echo` may read backslashes and `-n` in a value. `usage`'s text is constant, apart from the script's name, so it keeps `echo` |
| `[[ ]] \|\| exit` for bash 3.2 | Not needed | A failing `[ ]` stops the script under `set -e` in every sh |

`set -e` stays, with its one-line comment.
`mktemp` and `tar` aren't in POSIX, but macOS, GNU and BusyBox all have them, with the options `tardiff` uses.

## Diff options

`tardiff` takes the `diff` options that are relevant to comparing two extracted archives and that GNU diff (Linux) and BSD diff (macOS, FreeBSD) both have:

| Option | `diff` meaning | Why it's relevant |
| --- | --- | --- |
| `-a` | Treat every file as text | Archives often hold files that `diff` takes for binary |
| `-B` | Ignore blank-line changes | Comparing generated or reformatted files |
| `-b` | Ignore changes in the amount of white space | As above |
| `-i` | Ignore case | As above |
| `-I RE` | Ignore changes whose lines all match `RE` | Hiding build stamps and version lines. Repeatable |
| `-N` | Treat a missing file as empty | Shows the contents of added and removed files, not just `Only in` |
| `-q` | Only say which files differ | A quick list of changed files |
| `-u` | Unified diff, 3 lines of context | The usual patch format |
| `-U NUM` | Unified diff, `NUM` lines of context | As above |
| `-w` | Ignore all white space | As `-b` |
| `-x PAT` | Skip names matching `PAT` | Leaving out build output and metadata. Repeatable |

- `-r` is always passed, because comparing two archives only makes sense recursively, so it is not a `tardiff` option.
- Left out because they don't suit comparing directories, or aren't in both implementations: `-c`/`-C`, `-e`, `-n`, `-y`, `-D`, `-p`, `-F`, `-t`, `-T`, `-l`, `-S`, `-d`, `-X`, `-L`, `-Z`, `-E`.
  Any of them can still be given after `--`.
- `tardiff` doesn't check option values or combinations itself.
  `diff` checks `NUM` and rejects or resolves combinations such as `-q -u`, and `tar` checks `STRIP`.
  Either way, `tardiff` exits 2 with the tool's own message.
- BusyBox diff isn't one of the implementations the options are chosen for, but it is tested: see [Tests](#tests).

## `--` and extra diff options

The arguments come in this order, so options still come before the positional arguments, as the Bash Style Guide requires:

```text
tardiff [OPTION...] [-- [DIFF_OPTION...] [--]] TAR_A TAR_B
```

- The first `--` ends `tardiff`'s own options.
  Everything between it and the tar files goes to `diff` as it is, after `tardiff`'s own diff options.
- A second `--`, after the diff options, is optional.
  It makes the end of the diff options plain to a reader, and is dropped before `diff` runs.
- The tar files are always the last two arguments.
- Without a first `--`, there must be exactly two arguments left after the options.
- A tar file whose name starts with `-` is given with a leading `./` (`./-x.tar`), as with most commands.
  Without it, `getopts` would read `-x.tar` as `-x` with the pattern `.tar`, and `tar` would read a file named `-` as stdin.
  `tardiff` doesn't add the `./` itself.

## Parsing without arrays

sh's only array is `"$@"`, so `tardiff` builds the `diff` command in it, in four steps.

**1. Collect `tardiff`'s diff options in a string for `eval`, without quoting any values.**
Each option value is stored in its own numbered variable, `VALUE_1`, `VALUE_2` and so on.
`DIFF_OPTIONS` holds the option letters and references to those variables, such as `-q -I "${VALUE_1?}" -x "${VALUE_2?}" `, never the values themselves.
The `eval` that stores a value is given only the variable's number and the literal text `${OPTARG?}`, so the value is assigned, never parsed.

`printf %q` would quote the values instead, but it isn't POSIX: dash's `printf` and macOS's `/usr/bin/printf` both reject it.
Numbered variables need no quoting at all, so `tardiff` has no quoting function.

**2. Notice whether `getopts` consumed a `--`.**
`getopts` consumes the first `--` itself, so the arguments left don't show whether there was one.
The argument before `OPTIND` doesn't either, because it is also `--` after `-x --`, where `--` is the pattern.
Instead, the loop records `OPTIND` at the end of every option, and a `--` was consumed if `OPTIND` moved past that:

```sh
DIFF_OPTIONS=
VALUES=0
OPTIONS_END=1
while getopts haBbiI:NquU:wx:s: OPT
do
    case "${OPT?}" in
        a|B|b|i|N|q|u|w)
            DIFF_OPTIONS="${DIFF_OPTIONS?}-${OPT:?} "
            ;;
        I|U|x)
            VALUES=$((VALUES + 1))
            eval "VALUE_${VALUES:?}=\${OPTARG?}"
            DIFF_OPTIONS="${DIFF_OPTIONS?}-${OPT:?} \"\${VALUE_${VALUES:?}?}\" "
            ;;
        s)
            STRIP=${OPTARG?}
            ;;
        *)
            usage
            [ "${OPT?}" = h ] || exit 2
            exit
            ;;
    esac
    OPTIONS_END=${OPTIND:?}
done

SEPARATOR=1 #false
if [ "${OPTIND:?}" -gt "${OPTIONS_END:?}" ] # getopts consumed a --
then
    SEPARATOR=0 #true
fi
shift $((OPTIND - 1))
```

**3. Take the tar files from the end, and keep the diff options.**
After the count checks, read the last two arguments by position, with `eval` given only numbers, never values.
Then rotate the arguments, keeping the first `N`, which drops the tar files, and the second `--` if there is one:

```sh
eval "TAR_A=\${$(($# - 1))}"
eval "TAR_B=\${$#}"

N=$(($# - 2))
if [ "${N:?}" -gt 0 ] && eval "[ \"\${${N:?}}\" = -- ]" # Drop a second --
then
    N=$((N - 1))
fi

I=0
for ARG
do
    shift
    I=$((I + 1))
    if [ "${I:?}" -le "${N:?}" ]
    then
        set -- "$@" "${ARG?}"
    fi
done
```

**4. Put `tardiff`'s diff options in front.**
`eval "set -- ${DIFF_OPTIONS?} \"\$@\""` makes `"$@"` the full list of diff options.
`eval` only ever sees option letters, references to `VALUE_n`, and `"$@"`, so no value from the command line is parsed as shell code.

This was checked with macOS `/bin/sh` (bash 3.2 in POSIX mode), dash, bash 5 and zsh, with values containing `'`, `"`, `$`, `\`, backquotes, spaces and newlines, and an empty value, and with `-x --`, `-x-- a b`, `-qu -- a b` and `-- -- a b`.
The container tests check it again in BusyBox's `sh`.

## How it works

1. Parse the arguments as above, then check that `TAR_A` and `TAR_B` are non-empty and readable files.
2. Create `T=$(mktemp -d -- "${TMPDIR:-/tmp}/tardiff.XXXXXX")`, with `_trap` removing it on `EXIT`.
3. Make `"${T:?}/a"` and `"${T:?}/b"`, and extract each tar into its own directory with an `extract` function:
   `tar -x -o -f "${1:?}" -C "${2:?}"`, with `--strip-components "${STRIP?}"` added in an `if [ "${STRIP+set}" ]` when `-s` is given, even with an empty value, so that `tar` reports it.
   - `-o` stops tar restoring the archive's owners when run as root. GNU tar, bsdtar and BusyBox tar all read `-o` this way when extracting.
   - GNU tar and bsdtar both support `--strip-components`. BusyBox has it when built with long options, as its official image is.
   - The tars detect gzip, bzip2 and xz compression themselves, so `tardiff` doesn't need options for them.
4. Run `chmod -R u+rwX` on both directories, so that members stored without read permission can be compared, and members stored without write permission can be removed by the trap.
5. In a subshell, `cd -- "${T:?}"` and run `diff -r "$@" -- a b`.
   Running from inside the temporary directory makes the paths in the output `a/path` and `b/path`, as in `git diff`, so a unified diff can be applied with `patch -p1`.
6. Exit with `diff`'s status, which `set -e` would otherwise turn into an early exit: `STATUS=0`, `( ... ) || STATUS=$?`, then `exit "${STATUS:?}"`.

## Decisions

- **The strip option is `-s`.**
  `diff -s` reports identical files, so it isn't a `tardiff` option, but it can still be given after `--`.
- **Exit statuses are `diff`'s**: 0 if the archives are the same, 1 if they differ, 2 for trouble.
  This departs from the Bash Style Guide's `exit 1` for bad arguments, because 1 must keep meaning "different" for callers such as `if tardiff ...`.
  Bad arguments, a missing tar, and a failed extraction all exit 2.
  A failing `tar` needs `|| exit 2`, because `set -e` would exit with tar's own status.
  An unknown option exits 2 too, so the getopts `*)` branch uses `[ "${OPT?}" = h ] || exit 2` and `exit`, instead of the guide's `exit` alone.
- **Stdout carries only `diff`'s output.**
  Messages and usage go to stderr.
- **The tar files are not changed**, and nothing is written outside the temporary directory.

## Files

The checklist from the Repository Style Guide:

| File | Contents |
| --- | --- |
| `tardiff` | The script, executable, in POSIX sh as above |
| `tardiff.1` | The man page, built from the `-h` text, following the Man Page Style Guide |
| `README.md` | Following the README Style Guide, with `## Limitations` from this plan. Requirements: a POSIX `sh`, `diff`, `tar`, `mktemp` |
| `CHANGELOG.md` | `## Unreleased`, then `## 1.0.0` with "First release." |
| `SECURITY.md` | From the SECURITY Style Guide's example |
| `LICENSE` | BSD 2-Clause, `Copyright (c) 2026 Paul Beard. All rights reserved.` |
| `Makefile` | `TOOL = tardiff`, from the Makefile Style Guide's example |
| `lint` | The Bash Style Guide's `lint` script, in POSIX sh. See below |
| `test` | The tests below, in POSIX sh, so that they run in the BusyBox image |
| `.editorconfig` | The Repository Style Guide's content, exactly |
| `.gitattributes` | The Repository Style Guide's content, exactly |

The Repository Style Guide describes `<tool>` as a bash script, so `tardiff` departs from it there too.
`shellcheck` reads the `#!/bin/sh` line and checks `tardiff`, `test` and `lint` as POSIX sh, so `lint` reports any bash feature used by mistake.

`lint` is the guide's script with these changes, so that every script in the repository is POSIX sh:

```sh
#!/bin/sh

find -- "$(dirname -- "$0")" -name '.?*' -prune -o -type f -exec sh -c 'IFS= read -r LINE <"$1" || true; case "${LINE?}" in "#!"*) ;; *) exit 1 ;; esac' sh {} \; -print -exec shellcheck {} + &&
find -- "$(dirname -- "$0")" -name '.?*' -prune -o -type f -name '*.1' -print -exec mandoc -T lint {} +
```

- The shebang test runs in `sh -c` with `case`, instead of `bash -c` with `[[ ]]`.
- It reads the first line with `read`, instead of `head -c 2`, because `head -c` isn't POSIX.
  `|| true` keeps a script whose only line has no newline, where `read` returns 1 but still sets `LINE`.
- The file name is passed as `$1`, with `sh` as `$0`, so that it shows in any error message as `sh`, not as a file name.

This was checked with macOS `/bin/sh`, dash and zsh: it finds scripts with and without a final newline, skips hidden files, empty files and files with no shebang, checks itself, and exits 1 when shellcheck reports a bash feature in a `#!/bin/sh` script.
`lint` still only runs on the developer's machine, because the containers don't have `shellcheck` or `mandoc`.

`PLAN.md` is removed once the tool is released.

## Tests

`test` follows the Bash Style Guide's test script, written in POSIX sh: it runs `./lint`, builds its tar files in a temporary directory, and re-runs itself in containers when Podman, Docker or the macOS `container` tool is running.

### Where the tests run

| Where | `sh` | `diff` | `tar` | Set-up in the container |
| --- | --- | --- | --- | --- |
| macOS | bash 3.2, POSIX mode | BSD | bsdtar | None |
| `docker.io/library/debian` | dash | GNU | GNU | `apt-get update && apt-get install -y patch` |
| `docker.io/library/ubuntu` | dash | GNU | GNU | `apt-get update && apt-get install -y patch` |
| `docker.io/library/fedora` | bash 5, POSIX mode | GNU | GNU | `dnf install -y diffutils tar gzip patch` |
| `docker.io/library/busybox` | BusyBox | BusyBox | BusyBox | None |

- The guide's test script re-runs in Debian only, so running in four containers departs from it.
- sh has no arrays, so a `run_in_container IMAGE SETUP` function is called once per image.
  Each call runs `"${CONTAINER?}" run --rm -e IN_CONTAINER=0 -v "${PWD:?}":/wd -w /wd IMAGE sh -c 'SETUP && ./test'`.
- The set-up commands install only what the image lacks, and need network access. The BusyBox image needs none.
- Alpine and `bash:3.2` aren't used: they would run the same BusyBox `sh`, `diff` and `tar` as the BusyBox image, and macOS's `/bin/sh` already covers bash 3.2.
- Every container runs, even after one fails, and `test` exits non-zero at the end if any did, naming the images that failed.

### Skipping what an implementation lacks

The tests probe each `diff` option before testing it, and skip the test with a message on stderr if the installed `diff` rejects it:

```sh
diff_supports ()
{
    diff "$@" -- /dev/null /dev/null >/dev/null 2>&1 # Exits 2 on an unknown option
}

if diff_supports -I x
then
    ...
else
    echo 'Skipping -I: not supported by this diff' >&2
fi
```

- The `-s STRIP` tests probe `tar --strip-components` the same way, by extracting a small archive with it.
- The `-u` test that applies the output with `patch -p1` is skipped if `patch` isn't installed.
- Probing, instead of checking for BusyBox by name, follows the Bash Style Guide's portability rule, and keeps working if BusyBox gains an option.
- On macOS and the GNU containers, nothing should be skipped: the test prints what it skipped, so that a skip there shows up.

### Arguments

- `-h` prints usage and exits 0. An unknown option prints usage and exits 2.
- No arguments, or one, exit 2.
- Three arguments with no `--` exit 2.
- `-U abc` exits 2 with `diff`'s message, and `-s abc` and `-s ''` exit 2 with `tar`'s.
- A missing tar, and a file that isn't a tar, exit 2 and print a message on stderr.
- `-- a.tar b.tar` and `-- -- a.tar b.tar` both compare with no extra diff options.
- `-x -- a.tar b.tar` passes `--` as `-x`'s pattern, and isn't taken for a separator.
- `-x -- -- a.tar b.tar` passes `--` as the pattern, then sees a separator.
- `-- -s -- ./-x.tar b.tar` passes `-s` to `diff`, drops the second `--`, and reads `./-x.tar` as `TAR_A`.
- `-I` values containing `'`, `$`, `\`, a space, and a newline reach `diff` unchanged.

### Comparing

- Two identical archives print nothing and exit 0.
- Archives that differ in one file's content exit 1, and the output names `a/<file>` and `b/<file>`.
- A file only in one archive is reported with `Only in`.
- `-s 1` compares `project-1.0/` and `project-1.1/` as the same tree.
- A gzip-compressed archive compares equal to its uncompressed copy.

### Each `tardiff` diff option reaches `diff`

- `-a`: a file with a NUL byte shows line changes instead of `Binary files ... differ`.
- `-B`, `-b`, `-i`, `-w`: archives differing only in blank lines, spacing, case, or all white space respectively compare equal, and exit 0.
- `-I RE`: archives differing only in a matching line compare equal. Two `-I` options both apply.
- `-N`: an added file shows as a diff against an empty file, not `Only in`.
- `-q`: prints `Files a/<file> and b/<file> differ`.
- `-u`: the output applies cleanly with `patch -p1` to a copy of A, giving B.
- `-U 0`: the output has no context lines.
- `-x PAT`: a differing file matching `PAT` is skipped, and exits 0. Two `-x` options both apply.

### Pass-through

- `-- -s a.tar a.tar` prints `Files a/<file> and b/<file> are identical`.
- `-- -I 'a b' --` passes a pattern containing a space as one argument.

### Awkward input

- Tar files named `./-x.tar`, `./-` and `  .tar`, and members named `-hyphen`, `with space`, and `       `.
- A member stored with mode `000`, and a directory stored with mode `555`, are compared, and the temporary directory is still removed.
- The temporary directory is gone after every run, including failed ones: point `TMPDIR` at an empty directory, and check it is empty afterwards.

## Limitations

To go in the README's `## Limitations` and the man page's `BUGS`:

- Both archives are extracted in full, so the temporary directory needs room for both.
- `diff` compares contents only. Differences in permissions, owners or modification times are not shown.
- `diff` follows symbolic links. With GNU diff, `-- --no-dereference --` compares the links themselves.
- Options, including `tardiff`'s own diff options, are passed to whichever `diff` is installed. BusyBox diff lacks some of them, and long options such as `--no-dereference` only work with GNU diff. An option `diff` doesn't know makes `tardiff` exit 2.
- Tar files can't be read from stdin.
- Archive members are extracted with tar's own protections against absolute paths and `..`. Don't use `tardiff` as root on archives you don't trust.

## Order of work

1. `.editorconfig`, `.gitattributes`, `LICENSE`.
2. `tardiff`, then `lint`, until shellcheck passes.
3. `test`, until it passes on macOS and in all four containers.
4. `tardiff.1`, `Makefile`.
5. `README.md`, with the Help section generated by running `./tardiff -h`, and a Test section naming the four containers.
6. `CHANGELOG.md`, `SECURITY.md`.
7. Run `make lint` and `make test`, commit, and tag `v1.0.0`.
