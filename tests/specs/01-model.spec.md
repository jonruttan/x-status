# What GitHub answers, as rows
# @weight 1

The model reads a repository's bundle.xon with the platform's own xon
reader, counts how far behind the newest release its pin is, and keeps
each open pull request's checks, draft and conflict state.  The specs
feed it what GitHub answers, as JSON text; nothing asks the network.


## checks

### GitHub's rollup states read as four words

```status
(write (List map ci-word (list "SUCCESS" "FAILURE" "ERROR" "PENDING" "EXPECTED" ())))
```
---
    ('green 'red 'red 'running 'running 'none)


### a failed rollup whose only unsuccessful jobs never started is cancelled

```status
(write (commit-word (spec-commit "c1" "FAILURE")
         (spec-checks "c1" (list (pair "SUCCESS" 15) (pair "CANCELLED" 0) (pair "SKIPPED" 0)))))
```
---
    'cancelled

### a job that failed makes it red, whatever else never started

```status
(write (commit-word (spec-commit "c1" "FAILURE")
         (spec-checks "c1" (list (pair "FAILURE" 14) (pair "CANCELLED" 0)))))
```
---
    'red

### a job cancelled after it started is red

```status
(write (commit-word (spec-commit "c1" "FAILURE") (spec-checks "c1" (list (pair "CANCELLED" 12)))))
```
---
    'red

### with a job still running and none failed, it is running

```status
(write (commit-word (spec-commit "c1" "FAILURE") (spec-checks "c1" (list (pair "CANCELLED" 0) (pair () 3)))))
```
---
    'running

### a failed rollup whose checks are not known stays red

```status
(write (list (commit-word (spec-commit "c1" "FAILURE") ())
             (commit-word (spec-commit "c1" "FAILURE") (spec-checks "c2" (list (pair "CANCELLED" 0))))))
```
---
    ('red 'red)

### a rollup that did not fail keeps its word

```status
(write (commit-word (spec-commit "c1" "SUCCESS") (spec-checks "c1" (list (pair "CANCELLED" 0)))))
```
---
    'green

### the commits whose checks are asked for: failed rollups, a default branch's and a pull request's

```status
(def with-id (fn (_ repo id) (do ((dig repo (list "defaultBranchRef" "target")) set! "id" id) repo)))
(write (failed-commits
  (list (with-id (spec-repo "a" () "FAILURE" (list (spec-pr 3 "t" #f "MERGEABLE" "SUCCESS") (spec-pr 4 "t" #f "MERGEABLE" "ERROR"))) "m1")
        (with-id (spec-repo "b" () "SUCCESS" (list (spec-pr 5 "t" #f "MERGEABLE" "PENDING"))) "m2")
        (spec-repo "c" () () ()))))
```
---
    ("m1" "c4")

## the manifest

### the pin, the name and the entry are read from bundle.xon

```status
(def fs (manifest-forms (spec-manifest "top" "v0.60.0" #t)))
(write (list (form-arg fs 'requires-release) (form-arg fs 'name) (form-arg fs 'entry)))
```
---
    ("v0.60.0" "top" 'run)

### comments are no forms

```status
(write (form-arg (manifest-forms "; (requires-release \"v0.1.0\")\n(name \"a\")\n") 'requires-release))
```
---
    ()

### each requires-bundle row's name

```status
(write (form-bundles (manifest-forms "(name \"chess\")\n(requires-bundle \"gfx\" \"v0.1.0\" \"jonruttan/x-lib-gfx\")\n(requires-bundle \"sound\")\n")))
```
---
    ("gfx" "sound")

### a manifest that does not read is no forms

```status
(write (manifest-forms "(name \"a\""))
```
---
    ()


## how far behind

### the newest tag is 0 behind, an unknown one is not counted

```status
(write (List map (fn (_ t) (releases-behind t SPEC-RELEASES)) (list "v0.65.0" "v0.63.0" "v0.12.0" ())))
```
---
    (0 2 () ())


## a repository's row

### a library: no entry, its pin, and its checks

```status
(def r (repo-row (spec-repo "x-lib-gfx" (spec-manifest "gfx" "v0.64.0" #f) "SUCCESS" ()) SPEC-RELEASES))
(write (List map (fn (_ k) (row-get k r)) (list 'repo 'name 'kind 'pin 'behind 'ci 'release 'prs)))
```
---
    ("x-lib-gfx" "gfx" 'library "v0.64.0" 1 'green () ())

### an application with a red, conflicting draft pull request

```status
(def r (repo-row (spec-repo "x-top" (spec-manifest "top" "v0.60.0" #t) "SUCCESS"
                   (list (spec-pr 7 "fix: it" #t "CONFLICTING" "FAILURE"))) SPEC-RELEASES))
(def p (first (row-get 'prs r)))
(write (list (row-get 'kind r) (row-get 'behind r)
             (List map (fn (_ k) (row-get k p)) (list 'number 'title 'draft 'conflict 'ci))))
```
---
    ('application () (7 "fix: it" #t #t 'red))

### a repository with no bundle.xon has no row

```status
(write (repo-row (spec-repo "notes" () () ()) SPEC-RELEASES))
```
---
    ()


## the whole answer

### the platform's release and engine, and only repositories with a manifest

```status
(def m (status-model (spec-data (list (spec-repo "x-lang" () "SUCCESS" (list (spec-pr 9 "feat: x" #f "MERGEABLE" "PENDING")))
                                      (spec-repo "x-awk" (spec-manifest "awk" "v0.63.0" #t) "SUCCESS" ())
                                      (spec-repo "notes" () () ())))))
(def plat (row-get 'platform m))
(write (list (row-get 'release plat) (row-get 'engine plat) (row-get 'ci plat)
             (List map (fn (_ p) (row-get 'number p)) (row-get 'prs plat))
             (List map (fn (_ r) (row-get 'repo r)) (row-get 'libraries m))))
```
---
    ("v0.65.0" "v0.2.32" 'green (9) ("x-awk"))
