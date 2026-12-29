; # x-status -- the state of x-lang and the libraries built on it
;
; ## tests/harness.x -- what the spec harness adds to the dialect
;
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The bundle kit's generator writes tests/lib/harness.gen.x: the dialect
; bundle.xon declares, the bundle's lib/ on the import path, then this
; file.  Nothing is read at load and nothing asks the network: the specs
; feed the model what GitHub answers, as JSON text.
(import x/codec/json)
(import status/model status-model repo-row pr-row ci-word commit-word releases-behind row-get dig
  manifest-forms form-arg form-bundles)
(import status/page status-page html-escape by-pin behind-words day)
(import status/github failed-commits)

; A repository as GitHub answers for it: NAME, its bundle.xon TEXT (() for
; none), its checks' STATE and its open pull requests PRS, each as JSON text.
(def spec-repo
  (fn (_ name text state prs)
    (Json parse
      (Str8 append
        "{\"name\":" (Json emit name) ",\"url\":\"https://github.com/o/" name "\","
        "\"pushedAt\":\"2026-11-27T10:00:00Z\",\"latestRelease\":null,"
        "\"manifest\":" (if (null? text) "null" (Str8 append "{\"text\":" (Json emit text) "}")) ","
        "\"defaultBranchRef\":{\"target\":{\"statusCheckRollup\":"
        (if (null? state) "null" (Str8 append "{\"state\":\"" state "\"}")) "}},"
        "\"pullRequests\":{\"nodes\":[" (Str8 join "," prs) "]}}"))))

; An open pull request as JSON text: NUMBER, TITLE, DRAFT, MERGEABLE and
; its last commit's checks STATE; the commit's id is c and the number.
(def spec-pr
  (fn (_ number title draft mergeable state)
    (Str8 append
      "{\"number\":" (Str8 str number) ",\"title\":" (Json emit title)
      ",\"url\":\"https://github.com/o/r/pull/" (Str8 str number) "\""
      ",\"isDraft\":" (if draft "true" "false") ",\"mergeable\":\"" mergeable "\""
      ",\"commits\":{\"nodes\":[{\"commit\":{\"id\":\"c" (Str8 str number) "\",\"statusCheckRollup\":{\"state\":\"" state "\"}}}]}}")))

; A commit as GitHub answers for it: its node ID and its rollup's STATE.
(def spec-commit
  (fn (_ id state)
    (Json parse (Str8 append "{\"id\":\"" id "\",\"statusCheckRollup\":{\"state\":\"" state "\"}}"))))

; A commit's checks under its ID, as github-checks answers: each of RUNS a
; pair of a check run's conclusion (() for none yet) and its steps.
(def spec-checks
  (fn (_ id runs)
    (Json parse
      (Str8 append "{\"" id "\":["
        (Str8 join ","
          (List map
            (fn (_ r)
              (Str8 append "{\"name\":\"job\",\"conclusion\":"
                (if (null? (first r)) "null" (Str8 append "\"" (first r) "\""))
                ",\"steps\":{\"totalCount\":" (Str8 str (rest r)) "}}"))
            runs))
        "]}"))))

; The platform's tags, newest first.
(def SPEC-RELEASES (list "v0.65.0" "v0.64.0" "v0.63.0"))

; A whole answer: the platform x-lang with SPEC-RELEASES, and REPOS.
(def spec-data
  (fn (_ repos)
    (Json parse
      (Str8 append
        "{\"date\":\"Sat, 28 Nov 2026 05:00:00 GMT\",\"platform\":{\"name\":\"x-lang\","
        "\"url\":\"https://github.com/o/x-lang\",\"releases\":{\"nodes\":["
        (Str8 join "," (List map (fn (_ t) (Str8 append "{\"tagName\":\"" t "\"}")) SPEC-RELEASES))
        "]},\"enginePin\":{\"text\":\"(engine \\\"x-engine-c\\\")\\n(release \\\"v0.2.32\\\")\\n\"}},"
        "\"repositories\":[" (Str8 join "," (List map (fn (_ r) (Json emit r)) repos)) "]}"))))

; A bundle.xon naming NAME, pinning PIN and, where ENTRY, with an entry.
(def spec-manifest
  (fn (_ name pin entry)
    (Str8 append "(name \"" name "\")\n(dialect he)\n(requires-release \"" pin "\")\n"
      (if entry "(entry run)\n" ""))))

; #t when NEEDLE is in TEXT.
(def spec-has? (fn (_ needle text) (not (null? (Str8 index-of needle text)))))
