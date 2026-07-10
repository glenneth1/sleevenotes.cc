;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Content loading and markdown parsing

(in-package #:sleevenotes)

;;; -------------------------------------------------------
;;; Page/post data structures
;;; -------------------------------------------------------

(defstruct page
  "A content page loaded from a markdown file."
  slug              ; string — URL slug (e.g. "favourites")
  title             ; string — from frontmatter
  author            ; string — from frontmatter
  date              ; string — from frontmatter (raw)
  tags              ; list of strings — from frontmatter
  markdown-body     ; string — raw markdown content (after frontmatter)
  html-body         ; string — rendered HTML (cached on first access)
  filepath)         ; pathname — source file

;;; -------------------------------------------------------
;;; Frontmatter parsing
;;; -------------------------------------------------------

(defun split-frontmatter (content)
  "Split CONTENT into (values frontmatter-string body-string).
Supports two formats:
  1. YAML-style: ---\nkey: val\n---\nbody
  2. Haunt-style: key: val\n---\nbody (frontmatter before first ---)
Also handles optional leading ---."
  (let* ((lines (uiop:split-string content :separator (string #\Newline)))
         (start-idx 0)
         (dash-line-idx nil))
    ;; Skip optional leading --- line
    (when (and lines (string= (string-trim '(#\Space #\Return #\Tab) (first lines)) "---"))
      (setf start-idx 1))
    ;; Find the first line that is exactly "---" (the delimiter)
    (loop for i from start-idx below (length lines)
          for line = (string-trim '(#\Space #\Return #\Tab) (nth i lines))
          when (string= line "---")
            do (setf dash-line-idx i) (loop-finish))
    (if dash-line-idx
        (values (with-output-to-string (s)
                  (loop for i from start-idx below dash-line-idx
                        do (write-line (nth i lines) s)))
                (string-trim '(#\Space #\Newline #\Return #\Tab)
                             (with-output-to-string (s)
                               (loop for i from (1+ dash-line-idx) below (length lines)
                                     do (write-line (nth i lines) s)))))
        (values "" (string-trim '(#\Space #\Newline #\Return #\Tab) content)))))

(defun parse-frontmatter (fm-string)
  "Parse YAML-like frontmatter into an alist.
Handles: title, author, date, tags (comma-separated)."
  (let ((result nil)
        (lines (uiop:split-string fm-string :separator (string #\Newline))))
    (dolist (line lines)
      (let ((trimmed (string-trim '(#\Space #\Tab) line)))
        (when (and (plusp (length trimmed))
                   (find #\: trimmed))
          (let* ((colon-pos (position #\: trimmed))
                 (key (string-trim '(#\Space) (subseq trimmed 0 colon-pos)))
                 (val (string-trim '(#\Space #\") (subseq trimmed (1+ colon-pos)))))
            (cond
              ((string-equal key "tags")
               (let ((tags (mapcar (lambda (s) (string-trim '(#\Space) s))
                                   (uiop:split-string val :separator ","))))
                 (push (cons :tags tags) result)))
              (t
               (push (cons (intern (string-upcase key) :keyword) val) result)))))))
    (nreverse result)))

;;; -------------------------------------------------------
;;; Markdown to HTML
;;; -------------------------------------------------------

(defun render-markdown (md-string)
  "Convert markdown string to HTML string using 3bmd."
  (with-output-to-string (s)
    (3bmd:parse-string-and-print-to-stream md-string s)))

;;; -------------------------------------------------------
;;; File loading
;;; -------------------------------------------------------

(defun slug-from-filename (pathname)
  "Extract slug from filename, e.g. /path/to/favourites.md -> favourites."
  (pathname-name pathname))

(defun content-dir ()
  "Return the content directory path."
  (asdf:system-relative-pathname "sleevenotes" "content/"))

(defun load-page (filepath)
  "Load a single markdown file into a PAGE struct."
  (let* ((content (uiop:read-file-string filepath))
         (slug (slug-from-filename filepath))
         (fm-raw (multiple-value-bind (fm body) (split-frontmatter content)
                   (declare (ignore body))
                   fm))
         (body (multiple-value-bind (fm body) (split-frontmatter content)
                 (declare (ignore fm))
                 body))
         (fm (parse-frontmatter fm-raw)))
    (make-page :slug slug
               :title (or (cdr (assoc :title fm)) slug)
               :author (or (cdr (assoc :author fm)) "Glenn Thompson")
               :date (or (cdr (assoc :date fm)) "")
               :tags (or (cdr (assoc :tags fm)) nil)
               :markdown-body body
               :html-body (render-markdown body)
               :filepath filepath)))

(defun load-all-pages ()
  "Load all markdown files from the content directory.
Returns a hash table keyed by slug."
  (let ((pages (make-hash-table :test 'equal))
        (dir (content-dir)))
    (when (probe-file dir)
      (dolist (file (directory (merge-pathnames "*.md" dir)))
        (let ((page (load-page file)))
          (setf (gethash (page-slug page) pages) page))))
    pages))

(defun get-page (slug &optional (pages *pages*))
  "Look up a page by slug."
  (gethash slug pages))

(defun all-page-slugs (&optional (pages *pages*))
  "Return a list of all page slugs."
  (let (slugs)
    (maphash (lambda (k v) (declare (ignore v)) (push k slugs)) pages)
    (nreverse slugs)))

;;; -------------------------------------------------------
;;; Global page registry
;;; -------------------------------------------------------

(defvar *pages* (make-hash-table :test 'equal)
  "Hash table of all loaded pages, keyed by slug.")

(defun reload-content ()
  "Reload all pages from disk."
  (setf *pages* (load-all-pages))
  (format t "Loaded ~D pages from content/~%" (hash-table-count *pages*)))
