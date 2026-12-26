;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — URL routes

(in-package #:sleevenotes)

;;; -------------------------------------------------------
;;; Router
;;; -------------------------------------------------------

(defvar *router* nil
  "The site router.")

(defvar *app* nil
  "The Fluxion application instance.")

(defun respond (status html)
  (list status '(:content-type "text/html; charset=utf-8"
                 :content-security-policy "default-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'"
                 :referrer-policy "no-referrer")
        (list html)))

(defun missing (app session env)
  (declare (ignore app session env))
  (respond 404 (document "Not found" nil
                         (spinneret:with-html-string
                           (:section :class "prose"
                             (:h1 "Record not found")
                             (:a :href "/albums" "Browse all albums"))))))

(defun setup-routes ()
  (setf *router* (make-router :not-found-handler #'missing))
  (defroute *router* :get "/" (app session env &key params)
    (declare (ignore app session env params))
    (respond 200 (home-page)))
  (defroute *router* :get "/albums/:year" (app session env &key params)
    (let ((year (cdr (assoc :year params))))
      (if (assoc year (catalogue-cuts *catalogue*) :test #'equal)
          (respond 200 (albums-page year))
          (missing app session env))))
  (defroute *router* :get "/:slug" (app session env &key params)
    (let* ((slug (cdr (assoc :slug params)))
           (page (get-page slug)))
      (cond ((equal slug "albums") (respond 200 (albums-page)))
            (page (respond 200 (article-page page)))
            (t (missing app session env))))))

(defun public-routes (app handler)
  ;; All readers can share a catalogue. Dispatch GETs before allocating a
  ;; Fluxion session so tabs, deep links and browser history stay independent.
  (lambda (env)
    (let ((path (getf env :path-info))
          (method (getf env :request-method))
          (spinneret:*html-style* :tree))
      (cond ((not (member method '(:get :head)))
             '(405 (:content-type "text/plain" :allow "GET, HEAD") ("Read only")))
            ((equal path "/favicon.ico")
             '(302 (:location "/static/label.svg") nil))
            ((eql 0 (search "/static/" path)) (funcall handler env))
            (t (dispatch-route *router* app nil (list* :request-method :get env)))))))
