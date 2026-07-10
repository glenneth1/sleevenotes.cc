;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Binary build script
;;;;
;;;; Build a standalone executable with:
;;;;   sbcl --load build.lisp
;;;;
;;;; This produces a binary called "sleevenotes" in the project root.

(require :asdf)

;; Load the system
(ql:quickload :sleevenotes)

;; Build the executable
(sb-ext:save-lisp-and-die
 "sleevenotes"
 :executable t
 :toplevel (lambda ()
             (sleevenotes:start-site :port 6001 :server :hunchentoot)
             ;; Keep the process alive
             (bt:join-thread (find-if (lambda (th)
                                        (search "hunchentoot" (bt:thread-name th)))
                                      (bt:all-threads))))
 :compression t)
