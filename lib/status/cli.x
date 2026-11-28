; # x-status -- the state of x-lang and the libraries built on it
;
; ## lib/status/cli.x -- the command line
;
; @description `x -l status -- [OPTIONS]`: asks GitHub, or reads what an
;   earlier run saved, and writes the page.
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
(module status/cli)
(import x/sys/posix)
(import x/sys/opts)
(import x/sys/file)
(import x/codec/json)
(import status/github github-fetch)
(import status/model status-model)
(import status/page status-page)

(def status-version "0.1.0")

(def status-options
  (Opts declare "x -l status --" "[OPTIONS]"
    "Writes a page of the state of x-lang and every public library its owner\npublishes: each library's x-lang release, its own release, its checks and its\nopen pull requests.  GitHub is asked with the token in GITHUB_TOKEN."
    (list (Opts arg "-o" "--out" "DIR" "Write the page to DIR/index.html (site)")
          (Opts arg "-u" "--owner" "LOGIN" "The GitHub account whose repositories are read (GITHUB_REPOSITORY_OWNER)")
          (Opts arg "-p" "--platform" "REPO" "The platform's repository among them (x-lang)")
          (Opts arg "-s" "--save" "FILE" "Also write what GitHub answered to FILE, as JSON")
          (Opts arg "-f" "--from" "FILE" "Read what an earlier --save wrote instead of asking GitHub")
          (Opts flag "-V" "--version" "Print the version and exit")
          (Opts flag "-h" "--help" "Print this help and exit"))
    (pair (lit help) #f)))

(def %say (fn (_ fd text) (Sys fd-write fd text)))

; The option's value, or DEFAULT where it was not given.
(def %value-or (fn (_ opts flag default) ((fn (_ v) (if (null? v) default v)) (Opts value opts flag))))

; What to write the page from: the saved answer at FROM, or GitHub's.
(def %data
  (fn (_ from owner platform)
    (if (null? from)
      (github-fetch (Sys getenv "GITHUB_TOKEN") owner platform)
      (Json parse (File read-all from)))))

(def %write!
  (fn (_ opts owner)
    (def out (%value-or opts "-o" "site"))
    (def save (Opts value opts "-s"))
    (def data (%data (Opts value opts "-f") owner (%value-or opts "-p" "x-lang")))
    (unless (null? save) (File write-all save (Json emit data)))
    (unless (File exists? out) (File mkdir out))
    (File write-all (Str8 append out "/index.html") (status-page (status-model data)))
    (%say 1 (Str8 append "x-status: wrote " out "/index.html\n"))
    0))

(def status-main
  (fn (_ args)
    (def opts (Opts parse status-options args))
    (def owner (%value-or opts "-u" (Sys getenv "GITHUB_REPOSITORY_OWNER")))
    (match
      ((not (null? (Opts unknown opts)))
        (do (%say 2 (Str8 append "x-status: no such option: " (Opts unknown opts) "\n" (Opts usage status-options))) 2))
      ((Opts on? opts "-h") (do (%say 1 (Opts usage status-options)) 0))
      ((Opts on? opts "-V") (do (%say 1 (Str8 append "x-status " status-version "\n")) 0))
      ((not (null? (Opts operands opts)))
        (do (%say 2 (Str8 append "x-status: takes no operands\n" (Opts usage status-options))) 2))
      ((if (null? (Opts value opts "-f")) (null? (Sys getenv "GITHUB_TOKEN")) #f)
        (do (%say 2 "x-status: GITHUB_TOKEN is not set\n") 2))
      ((if (null? (Opts value opts "-f")) (null? owner) #f)
        (do (%say 2 "x-status: no owner: give --owner or set GITHUB_REPOSITORY_OWNER\n") 2))
      (#t (guard (e (do (%say 2 (Str8 str "x-status: " e "\n")) 1)) (%write! opts owner))))))

(provide status/cli status-main status-version status-options)
