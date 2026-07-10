;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Site layout, components, and page rendering

(in-package #:sleevenotes)

;;; -------------------------------------------------------
;;; Site configuration
;;; -------------------------------------------------------

(defparameter *site-title* "Sleevenotes"
  "Site title shown in the header.")

(defparameter *site-domain* "sleevenotes.cc"
  "Site domain name.")

(defparameter *site-author* "Glenn Thompson"
  "Default author name.")

(defparameter *site-email* "glenn@sleevenotes.cc"
  "Contact email.")

(defparameter *site-tagline* "New music releases, reviews & sleeve notes"
  "Site tagline shown under the title.")

;;; -------------------------------------------------------
;;; Navigation
;;; -------------------------------------------------------

(defparameter *nav-links*
  '(("Home" . "/")
    ("Favourites" . "/favourites")
    ("Albums" . "/albums")
    ("Singles" . "/singles")
    ("Tours" . "/tours")
    ("Upcoming" . "/upcoming-releases")
    ("Musings" . "/musings"))
  "Navigation links shown on every page.")

(defun slug-from-nav-url (url)
  "Extract slug from nav URL like /favourites -> favourites, / -> index."
  (let ((clean (string-trim '(#\/) url)))
    (if (string= clean "")
        "index"
        clean)))

;;; -------------------------------------------------------
;;; CSS (inlined to prevent FOUC)
;;; -------------------------------------------------------

(defun css-file-path ()
  "Return the filesystem path to the CSS file."
  (asdf:system-relative-pathname "sleevenotes" "static/sleevenotes.css"))

(defvar *cached-css* nil
  "Cached CSS string, loaded once.")

(defun load-css ()
  "Return the CSS string, loading from file if not cached."
  (or *cached-css*
      (setf *cached-css*
            (if (probe-file (css-file-path))
                (uiop:read-file-string (css-file-path))
                ""))))

(defun favicon-link ()
  "Return the favicon link HTML."
  "<link rel=\"icon\" type=\"image/x-icon\" href=\"/static/favicon.ico\">")

;;; -------------------------------------------------------
;;; Internal link rewriting — convert <a href> to Fluxion actions
;;; -------------------------------------------------------

;;; -------------------------------------------------------
;;; Dynamic album review list
;;; -------------------------------------------------------

(defun parse-album-links (markdown-body)
  "Parse the albums markdown body and return a list of (slug description) pairs.
Each link is expected to be in the format [Title](slug) - description."
  (let ((results nil))
    (cl-ppcre:do-register-groups (slug desc)
        ("\\]\\(([^)]+)\\)\\s*-\\s*(.+)" markdown-body)
      (push (cons slug (string-trim '(#\Space #\Return #\Tab) desc)) results))
    (nreverse results)))

(defun format-review-date (date-str)
  "Format a date string like '2026-07-10 18:15' as '10 JUL 2026'."
  (let ((parts (uiop:split-string date-str :separator " ")))
    (when parts
      (let ((date-parts (uiop:split-string (first parts) :separator "-")))
        (when (>= (length date-parts) 3)
          (let ((year (first date-parts))
                (month (second date-parts))
                (day (third date-parts)))
            (let ((month-names #("JAN" "FEB" "MAR" "APR" "MAY" "JUN"
                                 "JUL" "AUG" "SEP" "OCT" "NOV" "DEC")))
              (let ((mon-idx (parse-integer month :junk-allowed t)))
                (when (and mon-idx (>= mon-idx 1) (<= mon-idx 12))
                  (format nil "~A ~A ~A"
                          (if (= (length day) 1) (format nil "0~A" day) day)
                          (aref month-names (1- mon-idx))
                          year))))))))))

(defun generate-albums-list-html ()
  "Generate HTML for the albums page with review dates, sorted newest first.
Reads the albums.md page to get the list of review slugs and descriptions,
then looks up each review's date from the page registry."
  (let* ((albums-page (get-page "albums"))
         (links (when albums-page (parse-album-links (page-markdown-body albums-page))))
         (entries nil))
    (dolist (link links)
      (let* ((slug (car link))
             (desc (cdr link))
             (review-page (get-page slug))
             (date (when review-page (page-date review-page)))
             (title (when review-page (page-title review-page))))
        (push (list slug title desc date) entries)))
    (setf entries (sort entries
                        (lambda (a b)
                          (let ((da (third (assoc "date" (list (list "date" (fourth a))) :test #'string-equal)))
                                (db (third (assoc "date" (list (list "date" (fourth b))) :test #'string-equal))))
                            (declare (ignore da db))
                            (string> (or (fourth a) "") (or (fourth b) ""))))))
    (spinneret:with-html-string
      (:h2 :class "card-heading" "Albums I've Been Listening To")
      (dolist (entry entries)
        (let ((slug (first entry))
              (title (second entry))
              (desc (third entry))
              (date (fourth entry)))
          (:p :class "review-item"
              (when date
                (:span :class "review-date" (or (format-review-date date) date)))
              (:a :href (format nil "/~A" slug)
                  :data-on-click "/action/app-shell/navigate"
                  :data-param-slug slug
                  (or title slug))
              (when desc
                (:span :class "review-desc" (format nil " - ~A" desc)))))))))

(defun fluxionize-links (html)
  "Convert internal <a href> links to use data-on-click for SSE navigation.
External links (http://, https://, mailto:, etc.) are left unchanged.
Handles both absolute (/slug) and relative (slug) internal links."
  (labels ((rewrite (href)
             (let ((slug (string-trim '(#\/) href)))
               (when (string= slug "") (setf slug "index"))
               (format nil "<a href=\"/~A\" data-on-click=\"/action/app-shell/navigate\" data-param-slug=\"~A\""
                       slug slug))))
    (cl-ppcre:regex-replace-all
     "<a\\s+href=\"([^\"#:]+)\""
     html
     (lambda (match href)
       (declare (ignore match))
       (rewrite href))
     :simple-calls t)))

;;; -------------------------------------------------------
;;; Fluxion components
;;; -------------------------------------------------------

;;; The app-shell is the persistent top-level component.
;;; It holds the left rail (brand + nav), the content area,
;;; and the right rail (contact + author).  When the user
;;; clicks a nav link, the navigate action swaps the content
;;; component via SSE — no full page reload, no flash.

(defcomponent app-shell
  :id "app-shell"
  :slots ((current-page :initform "index" :accessor shell-current-page)
          (previous-page :initform nil :accessor shell-previous-page)
          (content :initform nil :accessor shell-content))
  :render
  (spinneret:with-html-string
    (:div :id (component-id self) :class "sleevenotes-shell"
      ;; Left rail — brand & navigation
      (:aside :class "left-rail"
        (:div :class "brand"
          (:h1 :class "brand-title" *site-title*)
          (:p :class "brand-tagline" *site-tagline*))
        (:nav :class "nav-list"
          (loop for (label . url) in *nav-links*
                for slug = (slug-from-nav-url url)
                for active = (string= (shell-current-page self) slug)
                do
                (:a :href url
                    :class (if active "nav-link active" "nav-link")
                    :data-on-click "/action/app-shell/navigate"
                    :data-param-slug slug
                    label))))
      ;; Main content area — back button + rendered content child component
      (:main :class "content-area"
        (when (and (shell-previous-page self)
                   (not (string= (shell-previous-page self) (shell-current-page self))))
          (:div :class "back-bar"
            (:a :href (format nil "/~A" (shell-previous-page self))
                :class "back-link"
                :data-on-click "/action/app-shell/navigate"
                :data-param-slug (shell-previous-page self)
                "← Back")))
        (when (shell-content self)
          (:raw (render (shell-content self)))))
      ;; Right rail — contact & author
      (:aside :class "right-rail"
        (:div :class "contact-card"
          (:h3 :class "card-title" "Contact")
          (:a :href (format nil "mailto:~A" *site-email*)
              :class "contact-email" *site-email*))
        (:div :class "author-card"
          (:h3 :class "card-title" "Author")
          (:p :class "author-name" *site-author*))
        (:div :class "copyright"
          (:p (format nil "© ~A ~A"
                      (nth-value 5 (get-decoded-time))
                      *site-author*)))))))

;;; The content-page component renders a single markdown page
;;; inside a content card.

(defcomponent content-page
  :id "content-page"
  :slots ((page-slug :initform "index" :accessor content-page-slug)
          (page-title :initform "" :accessor content-page-title)
          (page-author :initform "" :accessor content-page-author)
          (page-date :initform "" :accessor content-page-date)
          (page-html :initform "" :accessor content-page-html))
  :render
  (spinneret:with-html-string
    (:div :id (component-id self)
      (:article :class "content-card"
        (:header :class "card-header"
          (:h2 :class "card-heading" (content-page-title self))
          (when (plusp (length (content-page-date self)))
            (:p :class "card-meta"
                (format nil "~A by ~A"
                        (content-page-date self)
                        (content-page-author self)))))
        (:div :class "card-body"
          (:raw (fluxionize-links (content-page-html self))))))))

;;; A not-found component for 404 pages.

(defcomponent not-found-page
  :id "not-found-page"
  :render
  (spinneret:with-html-string
    (:div :id (component-id self)
      (:article :class "content-card"
        (:div :class "card-body"
          (:h2 "404 — Page Not Found")
          (:a :href "/"
              :class "back-link"
              :data-on-click "/action/app-shell/navigate"
              :data-param-slug "index"
              "← Back to Home"))))))

;;; -------------------------------------------------------
;;; Component factory helpers
;;; -------------------------------------------------------

(defun make-content-page-for-slug (slug)
  "Create a content-page component populated from the page with SLUG.
Returns a not-found-page if the slug doesn't exist.
For the 'albums' page, dynamically generates a sorted review list with dates."
  (let ((page (get-page slug)))
    (if page
        (let ((cp (make-instance 'content-page)))
          (setf (content-page-slug cp) slug
                (content-page-title cp) (page-title page)
                (content-page-author cp) (page-author page)
                (content-page-date cp) (page-date page)
                (content-page-html cp)
                (if (string= slug "albums")
                    (generate-albums-list-html)
                    (page-html-body page)))
          cp)
        (make-instance 'not-found-page))))

(defun setup-shell (session slug)
  "Configure the app-shell for the given SLUG and return the session.
Creates a content-page component, wires it into the shell."
  (let* ((shell (session-component session "app-shell"))
         (content (make-content-page-for-slug slug)))
    ;; Remove old child
    (when (shell-content shell)
      (remove-child shell (shell-content shell)))
    ;; Set page and wire new content
    (setf (shell-current-page shell) slug)
    (setf (shell-content shell) content)
    (add-child shell content)
    session))

;;; -------------------------------------------------------
;;; Actions — SSE-driven navigation (no page reload)
;;; -------------------------------------------------------

(defaction app-shell :navigate (c params)
  (let* ((slug (or (cdr (assoc "slug" params :test #'string-equal)) "index"))
         (session (component-session c)))
    (when session
      (let ((new-content (make-content-page-for-slug slug)))
        ;; Save previous page for back button
        (setf (shell-previous-page c) (shell-current-page c))
        ;; Remove old child
        (when (shell-content c)
          (remove-child c (shell-content c)))
        ;; Wire new content
        (setf (shell-current-page c) slug)
        (setf (shell-content c) new-content)
        (add-child c new-content))))
  nil)

;;; -------------------------------------------------------
;;; Page rendering — initial HTML load
;;; -------------------------------------------------------

(defun render-app-page (session)
  "Render a full HTML page using the app-shell component.
Used for the initial page load; subsequent navigation happens
via SSE patches (no reload, no flash)."
  (let ((shell (session-component session "app-shell")))
    (render-page
     :title (format nil "~A — ~A" *site-title* (shell-current-page shell))
     :csrf-token (session-csrf-token session)
     :head-html (concatenate 'string
                  (format nil "<style>~A</style>" (load-css))
                  (favicon-link))
     :body-html (render shell))))

(defun render-not-found-page (session)
  "Render a 404 page using the app-shell with a not-found content component."
  (let* ((shell (session-component session "app-shell"))
         (nf (make-instance 'not-found-page)))
    (when (shell-content shell)
      (remove-child shell (shell-content shell)))
    (setf (shell-current-page shell) "not-found")
    (setf (shell-content shell) nf)
    (add-child shell nf)
    (render-page
     :title (format nil "Not Found — ~A" *site-title*)
     :csrf-token (session-csrf-token session)
     :head-html (concatenate 'string
                  (format nil "<style>~A</style>" (load-css))
                  (favicon-link))
     :body-html (render shell))))
