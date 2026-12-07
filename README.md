# Tar Diff

`tardiff` compares two tar files with `diff`, by extracting them to a temporary directory.

Each tar file is extracted into its own directory, `a` or `b`, and `diff -r` compares the two.
The paths in the output start with `a/` and `b/`, as in `git diff`, so a unified diff can be applied with `patch -p1`.
Options between `--` and the tar files are passed to `diff` as they are, after `tardiff`'s own.
`tardiff` exits with the status of `diff`: 0 if the archives are the same, 1 if they differ, and 2 for trouble.
The temporary directory is removed however `tardiff` exits, and the tar files are not changed.

![tardiff: compare two tar files with diff, by extracting them to a temporary directory](tardiff.svg)

## Website

https://paulbeard.name

## Requirements

- A POSIX `sh`, such as dash, bash, or BusyBox `sh`
- `diff`, `tar` and `mktemp`: GNU, BSD (macOS) and BusyBox all work
- Optionally, `gzip`, `bzip2` or `xz`, for compressed archives with GNU tar

## Install

Install the tool, and its man page:

```bash
sudo make install
```

Then `man tardiff` shows the manual.
To install somewhere other than `/usr/local`, set `PREFIX`: `make install PREFIX="${HOME:?}/.local"`.
To remove the tool and its man page, run `sudo make uninstall`.

## Help

```text
$ tardiff -h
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

## Files

- `${TMPDIR:-/tmp}/tardiff.XXXXXX`: the temporary directory the tar files are extracted into. It is removed when `tardiff` exits.

## Limitations

- Both archives are extracted in full, so the temporary directory needs room for both.
- `diff` compares contents only. Differences in permissions, owners or modification times are not shown.
- `diff` follows symbolic links. With GNU diff, `-- --no-dereference --` compares the links themselves.
- Options are passed to whichever `diff` is installed. BusyBox diff lacks `-I` and `-x`, and long options such as `--no-dereference` only work with GNU diff.
- A tar file whose name starts with `-` must be given with a leading `./`, such as `./-x.tar`. Tar files can't be read from stdin.
- Archive members are extracted with `tar`'s own protections against absolute paths and `..`. Don't use `tardiff` as root on archives you don't trust.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Security

See [SECURITY.md](SECURITY.md) to report a security problem.

## Test

```bash
./test
```

The tests run `./lint` and then the tests on this machine, and again in Debian, Ubuntu, Fedora, BusyBox and Alpine containers when Podman, Docker or the macOS `container` tool is running. Compressed archives are tested with and without `gzip`, `bzip2` and `xz`.
Setting up the Debian, Ubuntu and Fedora containers installs `patch` and other missing tools, which needs network access.
Tests of options that the installed `diff` or `tar` doesn't support are skipped, and listed at the end.

## Licence

BSD 2-Clause licence. See [LICENSE](LICENSE).
