;;; niori-menu.el --- Key bindings and menus for niori  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  ianikeev

;; Author: ianikeev <ianikeev@users.noreply.github.com>
;; URL: https://github.com/ianikeev/niori.el
;; Keywords: convenience, health
;; Version: 0.1.0
;; Package-Requires: ((emacs "29.1"))
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is part of niori.el.

;; niori.el is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; niori.el is delivered under the same terms.

;;; Commentary:

;; Every niori key binding lives under the single `C-c M' prefix,
;; enabled by the global minor mode `niori-mode' (the same convention
;; used by org-roam).  An overview is always available:
;;
;;   C-c M C-h   describe the whole prefix map
;;   C-c M ?     the `transient' command menu (when transient is
;;               installed; otherwise a which-key/keyboard fallback)
;;
;; The standalone application additionally installs a menu-bar entry
;; (`niori-menu-install-menubar').

;;; Code:

(require 'niori-platform)
(require 'niori-store)
(require 'niori-view)

;; Commands defined in files loaded after this one.
(declare-function niori-dashboard "niori-dashboard")
(declare-function niori-medications "niori-medications")
(declare-function niori-visits "niori-visits")
(declare-function niori-visits-letter "niori-visits")
(declare-function niori-labs "niori-labs")
(declare-function niori-vaccinations "niori-vaccinations")
(declare-function niori-medications-add "niori-medications")
(declare-function niori-visits-add "niori-visits")
(declare-function niori-labs-add "niori-labs")
(declare-function niori-vaccinations-add "niori-vaccinations")
(declare-function niori-documents "niori-attachments")
(declare-function niori-attachments-add "niori-attachments")
(declare-function niori-fhir-export "niori-fhir")
(declare-function niori-standalone-update-packages "niori-standalone")
(declare-function niori-measurements "niori-measurements")
(declare-function niori-measurements-add "niori-measurements")

(defvar-keymap niori-command-map
  :doc "niori prefix map, bound to `C-c M' by `niori-mode'."
  "d" #'niori-dashboard
  "m" #'niori-medications
  "v" #'niori-visits
  "t" #'niori-labs
  "c" #'niori-vaccinations
  "f" #'niori-documents
  "a" 'niori-add-map
  "E" 'niori-export-map
  "D" #'niori-record-ediff
  "l" #'niori-visits-letter
  "b" #'niori-store-backup
  "?" #'niori-menu
  "C-h" #'niori-menu)

;;;###autoload
(define-minor-mode niori-mode
  "Toggle the global niori key bindings.
This binds `niori-command-map' under the `C-c M' prefix.
The text-scaling keys live in `niori-text-scale-mode', which the
standalone app enables by default."
  :global t
  :group 'niori
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "C-c M") niori-command-map)
            map)
  (when niori-mode
    (condition-case error
        (niori-store-open)
      (error (message "niori: %s" (error-message-string error))))))

;;;; Standalone text scaling

(defvar niori-text-scale--level 0
  "Current global text scaling level.")

(defvar niori-text-scale--base-heights nil
  "Original heights of faces adjusted by niori text scaling.")

(defconst niori-text-scale--faces
  '(default mode-line mode-line-inactive minibuffer-prompt header-line)
  "Faces adjusted by standalone text scaling.")

(defun niori-text-scale--capture-heights ()
  "Save the original height attributes of faces we scale.
Only the face's own attribute is captured: a face whose height is
unspecified tracks the default face by inheritance, and the reset
must be able to restore that inheritance."
  (setq niori-text-scale--base-heights
        (mapcar
         (lambda (face)
           (cons face (face-attribute face :height)))
         niori-text-scale--faces)))

(defun niori-text-scale--apply ()
  "Apply the current global text scaling level."
  (let ((factor (expt 1.2 niori-text-scale--level)))
    (dolist (entry niori-text-scale--base-heights)
      (let ((face (car entry))
            (base (cdr entry)))
        (cond
         ;; Absolute height: scale it in proportion.
         ((numberp base)
          (set-face-attribute
           face nil :height (max 1 (round (* base factor)))))
         ;; Unspecified height: the face already follows the default
         ;; face through inheritance, so scaling `default' is enough.
         ;; Writing the factor as a relative multiplier here would
         ;; scale the face a second time, because relative :height
         ;; values are resolved against the (already scaled) default
         ;; face — that is how the mode line, the minibuffer prompt
         ;; and the header line used to grow double size.
         ((eq base 'unspecified))
         ;; The default face itself without an explicit height (no
         ;; font manager installed): a relative multiplier is the only
         ;; way to scale it, and for `default' a relative value is
         ;; resolved against the frame font, so it scales exactly once.
         (t
          (set-face-attribute face nil :height factor)))))))

(defun niori-text-scale-increase (&optional amount)
  "Increase global text size by AMOUNT steps."
  (interactive "p")
  (setq niori-text-scale--level
        (+ niori-text-scale--level (or amount 1)))
  (niori-text-scale--apply))

(defun niori-text-scale-decrease (&optional amount)
  "Decrease global text size by AMOUNT steps."
  (interactive "p")
  (setq niori-text-scale--level
        (- niori-text-scale--level (or amount 1)))
  (niori-text-scale--apply))

(defun niori-text-scale-reset ()
  "Restore the original global text sizes."
  (interactive)
  (setq niori-text-scale--level 0)
  (dolist (entry niori-text-scale--base-heights)
    (set-face-attribute (car entry) nil :height (cdr entry))))

;;;###autoload
(define-minor-mode niori-text-scale-mode
  "Toggle global text scaling for the standalone niori application.
Unlike `text-scale-mode', this scales the default face, modeline
and minibuffer together."
  :global t
  :group 'niori
  :lighter " n±"
  :keymap (let ((map (make-sparse-keymap)))
            (define-key map (kbd "C-=") #'niori-text-scale-increase)
            (define-key map (kbd "C-+") #'niori-text-scale-increase)
            (define-key map (kbd "C--") #'niori-text-scale-decrease)
            map)
  (if niori-text-scale-mode
      (progn
        (setq niori-text-scale--level 0)
        (niori-text-scale--capture-heights))
    (when niori-text-scale--base-heights
      (niori-text-scale-reset)
      (setq niori-text-scale--base-heights nil))))

(defun niori-menu ()
  "Open the niori command menu.
Uses `niori-transient-menu' when the transient menu is available,
and falls back to a which-key overview, or the dashboard."
  (interactive)
  (cond ((fboundp 'niori-transient-menu)
         (call-interactively #'niori-transient-menu))
        ((fboundp 'which-key-show-full-keymap)
         (which-key-show-full-keymap 'niori-command-map))
        (t
         (niori-dashboard))))

;;;; Menu bar integration

(defvar niori-menubar-menu nil
  "Menu-bar menu installed by `niori-menu-install-menubar'.")

(defun niori-menu-install-menubar ()
  "Add an niori entry to the menu bar (for the standalone app)."
  (interactive)
  (easy-menu-define niori-menubar-menu global-map "niori"
    '("niori"
      ["Dashboard" niori-dashboard]
      "---"
      ["Medications" niori-medications]
      ["Visits" niori-visits]
      ["Lab tests" niori-labs]
      ["Vaccinations" niori-vaccinations]
      ["Measurements" niori-measurements]
      "---"
      ["Documents" niori-documents]
      ["Attach file" niori-attachments-add]
      ["New medication" niori-medications-add]
      ["New visit" niori-visits-add]
      ["New lab test" niori-labs-add]
      ["New vaccination" niori-vaccinations-add]
      ["New measurement" niori-measurements-add]
      "---"
      ["Export Org" niori-export-org]
      ["Export CSV" niori-export-csv]
      ["Export FHIR JSON" niori-fhir-export]
      ["Backup database" niori-store-backup]
      "---"
      ["Check for Package Updates..." niori-standalone-update-packages
       :enable (fboundp 'niori-standalone-update-packages)]
      ["Quit niori" save-buffers-kill-terminal]))
  (message "niori: menu bar entry installed"))

(defun niori-menu-uninstall-menubar ()
  "Remove the niori menu bar entry."
  (interactive)
  (define-key global-map [menu-bar niori] nil))

(provide 'niori-menu)

;;; niori-menu.el ends here
