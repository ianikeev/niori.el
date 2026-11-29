;;; tests/test-niori-view-revisions.el
;;; -*- lexical-binding: t; -*-

(require 'ert)
(require 'niori-test-helper)
(ert-deftest niori-revision-browser-lists-every-snapshot ()
  "One insert plus two updates leave two revisions, newest first."
  (niori-with-test-db
   (niori-test--kill-niori-buffers)
   (let ((id (niori-store-insert
              'visits '((date . "2026-01-10")
                        (doctor . "Dr. Example")
                        (reason . "First visit")))))
     (niori-store-update 'visits id '((reason . "Second visit")))
     (niori-store-update 'visits id '((reason . "Third visit")))
     (should (= (length (niori-store-record-revisions 'visits id)) 2))
     (let ((buffer (niori-record-revision-browser 'visits id)))
       (with-current-buffer buffer
         (should (derived-mode-p 'niori-revisions-mode))
         (should (= (length tabulated-list-entries) 2))
         (should (tabulated-list-get-id)))))))
(ert-deftest niori-revision-diff-prepares-readable-buffers ()
  "The prepared diff shows the chosen snapshot against the current."
  (niori-with-test-db
   (niori-test--kill-niori-buffers)
   (let ((id (niori-store-insert 'visits '((date . "2026-01-10")
                                           (reason . "First")))))
     (niori-store-update 'visits id '((reason . "Second")))
     ;; Insertions are not snapshotted; the one revision holds the
     ;; state before the update.
     (let ((rev (car (niori-store-record-revisions 'visits id))))
       (niori-revisions--prepare rev 'visits id)
       (with-current-buffer "*niori revision (previous)*"
         (should (string-match-p "First" (buffer-string))))
       (with-current-buffer "*niori record (current)*"
         (should (string-match-p "Second" (buffer-string))))))))
