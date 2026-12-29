; # x-status -- the state of x-lang and the libraries built on it
;
; ## lib/status/github.x -- what GitHub says, in one query a page
;
; @description Asks GitHub's GraphQL API about every public repository of
;   one owner: its bundle.xon, latest release, the checks on its default
;   branch and its open pull requests; and about x-lang: its releases,
;   newest first, and the engine its main branch pins.  Then, for each
;   commit whose checks failed, each check's conclusion and whether it
;   ran a step.
; @author Jon Ruttan
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
(module status/github)
(import x/net/http)
(import x/net/rest)
(import x/codec/json)
(import x/type/dict)
(import x/type/assoc)
(import status/model dig)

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
      " defaultBranchRef { target { ... on Commit { id statusCheckRollup { state } } } }"
      " pullRequests(states: OPEN, first: 20, orderBy: {field: CREATED_AT, direction: ASC}) {"
      "  nodes { number title url isDraft mergeable"
      "   commits(last: 1) { nodes { commit { id statusCheckRollup { state } } } } } } } } } }")))

; The checks of the commits whose node ids are $ids: each check run's
; conclusion and how many steps it ran, each commit status's state.
(def CHECKS-QUERY
  (Str8 join " "
    (list
      "query($ids: [ID!]!) {"
      "nodes(ids: $ids) { ... on Commit { id statusCheckRollup { contexts(first: 50) { nodes {"
      " ... on CheckRun { name conclusion steps(first: 1) { totalCount } }"
      " ... on StatusContext { context state } } } } } } }")))

; GitHub gives up on a query that asks for the checks of many commits, so
; they are asked for this many commits at a time.
(def CHECKS-BATCH 5)

; QUERY asked with VARIABLES, a Dict: the response alist, its body decoded.
(def %ask
  (fn (_ token query variables)
    (Rest post GITHUB-GRAPHQL
      (Dict from-plist (list "query" query "variables" variables))
      (list (Http bearer-auth token) (pair "User-Agent" "x-status")))))

; One page of the query, after CURSOR (() for the first): the response
; alist, its body decoded.
(def github-page
  (fn (_ token owner platform cursor)
    (%ask token QUERY
      (Dict from-plist
        (list "owner" owner "platform" platform
              "cursor" (if (null? cursor) (lit null) cursor))))))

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

; The node ids of the commits in REPOS whose checks failed: each default
; branch's head and each open pull request's last commit.
(def failed-commits
  (fn (_ repos)
    (def failed
      (fn (_ commit)
        ((fn (_ state id)
           (if (if (str? state) (str? id) #f)
             (if (if (str=? state "FAILURE") #t (str=? state "ERROR")) (list id) ())
             ()))
         (dig commit (list "statusCheckRollup" "state")) (dig commit (list "id")))))
    (List flat-map
      (fn (_ repo)
        (List append
          (failed (dig repo (list "defaultBranchRef" "target")))
          (List flat-map
            (fn (_ pr)
              ((fn (_ commits) (if (pair? commits) (failed (dig (first commits) (list "commit"))) ()))
               (dig pr (list "commits" "nodes"))))
            (dig repo (list "pullRequests" "nodes")))))
      repos)))

; The checks of the commits IDS names: a Dict from each id to the list of
; its checks, as GitHub answers them.
(def github-checks
  (fn (_ token ids)
    (let loop ((ids ids) (checks (Dict from-plist ())))
      (if (null? ids) checks
        (do
          (def data (%page-data (%ask token CHECKS-QUERY
                                  (Dict from-plist (list "ids" (List take CHECKS-BATCH ids))))))
          (List for-each
            (fn (_ commit)
              ((fn (_ id) (if (str? id) (checks set! id (dig commit (list "statusCheckRollup" "contexts" "nodes")))))
               (dig commit (list "id"))))
            (dig data (list "nodes")))
          (loop (List drop CHECKS-BATCH ids) checks))))))

; Everything for OWNER, PLATFORM being x-lang's repository name: a Dict of
; "date" (when GitHub answered the first page), "platform" (the platform's
; part of the first page), "repositories" (every page's repositories, in
; name order) and "checks" (github-checks of the commits whose checks
; failed).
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
        (Dict from-plist (list "date" d "platform" p "repositories" all
                               "checks" (github-checks token (failed-commits all))))))))

(provide status/github github-fetch github-page github-checks failed-commits)
