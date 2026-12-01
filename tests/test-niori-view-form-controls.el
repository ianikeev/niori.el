;;; test-niori-view-form-controls.el --- ERT tests for niori form controls  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; Form controls must be real, pressable widgets, buttons must look
;; like classic Emacs buttons, and every module must accept an
;; optional time next to its date:
;;
;; 1. bool fields render a `checkbox' whose value area is a real
;;    button: RET toggles it (and the toggled value reaches the
;;    store), and editing a record with active=1 shows [X];
;; 2. choice fields render a `menu-choice' whose value is a real
;;    button: RET (or a click) offers the module's options and the
;;    chosen value reaches the store;
;; 3. every niori button (detail, dashboard, attachments, form
;;    Save/Cancel) carries the `niori-button' face and is drawn with
;;    brackets, i.e. as a classic boxed Emacs button, not as a
;;    hyperlink in disguise;
;; 4. every module has optional time columns (time; start_time and
;;    end_time for medications), a numbered migration adds them to
;;    existing databases, the forms render (HH:MM) fields, validation
;;    rejects malformed times, and rosters show the time.
;;
;; The checkbox/choice failure mode tested here is a format string
;; that overrides the widget's built-in one: without the %[ %] escape
;; pair `widget-default-create' never calls `widget-specify-button',
;; so the value area gets no `button' property and is inert text.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'wid-edit)
(require 'niori-test-helper)

;;;; Helpers (unique prefix so this file stays independent of the
;;;; other test files when loaded on its own)

(defun niori-fc--kill-buffers ()
  "Kill every niori buffer, for test isolation."
  (dolist (buffer (buffer-list))
    (when (string-match-p "\\`\\*niori\\| widget-choose" (buffer-name buffer))
      (ignore-errors (kill-buffer buffer)))))

(defun niori-fc--goto (text)
  "Move point onto the first occurrence of TEXT, one character inside it.
Signal an ERT failure when TEXT is not in the buffer at all."
  (goto-char (point-min))
  (unless (search-forward text nil t)
    (ert-fail (format "No %S in buffer:\n%s" text (buffer-string))))
  (goto-char (+ 1 (match-beginning 0))))

(defun niori-fc--press-ret ()
  "Simulate the user pressing RET at point in the current buffer.
Whatever command RET resolves to in the active keymaps is called
interactively, exactly as the command loop would do."
  (let ((command (key-binding (kbd "RET"))))
    (unless (commandp command)
      (ert-fail (format "RET is not bound to a command here (bound to %S)"
                        command)))
    (call-interactively command)))

(defun niori-fc--press-label (label)
  "Move point to LABEL and press RET there."
  (niori-fc--goto label)
  (niori-fc--press-ret))

(defun niori-fc--fill (field value)
  "Set the form widget of FIELD (a symbol) to VALUE."
  (let ((widget (cdr (assq field niori--widgets))))
    (unless widget
      (ert-fail (format "No widget for field %S in the form" field)))
    (widget-value-set widget value)))

;;;; 1. bool: the checkbox

