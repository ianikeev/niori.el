;;; tests/test-niori-visits-letters.el --- K3 regression -*-
;;; lexical-binding: t; -*-
(require 'ert)
(require 'niori-test-helper)
(ert-deftest niori-visits-letter-keeps-existing-letter ()
  "Opening a second letter for the same date must not wipe the first."
  (niori-with-test-db
   (let ((id (niori-store-insert
              'visits '((date . "2026-01-15")
                        (doctor . "Dr. Example")
                        (reason . "Check-up")))))
     (let ((buf (niori-visits-letter id)))
       (with-current-buffer buf
         (goto-char (point-max))
         (insert "MY IMPORTANT NOTES"))
       (let ((buf2 (niori-visits-letter id)))
         ;; A new, distinct buffer must be created.
         (should-not (eq buf buf2))
         ;; The first letter must still hold the user's notes.
         (with-current-buffer buf
           (should (string-match-p "MY IMPORTANT NOTES"
                                   (buffer-string)))))))))
