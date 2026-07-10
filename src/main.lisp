;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Main entry point

(in-package #:sleevenotes)

;;; -------------------------------------------------------
;;; Start / Stop
;;; -------------------------------------------------------

(defun start-site (&key (port 6001) (server :hunchentoot))
  "Start the sleevenotes.cc site server.
PORT defaults to 6001.
SERVER defaults to :hunchentoot (use :woo if libev is available)."
  (when *app*
    (stop *app*))

  ;; Load content from disk
  (reload-content)

  ;; Refresh cached CSS
  (setf *cached-css* nil)
  (load-css)

  ;; Create the Fluxion app
  (setf *app* (make-fluxion-app
               :port port
               :static-dir (asdf:system-relative-pathname "sleevenotes" "static/")
               :server server
               :request-log t))

  ;; Build the Fluxion client runtime JS and copy it to our static dir
  (handler-case
      (progn
        (fluxion.client:build-client)
        (let ((src (merge-pathnames "fluxion.js"
                     (asdf:system-relative-pathname "fluxion" "static/")))
              (dst (merge-pathnames "fluxion.js"
                     (asdf:system-relative-pathname "sleevenotes" "static/"))))
          (uiop:copy-file src dst)
          (format t "Fluxion: client runtime copied to ~A~%" dst)))
    (error (e)
      (format t "Warning: could not build Fluxion client JS: ~A~%" e)))

  ;; Register per-session component factories
  (register-component-factory *app* "app-shell"
    (lambda () (make-instance 'app-shell)))

  ;; Start the server with the router (debug nil to prevent debugger killing process)
  (start *app* (router-handler *router*) :port port :debug nil :address "0.0.0.0")

  (format t "~%Sleevenotes.cc running at http://localhost:~D~%" port)
  *app*)

(defun stop-site ()
  "Stop the sleevenotes.cc site server."
  (when *app*
    (stop *app*)
    (setf *app* nil)
    (format t "Sleevenotes.cc stopped.~%")))
