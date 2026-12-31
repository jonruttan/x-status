# The page
# @weight 1

The libraries are grouped by the release each one pins, newest first;
pins older than the releases known, then libraries with no pin, last.
Everything taken from GitHub is escaped before it is written.


## escaping

### the four characters that change HTML are written as entities

```status
(write (html-escape "<a href=\"x\">&</a>"))
```
---
    "&lt;a href=&quot;x&quot;&gt;&amp;&lt;/a&gt;"

### nothing is written as nothing

```status
(write (html-escape ()))
```
---
    ""


## words

### how far behind, in words

```status
(write (List map behind-words (list 0 1 3 ())))
```
---
    ("the latest release" "1 release behind" "3 releases behind" "older than the last 40 releases")

### the day of an ISO time

```status
(write (list (day "2026-11-27T10:00:00Z") (day ())))
```
---
    ("2026-11-27" "")


## grouping

### newest pin first, an unknown pin then no pin last, names kept in order

```status
(def row (fn (_ repo pin) (repo-row (spec-repo repo (if (null? pin) "(name \"n\")\n" (spec-manifest "n" pin #t)) () ()) SPEC-RELEASES)))
(def gs (by-pin (list (row "a" "v0.63.0") (row "b" ()) (row "c" "v0.65.0") (row "d" "v0.12.0") (row "e" "v0.63.0"))))
(write (List map (fn (_ g) (pair (first g) (List map (fn (_ r) (row-get 'repo r)) (rest g)))) gs))
```
---
    (("v0.65.0" "c") ("v0.63.0" "a" "e") ("v0.12.0" "d") (() "b"))


## the page

### a pull request is linked, its title escaped, its state shown

```status
(def page (status-page (status-model (spec-data (list (spec-repo "x-top" (spec-manifest "top" "v0.63.0" #t) "SUCCESS"
                                                         (list (spec-pr 7 "a <b>" #t "MERGEABLE" "FAILURE"))))))))
(write (List map (fn (_ s) (spec-has? s page))
  (list "<a href=\"https://github.com/o/r/pull/7\"" "a &lt;b&gt;" "pill red" "pill draft" "2 releases behind, 1 library" "<b>")))
```
---
    (#t #t #t #t #t #f)

### a pull request whose jobs never started says cancelled, and is not counted red

```status
(def data (spec-data (list (spec-repo "x-top" (spec-manifest "top" "v0.63.0" #t) "SUCCESS"
                             (list (spec-pr 7 "bump" #f "MERGEABLE" "FAILURE"))))))
(data set! "checks" (spec-checks "c7" (list (pair "SUCCESS" 15) (pair "CANCELLED" 0))))
(def page (status-page (status-model data)))
(write (List map (fn (_ s) (spec-has? s page))
  (list "pill cancelled" ">cancelled</span>" "0 red, 1 cancelled" "pill red")))
```
---
    (#t #t #t #f)
