;;; tests/test-niori-measurements.el --- C.5 regression -*-
;;; lexical-binding: t; -*-
(require 'ert)
(require 'niori-test-helper)
(require 'niori-measurements)
(ert-deftest niori-measurements-crud-and-latest ()
  "Measurements store rows and the dashboard shows latest per kind."
  (niori-with-test-db
   (niori-store-insert 'measurements '((date . "2026-11-01")
                                       (kind . "weight")
                                       (value . "73.2")))
   (niori-store-insert 'measurements '((date . "2026-11-20")
                                       (kind . "weight")
                                       (value . "72.4")))
   (niori-store-insert 'measurements '((date . "2026-11-21")
                                       (kind . "blood pressure")
                                       (value . "118/76")))
   (let ((latest (niori-measurements--latest-by-kind)))
     (should (= (length latest) 2))
     ;; Newest record first: the blood pressure entry of 2026-11-21.
     (should (equal (plist-get (car latest) 'kind) "blood pressure"))
     (should (equal (plist-get (cadr latest) 'kind) "weight")))
   (should (= (niori-store-count 'measurements) 3))))
