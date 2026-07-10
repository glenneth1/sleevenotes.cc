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

;;; -------------------------------------------------------
;;; 404 handler
;;; -------------------------------------------------------

(defun not-found-handler (app session env)
  "Default 404 handler — renders the not-found page."
  (declare (ignore app env))
  (handler-case
      (list 404
            '(:content-type "text/html")
            (list (render-not-found-page session)))
    (error (e)
      (format t "Error rendering 404: ~A~%" e)
      (list 404 '(:content-type "text/html")
            (list "<html><body><h2>404 Not Found</h2></body></html>")))))

;;; -------------------------------------------------------
;;; Route setup
;;; -------------------------------------------------------

(defun setup-routes ()
  "Create the router and register all routes."
  (setf *router* (make-router :not-found-handler #'not-found-handler))

  ;; Home page
  (add-route *router* :get "/"
    (lambda (app session env &key params)
      (declare (ignore app env params))
      (handler-case
          (progn
            (setup-shell session "index")
            (list 200
                  '(:content-type "text/html")
                  (list (render-app-page session))))
        (error (e)
          (format t "Error serving index: ~A~%" e)
          (list 500 '(:content-type "text/html")
                (list "<html><body><h2>Server Error</h2></body></html>"))))))

  ;; Any single-segment path — try to serve a content page by slug
  (add-route *router* :get "/:slug"
    (lambda (app session env &key params)
      (declare (ignore app env))
      (handler-case
          (let ((slug (cdr (assoc :slug params))))
            (if (get-page slug)
                (progn
                  (setup-shell session slug)
                  (list 200
                        '(:content-type "text/html")
                        (list (render-app-page session))))
                ;; Page not found — let the 404 handler deal with it
                (list 404
                      '(:content-type "text/html")
                      (list (render-not-found-page session)))))
        (error (e)
          (format t "Error serving page ~S: ~A~%" (cdr (assoc :slug params)) e)
          (list 500 '(:content-type "text/html")
                (list "<html><body><h2>Server Error</h2></body></html>"))))))

  *router*)

;;; Evaluate at load time
(eval-when (:load-toplevel :execute)
  (setup-routes))
