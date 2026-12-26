;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Main entry point

(in-package #:sleevenotes)

;;; -------------------------------------------------------
;;; Start / Stop
;;; -------------------------------------------------------

(defun stop-site ()
  (when *app*
    (stop *app*)
    (setf *app* nil)))

(defun start-site (&key (port 6001) (server :hunchentoot) (address "127.0.0.1"))
  (stop-site)
  (reload-content)
  (setf *catalogue* (build-catalogue))
  (setup-routes)
  (let ((app (make-fluxion-app :port port :server server :request-log nil
                              :static-dir (merge-pathnames "static/" *root*)
                              :max-thread-count 64 :max-accept-count 96 :listen-backlog 96)))
    (add-middleware app (lambda (handler) (public-routes app handler)))
    (start app nil :debug nil :address address)
    (setf *app* app)))

(defvar *stopping* nil)
(defun main ()
  (sb-ext:disable-debugger)
  (setf *root* (uiop:getcwd))
  (dolist (signal (list sb-unix:sigint sb-unix:sigterm))
    (sb-sys:enable-interrupt signal
      (lambda (&rest args) (declare (ignore args)) (setf *stopping* t))))
  (unwind-protect
       (progn
         (start-site :port (parse-integer (or (uiop:getenv "PORT") "6001"))
                     :address (or (uiop:getenv "SLEEVENOTES_ADDRESS") "127.0.0.1"))
         (loop until *stopping* do (sleep .25)))
    (stop-site)))
