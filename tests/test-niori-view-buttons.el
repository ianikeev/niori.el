;;; test-niori-view-buttons.el --- ERT tests for niori button wiring  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; Buttons must be real, pressable objects wired to their events:
;;
;; 1. detail buffers: "Edit", "Delete", ... are buttons whose `action'
;;    is the actual callback, reachable through RET, mouse-2 and
;;    mouse-1 (`follow-link');
;; 2. form buffers: the "Save" and "Cancel" widget buttons react to RET
;;    (`widget-button-press') and to mouse clicks (`widget-button-click')
;;    and fire `niori-form-save' / `niori-form-cancel';
;; 3. the dashboard's "New ..." buttons and the attachment buttons of a
;;    detail buffer behave like (1).
;;
;; The two classic ways a button can be "text in disguise" are covered
;; here:
;;
;;  * overlay buttons created with the keyword `:action' store the
;;    callback under the symbol :action while `push-button' reads
;;    `action', so activation falls back to the category default
;;    #'ignore and the button silently does nothing;
;;  * widget buttons in a buffer whose keymap does not inherit
;;    `widget-keymap' have no active binding for RET or the mouse, so
;;    RET types a newline and a click drags a region instead.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'niori-test-helper)

;;;; Helpers

(defun niori-test--goto-label (label)
  "Move point onto the first occurrence of LABEL.
Point lands one character INTO the label: the very first position of
a widget button can still be covered by the `local-map' overlay of a
preceding editable field, which would shadow the button bindings.
Signal an ERT failure when LABEL is not in the buffer at all."
  (goto-char (point-min))
  (unless (search-forward label nil t)
    (ert-fail (format "No %S in buffer:\n%s" label (buffer-string))))
  (goto-char (+ 1 (match-beginning 0))))

(defun niori-test--press-ret ()
  "Simulate the user pressing RET at point in the current buffer.
Whatever command RET resolves to in the active keymaps is called
interactively, exactly as the command loop would do."
  (let ((command (key-binding (kbd "RET"))))
    (unless (commandp command)
      (ert-fail (format "RET is not bound to a command here (bound to %S)"
                        command)))
    (call-interactively command)))

(defmacro niori-test--spy-on (function &rest body)
  "Run BODY with FUNCTION replaced by a spy.
Return the list of argument lists the spy received."
  (declare (indent 1))
  `(let (calls)
     (cl-letf (((symbol-function ,function)
                (lambda (&rest args) (push args calls))))
       ,@body)
     calls))

(defun niori-test--detail-buffer (id)
  "Open a detail buffer for medication record ID and return it."
  (niori-detail 'medications id))

;;;; Detail view buttons

(ert-deftest niori-buttons/detail-buttons-exist-and-are-connected ()
  "Every button in a detail buffer carries its real action callback.
A callback equal to #'ignore is the signature of the overlay-button
\":action keyword\" bug: the callback is stored under :action and
never read back, so pressing the button runs a no-op."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-test--detail-buffer id)))
      (unwind-protect
          (with-current-buffer buffer
            (let ((buttons 0))
              (dolist (overlay (overlays-in (point-min) (point-max)))
                (when (overlay-get overlay 'button)
                  (setq buttons (1+ buttons))
                  (should (functionp (button-get overlay 'action)))
                  (should-not (eq (button-get overlay 'action) #'ignore))))
              (should (>= buttons 4))))           ; Edit, Delete, Diff, Export
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/detail-edit-button-fires-niori-form ()
  "Pressing the Edit button (as RET does) opens the form."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-test--detail-buffer id)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Edit")
            (should (equal 1 (length (niori-test--spy-on 'niori-form
                               (push-button))))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/detail-delete-button-fires-niori-view-delete ()
  "Pressing the Delete button starts the deletion flow."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-test--detail-buffer id)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Delete")
            (should (equal 1 (length (niori-test--spy-on 'niori-view--delete
                               (push-button))))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/detail-ret-resolves-to-push-button ()
  "RET with point on a detail button is bound to `push-button'."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-test--detail-buffer id)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Edit")
            (should (button-at (point)))
            (should (eq (key-binding (kbd "RET")) 'push-button))
            (should (eq (key-binding (kbd "<mouse-2>")) 'push-button)))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/detail-buttons-support-mouse-1 ()
  "Detail buttons set `follow-link', so mouse-1 clicks activate them."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (buffer (niori-test--detail-buffer id)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Edit")
            (should (button-get (button-at (point)) 'follow-link)))
        (niori-test--kill-niori-buffers)))))

;;;; Form buttons

(ert-deftest niori-buttons/form-save-and-cancel-are-widget-buttons ()
  "The form renders a Save and a Cancel widget, both with a :notify.
This alone does not make them pressable: see the RET and mouse
tests below."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Save")
            (let ((save (widget-at (point))))
              (should save)
              (should (functionp (widget-get save :notify))))
            (niori-test--goto-label "Cancel")
            (let ((cancel (widget-at (point))))
              (should cancel)
              (should (functionp (widget-get cancel :notify)))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/form-ret-activates-save ()
  "RET with point on the Save button runs `niori-form-save'.
Before the widget-keymap fix RET was bound to `newline' and the
button could not be pressed from the keyboard at all."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Save")
            (should (equal 1 (length (niori-test--spy-on 'niori-form-save
                               (niori-test--press-ret))))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/form-ret-activates-cancel ()
  "RET with point on the Cancel button runs `niori-form-cancel'."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Cancel")
            (should (equal 1 (length (niori-test--spy-on 'niori-form-cancel
                               (niori-test--press-ret))))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/form-save-persists-and-closes ()
  "Pressing Save (via RET) stores the record and closes the form."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            ;; Fill the required Name field through the widget API.
            (let ((name-widget (cdr (assq 'name niori--widgets))))
              (should name-widget)
              (widget-value-set name-widget "Ibuprofen"))
            (niori-test--goto-label "Save")
            (niori-test--press-ret)
            ;; The form buffer is gone...
            (should-not (buffer-live-p buffer))
            ;; ...and the record is really in the store.
            (should (member "Ibuprofen"
                            (mapcar (lambda (record)
                                      (plist-get record 'name))
                                    (niori-store-select 'medications)))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/form-cancel-discards-and-closes ()
  "Pressing Cancel (via RET) closes the form without storing anything."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications))
          (before (length (niori-store-select 'medications))))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "Cancel")
            (niori-test--press-ret)
            (should-not (buffer-live-p buffer))
            (should (equal before
                           (length (niori-store-select 'medications)))))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/form-widget-bindings-are-active ()
  "The form keymap activates widgets: RET presses, mouse clicks, TAB moves.
These are the bindings `widget-keymap' contributes; without them a
widget buffer is inert.  Inside an editable field RET correctly
activates the field instead (`widget-field-activate')."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            ;; `niori-form' leaves point in the first editable field.
            (should (eq (key-binding (kbd "RET")) 'widget-field-activate))
            (should (eq (key-binding (kbd "TAB")) 'widget-forward))
            ;; On a widget button, RET must press it.
            (niori-test--goto-label "Save")
            (should (widget-at (point)))
            (should (eq (key-binding (kbd "RET")) 'widget-button-press))
            ;; The mouse bindings come from the buffer's keymap and
            ;; work everywhere, including on the buttons.
            (should (eq (key-binding (kbd "<down-mouse-1>"))
                        'widget-button-click))
            (should (eq (key-binding (kbd "<down-mouse-2>"))
                        'widget-button-click)))
        (niori-test--kill-niori-buffers)))))

(ert-deftest niori-buttons/form-save-keys-work-inside-fields ()
  "C-c C-c and C-c C-k are reachable while point is inside a field.
Editable fields shadow the major mode map with their own
`local-map', which must carry the form commands as well."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-form 'medications)))
      (unwind-protect
          (with-current-buffer buffer
            ;; `niori-form' leaves point inside the first editable field.
            (should (widget-field-at (point)))
            (should (eq (key-binding (kbd "C-c C-c")) 'niori-form-save))
            (should (eq (key-binding (kbd "C-c C-k")) 'niori-form-cancel)))
        (niori-test--kill-niori-buffers)))))

;;;; Dashboard buttons

(ert-deftest niori-buttons/dashboard-new-buttons-are-real-and-wired ()
  "Pressing \"New medications\" on the dashboard opens a new form."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (let ((buffer (niori-dashboard)))
      (unwind-protect
          (with-current-buffer buffer
            (niori-test--goto-label "New medications")
            (let ((button (button-at (point))))
              (should button)
              (should (functionp (button-get button 'action)))
              (should-not (eq (button-get button 'action) #'ignore))
              (should (equal 1 (length (niori-test--spy-on 'niori-form
                                 (push-button)))))))
        (niori-test--kill-niori-buffers)))))

;;;; Attachment buttons

(ert-deftest niori-buttons/attachment-buttons-are-real-and-wired ()
  "The attachment title button opens, the detach button detaches."
  (niori-with-test-db
    (niori-test--kill-niori-buffers)
    (niori-store-insert 'medications '((name . "Aspirin") (active . 1)))
    (let* ((id (plist-get (car (niori-store-select 'medications)) 'id))
           (documents (make-temp-file "niori-docs-" t))
           (file (make-temp-file "niori-report-" nil ".txt")))
      (unwind-protect
          (let ((niori-documents-directory documents))
            (niori-attachments-add 'medications id file "Report")
            (with-current-buffer (niori-test--detail-buffer id)
              ;; The title button opens the document.
              (niori-test--goto-label "Report")
              (should (button-at (point)))
              (should-not (eq (button-get (button-at (point)) 'action)
                              #'ignore))
              (should (equal 1 (length (niori-test--spy-on
                               'niori-attachments-open (push-button)))))
              ;; The detach button detaches it.
              (niori-test--goto-label "detach")
              (should (equal 1 (length (niori-test--spy-on
                               'niori-attachments-detach (push-button)))))))
        (niori-test--kill-niori-buffers)
        (ignore-errors (delete-directory documents 'recursive))
        (ignore-errors (delete-file file))))))

(provide 'test-niori-view-buttons)
;;; test-niori-view-buttons.el ends here
