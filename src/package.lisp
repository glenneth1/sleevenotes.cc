;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — Package definition

(defpackage #:sleevenotes
  (:use #:cl #:fluxion)
  (:local-nicknames (#:tx #:kairos/transactor))
  (:export #:start-site
           #:stop-site))
