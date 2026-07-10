;;;; -*- encoding:utf-8 -*-
;;;; sleevenotes.cc — A music blog/review site built with Fluxion

(defsystem "sleevenotes"
  :name "sleevenotes"
  :version "0.1.0"
  :author "Glenn Thompson"
  :licence "MIT"
  :description "Music blog and review site for sleevenotes.cc"
  :depends-on ("fluxion"
               "fluxion/client"
               "3bmd"
               "3bmd-ext-tables"
               "cl-ppcre"
               "spinneret"
               "bordeaux-threads")
  :serial t
  :components
  ((:module "src"
    :serial t
    :components
    ((:file "package")
     (:file "content")
     (:file "layout")
     (:file "routes")
     (:file "main")))))
