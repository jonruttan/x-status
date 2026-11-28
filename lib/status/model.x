; # x-status -- the state of x-lang and the libraries built on it
;
; ## lib/status/model.x -- GitHub's answer as the rows the page shows
;
; @description From the Dict github-fetch makes: the platform's row (its
;   latest release, the engine main pins, its checks and pull requests)
;   and one row per repository whose bundle.xon reads.  Nothing here
;   touches the network, so the specs feed it what GitHub answers.
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
(module status/model)
(import x/codec/xon)
(import x/type/dict)
(import x/type/assoc)

; The value at the end of KEYS from D, or () where a key is missing or a
; value on the way is JSON null.
(def dig
  (fn (self d keys)
    (match
      ((null? keys) (if (eq? d (lit null)) () d))
      ((not (Dict dict? d)) ())
      ((not (d has? (first keys))) ())
      (#t (self (d get (first keys)) (rest keys))))))

; The forms of a manifest's TEXT, or () where it does not read.
(def manifest-forms
  (fn (_ text) (if (str? text) (guard (_ ()) (Xon parse text)) ())))

; The first argument of the form headed HEAD in FORMS, or ().
(def form-arg
  (fn (_ forms head)
    ((fn (_ f) (if (if (pair? f) (pair? (rest f)) #f) (first (rest f)) ()))
     (List find (fn (_ f) (if (pair? f) (eq? (first f) head) #f)) forms))))

; Each (requires-bundle "NAME" ...) row's NAME.
(def form-bundles
  (fn (_ forms)
    (List map (fn (_ f) (first (rest f)))
      (List filter (fn (_ f) (if (pair? f) (if (eq? (first f) (lit requires-bundle)) (pair? (rest f)) #f) #f))
        forms))))

; GitHub's check rollup STATE as the page says it: green, red, running or
; none (no checks reported).
(def ci-word
  (fn (_ state)
    (match
      ((null? state) (lit none))
      ((str=? state "SUCCESS") (lit green))
      ((str=? state "FAILURE") (lit red))
      ((str=? state "ERROR") (lit red))
      (#t (lit running)))))

; An open pull request's row.
(def pr-row
  (fn (_ pr)
    (def commits (dig pr (list "commits" "nodes")))
    (list (pair (lit number) (dig pr (list "number")))
          (pair (lit title) (dig pr (list "title")))
          (pair (lit url) (dig pr (list "url")))
          (pair (lit draft) (eq? (dig pr (list "isDraft")) #t))
          (pair (lit conflict) ((fn (_ m) (if (str? m) (str=? m "CONFLICTING") #f)) (dig pr (list "mergeable"))))
          (pair (lit ci) (ci-word (if (pair? commits) (dig (first commits) (list "commit" "statusCheckRollup" "state")) ()))))))

; How many releases newer than TAG RELEASES holds, newest first: 0 for the
; newest, () for a tag that is not among them.
(def releases-behind (fn (_ tag releases) (if (str? tag) (List index-of tag releases) ())))

; The row of repository REPO, RELEASES being the platform's tags newest
; first; () where it has no bundle.xon that reads.
(def repo-row
  (fn (_ repo releases)
    (def forms (manifest-forms (dig repo (list "manifest" "text"))))
    (def pin (form-arg forms (lit requires-release)))
    (if (null? forms) ()
      (list (pair (lit repo) (dig repo (list "name")))
            (pair (lit url) (dig repo (list "url")))
            (pair (lit name) (form-arg forms (lit name)))
            (pair (lit kind) (if (null? (form-arg forms (lit entry))) (lit library) (lit application)))
            (pair (lit pin) pin)
            (pair (lit behind) (releases-behind pin releases))
            (pair (lit requires) (form-bundles forms))
            (pair (lit release) (dig repo (list "latestRelease" "tagName")))
            (pair (lit ci) (ci-word (dig repo (list "defaultBranchRef" "target" "statusCheckRollup" "state"))))
            (pair (lit pushed) (dig repo (list "pushedAt")))
            (pair (lit prs) (List map pr-row (dig repo (list "pullRequests" "nodes"))))))))

; The value at KEY in ROW.
(def row-get (fn (_ key row) (rest (Assoc find key row))))

; The model of DATA, a Dict github-fetch made: an alist of date, platform
; (the platform's row) and libraries (every repository's row, in name
; order).
(def status-model
  (fn (_ data)
    (def plat (dig data (list "platform")))
    (def releases (List map (fn (_ r) (dig r (list "tagName"))) (dig plat (list "releases" "nodes"))))
    (def repos (dig data (list "repositories")))
    (def own (List find (fn (_ r) (equal? (dig r (list "name")) (dig plat (list "name")))) repos))
    (list (pair (lit date) (dig data (list "date")))
          (pair (lit platform)
                (list (pair (lit repo) (dig plat (list "name")))
                      (pair (lit url) (dig plat (list "url")))
                      (pair (lit release) (if (pair? releases) (first releases) ()))
                      (pair (lit releases) releases)
                      (pair (lit engine) (form-arg (manifest-forms (dig plat (list "enginePin" "text"))) (lit release)))
                      (pair (lit ci) (ci-word (dig own (list "defaultBranchRef" "target" "statusCheckRollup" "state"))))
                      (pair (lit prs) (List map pr-row (dig own (list "pullRequests" "nodes"))))))
          (pair (lit libraries)
                (List filter pair? (List map (fn (_ r) (repo-row r releases)) repos))))))

(provide status/model status-model repo-row pr-row ci-word releases-behind row-get dig
  manifest-forms form-arg form-bundles)
