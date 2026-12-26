;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Binary build script
;;;;
;;;; Build a standalone executable with:
;;;;   sbcl --load build.lisp
;;;;
;;;; This produces a binary called "sleevenotes" in the project root.

(require :asdf)

(let ((root (uiop:getcwd)))
  (dolist (name '("Fluxion" "kairos"))
    (let ((dir (truename (or (uiop:getenv (format nil "~:@(~A~)_ROOT" name))
                             (format nil "../~A/" name)))))
      (push dir asdf:*central-registry*)
      (assert (equal dir (truename (asdf:system-source-directory (string-downcase name)))))))
  (asdf:load-asd (merge-pathnames "sleevenotes.asd" root)))
(if (find-package :quicklisp)
    (uiop:symbol-call :quicklisp :quickload :sleevenotes :silent t)
    (asdf:load-system :sleevenotes))

;; Build the executable
(sb-ext:save-lisp-and-die
 (or (uiop:getenv "SLEEVENOTES_BUILD") "sleevenotes")
 :executable t
 :toplevel #'sleevenotes::main
 :compression t)
