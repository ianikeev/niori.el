;;; tests/test-niori-store-exports.el --- K6 regression -*-
;;; lexical-binding: t; -*-
(require 'ert)
(require 'niori-test-helper)
(ert-deftest niori-export-file-is-unique-per-day ()
  "Two exports of one module on one day must not share a name."
  (niori-with-test-db
   (let ((first (niori--export-file 'medications "csv")))
     (write-region "" nil first)
                                        ; simulate the first export
     (let ((second (niori--export-file 'medications "csv")))
       (should-not (equal first second))
       (should (file-exists-p first))
       (should (not (file-exists-p second)))))))
