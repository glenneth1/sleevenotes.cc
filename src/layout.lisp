;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Site layout, components, and page rendering

(in-package #:sleevenotes)

;;; -------------------------------------------------------
;;; Site configuration
;;; -------------------------------------------------------

(defparameter *site-title* "Sleevenotes"
  "Site title shown in the header.")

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
    ("Releases" . "/upcoming-releases")
    ("Musings" . "/musings"))
  "Navigation links shown on every page.")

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

(defun album-url (album)
  (format nil "/~A" (getf album :review/slug)))

(defun album-label (album)
  (format nil "SN ~3,'0D" (getf album :number)))

(defun album-date (album)
  (format-review-date (page-date (album-page album))))

(defun document (title active body)
  (let ((spinneret:*html-style* :tree))
    (render-page
     :title (format nil "~A | ~A" title *site-title*)
     :head-html (spinneret:with-html-string
                  (:link :rel "stylesheet" :href "/static/sleevenotes.css")
                  (:link :rel "icon" :href "/static/label.svg")
                  (:meta :name "theme-color" :content "#f5eedc")
                  (:meta :name "description" :content (format nil "~A. Independent music writing by ~A." title *site-author*)))
     :script-path "/static/catalogue.js"
     :body-html
     (spinneret:with-html-string
       (:a :class "skip" :href "#main" "Skip to the notes")
       (:div :class "wrap"
         (:header
           (:div :class "imprint"
             (:span "Independent music writing")
             (:span "Words by " *site-author*)
             (:span :class "stereo" "STEREO"))
           (:div :class "mast"
             (:a :class "name" :href "/" (:img :src "/static/label.svg" :width 52 :height 52 :alt "") *site-title*)
             (:nav :aria-label "Sections"
               (loop for (label . url) in *nav-links* do
                 (:a :href url :aria-current (when (equal url active) "page") label)))))
         (:main :id "main" (:raw body))
         (:footer
           (:a :href "/index" "About Sleevenotes")
           (:a :href "https://web.libera.chat/#paren.works" "#paren.works on Libera.Chat")
           (:a :href (format nil "mailto:~A" *site-email*) *site-email*)
           (:span (format nil "Copyright ~A ~A" (nth-value 5 (get-decoded-time)) *site-author*))))))))

(defun jacket (album)
  (spinneret:with-html-string
    (:div :class "jacket"
      (:img :class "wax" :src "/static/art/vinyl.webp" :width 960 :height 960 :alt "")
      (:img :class "cover" :src (sleeve-art album) :width 960 :height 960
        :alt (format nil "Sleevenotes illustration for ~A" (getf album :review/artist))))))

(defun track-row (album &key description)
  (spinneret:with-html-string
    (:li
      (:a :class "track" :href (album-url album)
        (:span :class "matrix" (album-label album))
        (:img :src (sleeve-art album :thumbnail t) :alt "" :width 88 :height 88 :loading "lazy")
        (:span :class "track-title"
          (:strong (getf album :review/artist))
          (:em (getf album :review/title))
          (when description (:span :class "summary" (getf album :review/blurb))))
        (:time (album-date album))
        (:span :class "arrow" :aria-hidden "true" (:raw "&#8599;"))))))

