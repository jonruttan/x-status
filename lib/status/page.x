; # x-status -- the state of x-lang and the libraries built on it
;
; ## lib/status/page.x -- the model as one HTML page
;
; @description The platform first: its release, the engine main pins, its
;   checks and open pull requests.  Then the libraries grouped by the
;   x-lang release each one's bundle.xon requires, newest first, each with
;   its own release, its default branch's checks and its open pull
;   requests.  The page is one file with its style inline.
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
(module status/page)
(import status/model row-get)

; TEXT with &, <, > and " written as HTML entities; () as "".
(def html-escape
  (fn (_ text)
    (if (null? text) ""
      (Str8 replace "\"" "&quot;"
        (Str8 replace ">" "&gt;"
          (Str8 replace "<" "&lt;"
            (Str8 replace "&" "&amp;" (Str8 str text))))))))

; The date part of an ISO time, "2026-11-28T12:00:00Z" -> "2026-11-28".
(def day (fn (_ iso) (if (str? iso) (if (< 9 (Str8 length iso)) (Str8 sub 0 10 iso) iso) "")))

(def %link
  (fn (_ url text) (Str8 append "<a href=\"" (html-escape url) "\">" (html-escape text) "</a>")))

(def %pill (fn (_ word) (Str8 append "<span class=\"pill " word "\">" word "</span>")))

