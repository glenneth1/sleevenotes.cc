(in-package #:sleevenotes)

;; The album index supplies the artist and title even when an older post's
;; frontmatter only names one of them. No database files to publish or sync.
(defstruct catalogue basis cuts)
(defvar *catalogue* nil)

(defun index-entries (page)
  (let (entries)
    (cl-ppcre:do-register-groups (artist title slug blurb)
        ("(?m)^\\[([^\\n]+?) - ([^\\n]+?)\\]\\(/?([a-zA-Z0-9_-]+)\\)[ \\t]*(?:-[ \\t]*)?([^\\n]*)"
         (page-markdown-body page))
      (let ((review (or (get-page slug) (error "Missing album review: ~A" slug))))
        (push (list (page-date review) slug artist title blurb) entries)))
    ;; Entries are pushed in reverse file order. Newest-first traversal
    ;; reverses them again, preserving editorial order for equal dates.
    (stable-sort entries #'string< :key #'first)))

(defun build-catalogue ()
  (let* ((schema (kairos:defschema
                   (:review/slug :db.type/string)
                   (:review/artist :db.type/string)
                   (:review/title :db.type/string)
                   (:review/blurb :db.type/string)))
         (writer (tx:make-transactor :schema schema))
         (cuts nil))
    (loop for (date slug artist title blurb) in (index-entries (get-page "albums"))
          for number from 1
          for year = (subseq date 0 4)
          for basis = (tx:transact writer
                                   (list (kairos:make-datom number :review/slug slug)
                                         (kairos:make-datom number :review/artist artist)
                                         (kairos:make-datom number :review/title title)
                                         (kairos:make-datom number :review/blurb blurb)))
          do (if (equal year (caar cuts))
                 (setf (cdar cuts) (tx:basis-tx-id basis))
                 (push (cons year (tx:basis-tx-id basis)) cuts)))
    (make-catalogue :basis (tx:transactor-db writer) :cuts cuts)))

(defun album-list (&optional year)
  "Return the reviews published by the end of YEAR, newest first."
  (let* ((basis (catalogue-basis *catalogue*))
         (cut (assoc year (catalogue-cuts *catalogue*) :test #'equal))
         (view (if cut (tx:db-as-of basis (cdr cut)) basis))
         (ids (mapcar #'kairos/datom:datom-e (tx:view-lookup-attribute view :review/slug))))
    (loop for id in (sort ids #'>)
          collect (list* :number id (tx:view-pull view id)))))

(defun album-page (album)
  (get-page (getf album :review/slug)))

(defun sleeve-art (album &key thumbnail)
  (let ((file (format nil "static/art/~A~A.webp" (getf album :review/slug)
                      (if thumbnail "-small" ""))))
    (if (probe-file (merge-pathnames file *root*))
        (concatenate 'string "/" file)
        "/static/label.svg")))
