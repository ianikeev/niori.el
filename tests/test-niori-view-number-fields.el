;;; tests/test-niori-view-number-fields.el --- K2 regression -*-
;;; lexical-binding: t; -*-
(require 'ert)
(require 'niori-test-helper)
(ert-deftest niori-view-rejects-non-numeric-number-field ()
  "A :type number field must reject text instead of coercing to 0."
  (let ((errors (niori-view--validate-values
                 'vaccinations
                 '((date . "2026-01-01")
                   (vaccine . "Test vaccine")
                   (dose_number . "abc")))))
    (should (member "Dose number must be a number" errors))))
