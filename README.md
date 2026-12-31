# x-status

The state of x-lang and every public library built on it, as one page:
https://jonruttan.github.io/x-status/

For the platform: its latest release, the engine its main branch pins, the
checks on main and its open pull requests.  For each library, grouped by
the x-lang release its `bundle.xon` requires, newest first: whether it is a
library or an application, the libraries it requires, its own latest
release, the checks on its default branch, and each open pull request with
its checks and whether it is a draft or conflicts with its base.

Checks read as green, red or running.  Where the only checks that did not
pass were cancelled before a runner took them, so that nothing was tested
and nothing failed, they read as cancelled.

A repository is listed when its default branch has a `bundle.xon` that
reads.  Private and archived repositories are not.

## How it is written

The page is written by this bundle, in x: one GitHub GraphQL query a page
of 50 repositories, over x-lang's own HTTP and TLS clients, each
`bundle.xon` read with x-lang's xon reader.  The `Pages` workflow runs it
every half hour, on a push to main and by hand, on the x-lang release
`bundle.xon` declares, and publishes the result on GitHub Pages.

## Run

```sh
GITHUB_TOKEN=... x -l status -- --owner jonruttan --out site
```

`--save FILE` also writes what GitHub answered, as JSON, and `--from FILE`
writes the page from such a file without asking GitHub.  `--help` lists
every option.

## Tests

```sh
make check
```

The specs feed the model and the page what GitHub answers, as JSON text;
nothing in them asks the network.

## Licence

MIT No Attribution (MIT-0).  See [LICENSE](LICENSE).