(defun home-page ()
  (let* ((records (album-list))
         (latest (first records)))
    (document
     *site-tagline* "/"
     (spinneret:with-html-string
       (when latest
         (:section :class "feature"
           (:a :class "art" :href (album-url latest) (:raw (jacket latest)))
           (:div :class "feature-copy"
             (:div :class "kicker" (:span "Latest review") (album-label latest))
             (:h1 (getf latest :review/artist))
             (:p :class "album-title" (getf latest :review/title))
             (:p :class "blurb" (getf latest :review/blurb))
             (:div :class "read"
               (:a :class "button" :href (album-url latest) "Read the review " (:span :aria-hidden "true" (:raw "&#8594;")))
               (:time (album-date latest))))))
       (:section :class "recent"
         (:div :class "rule" (:h2 "More from the collection")
           (:a :href "/albums" "All albums " (:raw "&#8594;")))
         (:ol :class "tracks"
           (loop for album in (rest records) repeat 4 do (:raw (track-row album)))))
       (:aside :class "essay"
         (:div :class "kicker" "From the inner sleeve")
         (:h2 (:a :href "/beyond-the-sleeve" "Beyond the Sleeve " (:raw "&#8599;")))
         (:p "What we lost when the music became invisible.")
         (:a :href "/musings" "Read more musings"))
       (:section :id "community"
         (:div :class "kicker" "Behind Sleevenotes")
         (:h2 "Join the conversation.")
         (:p "We build our software in the open. Come and talk to us about Common Lisp, Emacs, our projects, or something you're building yourself.")
         (:p (:strong "#paren.works on Libera.Chat") " / No installation required.")
         (:a :class "button" :href "https://web.libera.chat/#paren.works"
           "Join the conversation " (:span :aria-hidden "true" (:raw "&#8594;"))))))))

(defun albums-page (&optional year)
  (let* ((albums (album-list year))
         (title (if year (format nil "Albums through ~A" year) "Albums")))
    (document
     title "/albums"
     (spinneret:with-html-string
       (:section :class "catalogue"
         (:div :class "kicker" "Review catalogue")
         (:h1 title)
         (:div :class "controls"
           (:nav :aria-label "Catalogue by review date"
             (:a :href "/albums" :aria-current (unless year "page") "All")
             (loop for (cut) in (catalogue-cuts *catalogue*) do
               (:a :href (format nil "/albums/~A" cut) :aria-current (when (equal year cut) "page")
                 (format nil "Through ~A" cut))))
           (:label :id "filter" :hidden t "Find " (:input :type "search" :placeholder "Artist or album" :aria-label "Find an artist or album")))
         (:p :id "count" :role "status" (format nil "~D reviews, newest first" (length albums)))
         (:ol :class "tracks"
           (dolist (album albums) (:raw (track-row album :description t)))))))))

(defun section-url (slug)
  (or (cdr (find slug *nav-links* :test #'equal :key (lambda (link) (subseq (cdr link) 1))))
      (loop for section in '("favourites" "singles" "tours" "musings")
            for page = (get-page section)
            when (and page (or (search (format nil "(~A)" slug) (page-markdown-body page))
                               (search (format nil "(/~A)" slug) (page-markdown-body page))))
              return (concatenate 'string "/" section))))

(defun article-page (page)
  (let* ((slug (page-slug page))
         (albums (album-list))
         (index (position slug albums :key (lambda (a) (getf a :review/slug)) :test #'equal))
         (album (when index (nth index albums)))
         (section (if album "/albums" (section-url slug)))
         (title (or (cl-ppcre:register-groups-bind (heading) ("(?m)^# (.+)$" (page-markdown-body page)) heading)
                    (page-title page))))
    (document
     (if album (format nil "~A / ~A" (getf album :review/artist) (getf album :review/title)) title)
     section
     (spinneret:with-html-string
       (:article :class (if album "liner" "insert")
         (when album
           (:aside :class "sleeve"
             (:raw (jacket album))
             (:div :class "sleeve-caption" (album-label album) " / Sleevenotes series")
             (:a :href "/albums" (:raw "&#8592; ") "All album reviews")))
         (:div :class "prose"
           (:div :class "byline"
             (:span (page-author page))
             (when (format-review-date (page-date page))
               (:time (format-review-date (page-date page)))))
           (:raw (page-html-body page))
           (when album
             (:nav :class "neighbours" :aria-label "Other reviews"
               (when (plusp index)
                 (let ((newer (nth (1- index) albums)))
                   (:a :href (album-url newer) (:raw "&#8592; ") (getf newer :review/artist))))
               (when (nth (1+ index) albums)
                 (let ((older (nth (1+ index) albums)))
                   (:a :href (album-url older) (getf older :review/artist) (:raw " &#8594;"))))))))))))