(ert-deftest niori-form-controls/bool-checkbox-is-a-real-button ()
  "The [ ] of a bool field carries the widget `button' property.
RET and the mouse are bound to the widget commands at that spot."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--goto "[ ]")
            (let ((widget (widget-at (point))))
              (should widget)
              (should (eq (widget-type widget) 'checkbox))
              (should (get-char-property (point) 'button))
              (should (eq (key-binding (kbd "RET")) 'widget-button-press))
              (should (eq (key-binding (kbd "<down-mouse-1>"))
                          'widget-button-click))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/bool-checkbox-toggles-with-ret ()
  "Pressing RET on the checkbox flips it between [ ] and [X]."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--goto "[ ]")
            (niori-fc--press-ret)
            (should (equal t (widget-value (cdr (assq 'active
                                                     niori--widgets)))))
            (goto-char (point-min))
            (should (search-forward "[X]" nil t))
            (niori-fc--goto "[X]")
            (niori-fc--press-ret)
            (should (equal nil (widget-value (cdr (assq 'active
                                                        niori--widgets))))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/bool-checkbox-reaches-the-store ()
  "Toggling the checkbox and saving stores active=1."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--fill 'name "Aspirin")
            (niori-fc--goto "[ ]")
            (niori-fc--press-ret)
            (niori-fc--press-label "Save")
            (should-not (buffer-live-p buffer))
            (should (equal 1 (plist-get (car (niori-store-select
                                              'medications))
                                        'active))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/editing-active-record-shows-checked-box ()
  "The edit form of a record with active=1 renders [X]."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-form 'medications id)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (should (search-forward "[X]" nil t)))
        (niori-fc--kill-buffers)))))

;;;; 2. choice: the menu-choice value

(ert-deftest niori-form-controls/choice-value-is-a-real-button ()
  "The current value of a choice field is a pressable widget button."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--goto "tablet")
            (let ((widget (widget-at (point))))
              (should widget)
              (should (eq (widget-type widget) 'menu-choice))
              (should (get-char-property (point) 'button))
              (should (eq (key-binding (kbd "RET")) 'widget-button-press))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/choice-reaches-the-store ()
  "Pressing the choice value and picking an option stores the form."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--fill 'name "Aspirin")
            (niori-fc--goto "tablet")
            (let ((widget-menu-minibuffer-flag t))
              (cl-letf (((symbol-function 'completing-read)
                         (lambda (&rest _) "capsule")))
                (niori-fc--press-ret)))
            (niori-fc--press-label "Save")
            (should-not (buffer-live-p buffer))
            (should (equal "capsule"
                           (plist-get (car (niori-store-select
                                            'medications))
                                      'form))))
        (niori-fc--kill-buffers)))))

;;;; 3. classic button look

(ert-deftest niori-form-controls/detail-buttons-look-classic ()
  "Detail buttons read [Edit] with the `niori-button' face."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-detail 'medications id)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (should (search-forward "[Edit]" nil t))
            (let ((button (button-at (match-beginning 0))))
              (should button)
              (should (eq (button-get button 'face) 'niori-button))
              (should (button-get button 'follow-link))
              (should (functionp (button-get button 'action))))
            (dolist (overlay (overlays-in (point-min) (point-max)))
              (when (overlay-get overlay 'button)
                (should (eq (overlay-get overlay 'face) 'niori-button)))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/dashboard-buttons-look-classic ()
  "Dashboard buttons read [ New medications ] and stay wired."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-dashboard)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (should (search-forward "[ New medications ]" nil t))
            (let ((button (button-at (match-beginning 0))))
              (should button)
              (should (eq (button-get button 'face) 'niori-button))
              (should (functionp (button-get button 'action)))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/form-buttons-look-classic ()
  "The form Save and Cancel push-buttons use the `niori-button' face."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (should (search-forward "[Save]" nil t))
            (let ((save (widget-at (match-beginning 0))))
              (should save)
              (should (eq (widget-get save :button-face) 'niori-button)))
            (should (search-forward "[Cancel]" nil t))
            (let ((cancel (widget-at (match-beginning 0))))
              (should cancel)
              (should (eq (widget-get cancel :button-face) 'niori-button))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/attachment-buttons-look-classic ()
  "Attachment buttons (open and detach) use the classic face."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (file (make-temp-file "niori-report-" nil ".txt"))
           (documents (make-temp-file "niori-docs-" t)))
      (unwind-protect
          (let ((niori-documents-directory documents))
            (niori-attachments-add 'medications id file "Report")
            (with-current-buffer (niori-detail 'medications id)
              (niori-fc--goto "[Report]")
              (should (eq (button-get (button-at (point)) 'face)
                          'niori-button))
              (niori-fc--goto "[detach]")
              (should (eq (button-get (button-at (point)) 'face)
                          'niori-button))))
        (niori-fc--kill-buffers)
        (ignore-errors (delete-directory documents 'recursive))
        (ignore-errors (delete-file file))))))

;;;; 4. optional time fields

(ert-deftest niori-time/time-columns-are-registered ()
  "Every module schema carries its optional time columns."
  (should (member 'time (niori-store--columns 'visits)))
  (should (member 'time (niori-store--columns 'labs)))
  (should (member 'time (niori-store--columns 'vaccinations)))
  (should (member 'time (niori-store--columns 'measurements)))
  (should (member 'start_time (niori-store--columns 'medications)))
  (should (member 'end_time (niori-store--columns 'medications))))

(ert-deftest niori-time/migration-adds-time-columns-to-existing-tables ()
  "Migration 2 upgrades a pre-0.2.0 table in place, idempotently."
  (niori-with-test-db
    ;; Recreate `visits' the way a database created before 0.2.0 has it.
    (niori-store--exec "DROP TABLE visits")
    (niori-store--exec
     "CREATE TABLE visits (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  date TEXT NOT NULL,
  doctor TEXT,
  facility TEXT,
  reason TEXT,
  diagnosis TEXT,
  notes TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL)")
    ;; A database created before 0.2.0 has only migration 1 recorded,
    ;; so take the fresh database's version 2 entry out of the log.
    (niori-store--exec "DELETE FROM schema_migrations WHERE version = 2")
    (niori-store--migrate)
    (let ((columns (mapcar (lambda (row) (nth 1 row))
                           (niori-store--exec "PRAGMA table_info(visits)"))))
      (should (member "time" columns)))
    ;; Running the migration a second time must be a no-op.
    (niori-store--migrate)
    (niori-store-insert 'visits '((date . "2026-12-01") (time . "14:30")))
    (should (equal "14:30"
                   (plist-get (car (niori-store-select 'visits)) 'time)))))

(ert-deftest niori-time/valid-time-p ()
  "`niori--valid-time-p' accepts HH:MM 24h times only."
  (should (niori--valid-time-p "00:00"))
  (should (niori--valid-time-p "09:05"))
  (should (niori--valid-time-p "14:30"))
  (should (niori--valid-time-p "23:59"))
  (should-not (niori--valid-time-p "24:00"))
  (should-not (niori--valid-time-p "14:60"))
  (should-not (niori--valid-time-p "9:30"))
  (should-not (niori--valid-time-p "14:5"))
  (should-not (niori--valid-time-p "14h30"))
  (should-not (niori--valid-time-p nil)))

(ert-deftest niori-time/form-renders-time-fields ()
  "Forms show the optional time fields with their HH:MM hint."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'visits)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (should (search-forward "Time (HH:MM)" nil t)))
        (niori-fc--kill-buffers)))
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (goto-char (point-min))
            (should (search-forward "Start time (HH:MM)" nil t))
            (goto-char (point-min))
            (should (search-forward "End time (HH:MM)" nil t)))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-time/form-saves-optional-time ()
  "A visit saved with a time stores it; an empty time stores nil."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'visits)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--fill 'date "2026-12-01")
            (niori-fc--fill 'time "14:30")
            (niori-fc--press-label "Save")
            (should-not (buffer-live-p buffer))
            (let ((record (car (niori-store-select 'visits))))
              (should (equal "2026-12-01" (plist-get record 'date)))
              (should (equal "14:30" (plist-get record 'time)))))
        (niori-fc--kill-buffers)))
    (let ((buffer (niori-form 'visits)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--fill 'date "2026-12-02")
            (niori-fc--press-label "Save")
            (should-not (buffer-live-p buffer))
            (let ((record (car (last (niori-store-select 'visits)))))
              (should (equal nil (plist-get record 'time)))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-time/form-rejects-invalid-time ()
  "A malformed time is rejected and the form stays open."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (let ((buffer (niori-form 'visits)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-fc--fill 'date "2026-12-01")
            (niori-fc--fill 'time "25:99")
            (should-error (niori-form-save) :type 'user-error)
            (should (buffer-live-p buffer))
            (should (null (niori-store-select 'visits))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-time/medication-times-round-trip ()
  "Medication start/end times survive an edit round trip."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (niori-store-insert 'medications
                        '((name . "Aspirin")
                          (start_date . "2026-11-01") (start_time . "08:00")
                          (end_date . "2026-12-01") (end_time . "18:30")
                          (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-form 'medications id)))
      (unwind-protect
          (with-current-buffer buffer
            (should (equal "08:00" (widget-value (cdr (assq 'start_time
                                                            niori--widgets)))))
            (should (equal "18:30" (widget-value (cdr (assq 'end_time
                                                            niori--widgets)))))
            (niori-fc--fill 'start_time "09:15")
            (niori-fc--press-label "Save")
            (should-not (buffer-live-p buffer))
            (let ((record (niori-store-get 'medications id)))
              (should (equal "09:15" (plist-get record 'start_time)))
              (should (equal "18:30" (plist-get record 'end_time)))))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-time/rosters-show-the-time-column ()
  "The visits roster renders a Time column with the stored time."
  (niori-with-test-db
    (niori-fc--kill-buffers)
    (niori-store-insert 'visits '((date . "2026-12-01") (time . "14:30")))
    (let ((buffer (niori-roster 'visits)))
      (unwind-protect
          (with-current-buffer buffer
            (should (cl-find "Time"
                             (append tabulated-list-format nil)
                             :key #'car :test #'equal))
            (goto-char (point-min))
            (should (search-forward "14:30" nil t)))
        (niori-fc--kill-buffers)))))

(ert-deftest niori-time/detail-shows-the-time ()
  "The detail view lists the time next to the other fields."
  (niori-with-test-db
   (niori-fc--kill-buffers)
   (niori-store-insert 'visits '((date . "2026-12-01") (time . "14:30")))
   (let* ((id (plist-get (car (niori-store-select 'visits)) 'id))
          (buffer (niori-detail 'visits id)))
     (unwind-protect
         (with-current-buffer buffer
           (goto-char (point-min))
           (should (search-forward "Time" nil t))
           (should (search-forward "14:30" nil t)))
       (niori-fc--kill-buffers)))))

;;;; 5. the M-x customize look and feel

(ert-deftest niori-form-controls/button-face-draws-a-beveled-box ()
  "niori-button draws the stock raised M-x customize button.

On graphical displays it must carry the bevelled
`released-button' box over a solid background — the
`custom-button' recipe — rather than a flat :box t rectangle.  The
check inspects the face spec itself, so it is independent of the
display the test suite runs on."
  (should (cl-some (lambda (branch)
                     (let ((box (plist-get (cdr branch) :box)))
                       (and (listp box)
                            (eq (plist-get box :style) 'released-button)
                            (numberp (plist-get box :line-width)))))
                   (get 'niori-button 'face-defface-spec)))
  (should (cl-some (lambda (branch)
                     (plist-get (cdr branch) :background))
                   (get 'niori-button 'face-defface-spec))))

(defun niori-fc--face-has (faces face)
  "Non-nil when FACES (a face or list of faces) includes FACE."
  (if (listp faces) (memq face faces) (eq faces face)))

(ert-deftest niori-form-controls/form-uses-customize-widget-faces ()
  "A form buffer uses Custom's widget faces, as `custom-mode' does.
Every widget button — Save, Cancel, the checkbox, the choice
values — is then drawn raised, highlights on hover, and is drawn
recessed while the mouse button is held down."
  (niori-with-test-db
   (niori-fc--kill-buffers)
   (let ((buffer (niori-form 'medications)))
     (unwind-protect
         (with-current-buffer buffer
           (should (local-variable-p 'widget-button-face))
           (should (eq widget-button-face 'niori-button))
           (should (eq widget-button-pressed-face 'niori-button-pressed))
           (should (eq widget-mouse-face 'niori-button-mouse))
           (niori-fc--goto "[Save]")
           (should (eq (get-char-property (point) 'face) 'niori-button))
           (should (niori-fc--face-has
                    (get-char-property (point) 'mouse-face)
                    'niori-button-mouse))
           (niori-fc--goto "[ ]")
           (should (eq (get-char-property (point) 'face) 'niori-button))
           (niori-fc--goto "tablet")
           (should (eq (get-char-property (point) 'face) 'niori-button)))
       (niori-fc--kill-buffers)))))

(ert-deftest niori-form-controls/overlay-buttons-highlight-on-hover ()
  "Detail and dashboard buttons highlight on mouse-over, like Custom's."
  (niori-with-test-db
   (niori-fc--kill-buffers)
   (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
   (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
          (detail (niori-detail 'medications id))
          (dashboard (niori-dashboard)))
     (unwind-protect
         (progn
           (with-current-buffer detail
             (niori-fc--goto "[Edit]")
             (should (eq (button-get (button-at (point)) 'face)
                         'niori-button))
             (should (eq (button-get (button-at (point)) 'mouse-face)
                         'niori-button-mouse)))
           (with-current-buffer dashboard
             (goto-char (point-min))
             (should (search-forward "[ New medications ]" nil t))
             (should (eq (button-get (button-at (match-beginning 0))
                                     'mouse-face)
                         'niori-button-mouse))))
       (niori-fc--kill-buffers)))))

(provide 'test-niori-view-form-controls)
;;; test-niori-view-form-controls.el ends here
