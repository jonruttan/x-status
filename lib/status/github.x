; # x-status -- the state of x-lang and the libraries built on it
;
; ## lib/status/github.x -- what GitHub says, in one query a page
;
; @description Asks GitHub's GraphQL API about every public repository of
;   one owner: its bundle.xon, latest release, the checks on its default
;   branch and its open pull requests; and about x-lang: its releases,
;   newest first, and the engine its main branch pins.
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
(module status/github)
(import x/net/http)
(import x/net/rest)
(import x/codec/json)
(import x/type/dict)
(import x/type/assoc)

(def GITHUB-GRAPHQL "https://api.github.com/graphql")

; Repositories come 50 a page: a page holds each one's open pull requests
; too, and GitHub limits what one query may ask for.
(def QUERY
  (Str8 join " "
    (list
      "query($owner: String!, $platform: String!, $cursor: String) {"
      "platform: repository(owner: $owner, name: $platform) {"
      "name url"
      "releases(first: 40, orderBy: {field: CREATED_AT, direction: DESC}) { nodes { tagName publishedAt } }"
      "enginePin: object(expression: \"HEAD:tools/engine/engine.pin.xon\") { ... on Blob { text } } }"
      "repositoryOwner(login: $owner) {"
      "repositories(first: 50, after: $cursor, privacy: PUBLIC, isArchived: false,"
      " orderBy: {field: NAME, direction: ASC}) {"
      "pageInfo { hasNextPage endCursor }"
      "nodes { name url pushedAt"
      " latestRelease { tagName publishedAt }"
      " manifest: object(expression: \"HEAD:bundle.xon\") { ... on Blob { text } }"
      " defaultBranchRef { target { ... on Commit { statusCheckRollup { state } } } }"
      " pullRequests(states: OPEN, first: 20, orderBy: {field: CREATED_AT, direction: ASC}) {"
      "  nodes { number title url isDraft mergeable"
      "   commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } } } } } } }")))

; One page of the query, after CURSOR (() for the first): the response
; alist, its body decoded.
(def github-page
  (fn (_ token owner platform cursor)
    (Rest post GITHUB-GRAPHQL
      (Dict from-plist
        (list "query" QUERY
              "variables" (Dict from-plist
                            (list "owner" owner "platform" platform
                                  "cursor" (if (null? cursor) (lit null) cursor)))))
      (list (Http bearer-auth token) (pair "User-Agent" "x-status")))))

; The decoded body of a page, or an error naming what GitHub said.
(def %page-data
  (fn (_ resp)
    (def status (rest (Assoc find (lit status) resp)))
    (def body (rest (Assoc find (lit body) resp)))
    (match
      ((not (= status 200)) (error (Str8 str "GitHub answered " status)))
      ((not (Dict dict? body)) (error "GitHub's answer is not JSON"))
      ((body has? "errors")
        (error (Str8 str "GitHub refused the query: " (Json emit (body get "errors")))))
      (#t (body get "data")))))

; The response's date header: when GitHub answered, as GitHub writes it.
(def %page-date
  (fn (_ resp)
    ((fn (_ h) (if (null? h) "" (rest h)))
     (Assoc find "date" (rest (Assoc find (lit headers) resp))))))

; Everything for OWNER, PLATFORM being x-lang's repository name: a Dict of
; "date" (when GitHub answered the first page), "platform" (the platform's
; part of the first page) and "repositories" (every page's repositories,
; in name order).
(def github-fetch
  (fn (_ token owner platform)
    (let loop ((cursor ()) (date ()) (plat ()) (repos ()))
      (def resp (github-page token owner platform cursor))
      (def data (%page-data resp))
      (def page ((data get "repositoryOwner") get "repositories"))
      (def all (List append repos (page get "nodes")))
      (def info (page get "pageInfo"))
      (def d (if (null? date) (%page-date resp) date))
      (def p (if (null? plat) (data get "platform") plat))
      (if (eq? (info get "hasNextPage") #t)
        (loop (info get "endCursor") d p all)
        (Dict from-plist (list "date" d "platform" p "repositories" all))))))

(provide status/github github-fetch github-page)
