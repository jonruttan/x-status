; # x-status -- the state of x-lang and the libraries built on it
;
; ## lib/status/run.x -- the entry
;
; @description `x -l status -- [OPTIONS]`.
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
(module status/run)
(import status/cli status-main)

(set! %lang-name "status")
(set! %repl-prompt "status> ")

; The operands: what follows the "--" after the launcher's own options.
; A launcher that passes the engine's own flags ahead of them, with no
; "--" between, has them left out.
(def %engine-flag?
  (fn (_ a) (List any? (fn (_ f) (str=? a f)) (list "--batch" "--quiet" "--no-color"))))
(def %operands
  (fn (self l) (if (if (null? l) #f (%engine-flag? (first l))) (self (rest l)) l)))

; The page is the point of running it: with no operands it is written all
; the same, the defaults taken.
(def main
  (fn (_) (Sys exit (status-main (%operands (rest (Sys args (lit program))))))))

(provide status/run main)