; A check word as a pill; none says nothing, and cancelled says what it
; means where the pointer rests.
(def %ci
  (fn (_ word)
    (match
      ((eq? word (lit none)) "")
      ((eq? word (lit cancelled))
        "<span class=\"pill cancelled\" title=\"A job was cancelled before a runner took it; no check failed.\">cancelled</span>")
      (#t (%pill (Str8 str word))))))

; A pull request: its number linked, its title as the link's tip, then its
; checks, and draft or conflict where it is one.
(def %pr
  (fn (_ pr)
    (Str8 append
      "<li><a href=\"" (html-escape (row-get (lit url) pr)) "\" title=\"" (html-escape (row-get (lit title) pr)) "\">#"
      (Str8 str (row-get (lit number) pr)) "</a> "
      (html-escape (row-get (lit title) pr)) " "
      (%ci (row-get (lit ci) pr))
      (if (row-get (lit draft) pr) (%pill "draft") "")
      (if (row-get (lit conflict) pr) (%pill "conflict") "")
      "</li>")))

(def %prs
  (fn (_ prs)
    (if (null? prs) "<span class=\"quiet\">none</span>"
      (Str8 append "<ul class=\"prs\">" (Str8 join "" (List map %pr prs)) "</ul>"))))

; How far behind a pin is, in words.
(def behind-words
  (fn (_ n)
    (match
      ((null? n) "older than the last 40 releases")
      ((= n 0) "the latest release")
      ((= n 1) "1 release behind")
      (#t (Str8 str n " releases behind")))))

(def %library
  (fn (_ row)
    (Str8 append
      "<tr><td>" (%link (row-get (lit url) row) (row-get (lit repo) row))
      "<div class=\"quiet\">" (Str8 str (row-get (lit kind) row))
      (if (null? (row-get (lit requires) row)) ""
        (Str8 append ", on " (html-escape (Str8 join ", " (row-get (lit requires) row)))))
      "</div></td>"
      "<td>" (html-escape (if (null? (row-get (lit release) row)) "unreleased" (row-get (lit release) row))) "</td>"
      "<td>" (%ci (row-get (lit ci) row)) "</td>"
      "<td>" (%prs (row-get (lit prs) row)) "</td>"
      "<td class=\"quiet\">" (day (row-get (lit pushed) row)) "</td></tr>")))

; The libraries whose pin is PIN, as one section.
(def %group
  (fn (_ pin rows)
    (Str8 append
      "<section><h2>" (if (null? pin) "No (requires-release ...)" (html-escape pin))
      " <span class=\"quiet\">" (if (null? pin) "" (behind-words (row-get (lit behind) (first rows))))
      ", " (Str8 str (List length rows)) (if (= (List length rows) 1) " library" " libraries") "</span></h2>"
      "<div class=\"wrap\"><table><thead><tr><th>Library</th><th>Its release</th><th>Main</th>"
      "<th>Open pull requests</th><th>Last push</th></tr></thead><tbody>"
      (Str8 join "" (List map %library rows))
      "</tbody></table></div></section>")))

; ROWS grouped by pin, newest pin first; pins older than the releases
; known, then rows with no pin, last.
(def by-pin
  (fn (_ rows)
    (def rank (fn (_ r) ((fn (_ b) (if (null? b) (if (null? (row-get (lit pin) r)) 100000 99999) b)) (row-get (lit behind) r))))
    (let loop ((rs (List sort-by rank rows)) (groups ()))
      (match
        ((null? rs) (List reverse groups))
        ((if (pair? groups) (equal? (row-get (lit pin) (first rs)) (first (first groups))) #f)
          (loop (rest rs) (pair (pair (first (first groups)) (List append (rest (first groups)) (list (first rs)))) (rest groups))))
        (#t (loop (rest rs) (pair (pair (row-get (lit pin) (first rs)) (list (first rs))) groups)))))))

(def %count-prs
  (fn (_ rows test)
    (List sum (List map (fn (_ r) (List length (List filter test (row-get (lit prs) r)))) rows))))

(def STYLE
  (Str8 join "\n"
    (list
      ":root{--bg:#f6f7f4;--panel:#fff;--fg:#1c211d;--muted:#5d665f;--line:#d9ddd6;--accent:#2f5d50;"
      "--green:#2e7d4f;--green-bg:#e6f2ea;--red:#b3362d;--red-bg:#f8e4e2;--amber:#a86a12;--amber-bg:#f7eedd;--chip:#eceee9}"
      "@media (prefers-color-scheme: dark){:root{--bg:#141714;--panel:#1c201d;--fg:#e3e7e2;--muted:#9aa49c;--line:#303631;"
      "--accent:#7fb8a6;--green:#6cc28f;--green-bg:#1d3326;--red:#ef7d72;--red-bg:#3d201d;--amber:#e0a64a;--amber-bg:#3a2d16;--chip:#262b27}}"
      "body{margin:0;background:var(--bg);color:var(--fg);font:14px/1.45 system-ui,-apple-system,\"Segoe UI\",sans-serif}"
      "main{max-width:1200px;margin:0 auto;padding:20px 16px 48px}"
      "h1{font-size:22px;margin:0 0 4px}h2{font-size:15px;margin:28px 0 8px}"
      "a{color:var(--accent)}.quiet{color:var(--muted);font-weight:400}"
      ".head{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:12px 14px;margin-top:14px}"
      ".head dl{display:grid;grid-template-columns:max-content 1fr;gap:4px 14px;margin:0}.head dt{color:var(--muted)}.head dd{margin:0}"
      ".wrap{overflow-x:auto;border:1px solid var(--line);border-radius:8px;background:var(--panel)}"
      "table{border-collapse:collapse;width:100%;min-width:720px}"
      "th{text-align:left;font-size:12px;color:var(--muted);font-weight:500;padding:8px 12px;border-bottom:1px solid var(--line)}"
      "td{padding:8px 12px;border-bottom:1px solid var(--line);vertical-align:top}tr:last-child td{border-bottom:0}"
      ".prs{list-style:none;margin:0;padding:0}.prs li{margin:0 0 4px}"
      ".pill{display:inline-block;padding:0 7px;margin-left:4px;border-radius:999px;font-size:12px;background:var(--chip)}"
      ".pill.green{background:var(--green-bg);color:var(--green)}.pill.red{background:var(--red-bg);color:var(--red)}"
      ".pill.running,.pill.draft,.pill.cancelled{background:var(--amber-bg);color:var(--amber)}.pill.conflict{background:var(--red-bg);color:var(--red)}"
      "code{font-family:ui-monospace,Menlo,monospace;font-size:13px}")))

; The whole page for MODEL.
(def status-page
  (fn (_ model)
    (def plat (row-get (lit platform) model))
    (def libs (row-get (lit libraries) model))
    (def latest (List filter (fn (_ r) (equal? (row-get (lit behind) r) 0)) libs))
    (Str8 append
      "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\">"
      "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
      "<title>x status</title><style>" STYLE "</style></head><body><main>"
      "<h1>x status</h1><div class=\"quiet\">As GitHub answered at " (html-escape (row-get (lit date) model))
      ". Written by x-status, in x.</div>"
      "<div class=\"head\"><dl>"
      "<dt>Platform</dt><dd>" (%link (row-get (lit url) plat) (row-get (lit repo) plat)) " "
      (html-escape (row-get (lit release) plat)) "</dd>"
      "<dt>Engine on main</dt><dd>" (html-escape (row-get (lit engine) plat)) "</dd>"
      "<dt>Main</dt><dd>" (%ci (row-get (lit ci) plat)) "</dd>"
      "<dt>Libraries</dt><dd>" (Str8 str (List length libs)) ", " (Str8 str (List length latest))
      " on " (html-escape (row-get (lit release) plat)) "</dd>"
      "<dt>Open pull requests</dt><dd>" (Str8 str (%count-prs libs (fn (_ p) #t)))
      " across the libraries, " (Str8 str (%count-prs libs (fn (_ p) (eq? (row-get (lit ci) p) (lit red))))) " red, "
      (Str8 str (%count-prs libs (fn (_ p) (eq? (row-get (lit ci) p) (lit cancelled))))) " cancelled</dd>"
      "<dt>Platform pull requests</dt><dd>" (%prs (row-get (lit prs) plat)) "</dd>"
      "</dl></div>"
      (Str8 join "" (List map (fn (_ g) (%group (first g) (rest g))) (by-pin libs)))
      "</main></body></html>\n")))

(provide status/page status-page html-escape by-pin behind-words day)
