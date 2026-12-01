;; -*- lexical-binding: t; -*-

;;; niori-measurements.el --- Body measurement module for niori
;; Copyright (C) 2026 ianikeev
;; Author: ianikeev <ianikeev@users.noreply.github.com>
;; URL: https://github.com/ianikeev/niori.el
;; Keywords: convenience, health
;; Version: 0.1.0
;; Package-Requires: ((emacs "29.1"))
;; SPDX-License-Identifier: GPL-3.0-or-later
;; This file is part of niori.el, delivered under the terms of the GNU
;; General Public Licence as published by the Free Software Foundation,
;; either version 3 of the Licence, or (at your option) any later version.
;;; Commentary:
;; The body measurements module, added as a worked example of the
;; module recipe: a table schema, a roster/form specification and a
;; dashboard section. Buffer behaviour comes from the generic layer
;; in niori-view.el; this file contains no buffer code of its own.

;;; Code:
(require 'niori-platform)
(require 'niori-store)
(require 'niori-view)
(declare-function niori-dashboard--record-button "niori-dashboard")

;;;; Schema
(niori-store-register-schema
 'measurements
 '(id date time kind value unit notes created_at updated_at)
 "CREATE TABLE measurements (
id INTEGER PRIMARY KEY AUTOINCREMENT,
date TEXT NOT NULL,
time TEXT,
kind TEXT NOT NULL,
value TEXT NOT NULL,
unit TEXT,
notes TEXT,
created_at TEXT NOT NULL,
updated_at TEXT NOT NULL)")

;;;; Queries
(defun niori-measurements--latest-by-kind ()
  "Most recent measurement record per kind."
  (let ((seen nil)
        (latest nil))
    (dolist (record (niori-store-select 'measurements
                                        :order "date DESC, id DESC"))
      (let ((kind (plist-get record 'kind)))
        (unless (member kind seen)
          (push kind seen)
          (push record latest))))
    (nreverse latest)))

;;;; Module registration
(defun niori-measurements--title (record)
  "Display title of a measurement RECORD."
  (concat (or (plist-get record 'date) "?")
          " "
          (or (plist-get record 'kind) "?")
          ": "
          (or (plist-get record 'value) "")))

(defun niori-measurements--dashboard ()
  "Insert the measurements section of the dashboard."
  (let ((latest (niori-measurements--latest-by-kind))
        (total (niori-store-count 'measurements)))
    (insert (format "Records: %d - kinds tracked: %d\n"
                    total (length latest)))
    (dolist (record latest)
      (insert " - ")
      (niori-dashboard--record-button 'measurements record)
      (insert (format " %s %s\n"
                      (or (plist-get record 'value) "")
                      (or (plist-get record 'unit) ""))))
    (when (zerop total)
      (insert " (no measurements yet)\n"))))

(niori-register-module
 'measurements
 :title "Measurements"
 :table 'measurements
 :columns '(("Date" 10 date t)
            ("Time" 5 time nil)
            ("Kind" 16 kind t)
            ("Value" 12 value nil)
            ("Unit" 8 unit nil))
 :fields '((date . (:label "Date" :type date :required t))
           (time . (:label "Time" :type time))
           (kind . (:label "Kind" :type choice
                           :options ("weight" "blood pressure"
                                     "temperature" "blood glucose"
                                     "heart rate" "other")))
           (value . (:label "Value" :type string :required t))
           (unit . (:label "Unit" :type string))
           (notes . (:label "Notes" :type text)))
 :order "date DESC, id DESC"
 :default-sort '("Date" . t)
 :title-fn #'niori-measurements--title
 :dashboard-fn #'niori-measurements--dashboard)

;;;; Commands
;;;###autoload
(defun niori-measurements ()
  "Open the measurements roster."
  (interactive)
  (niori-roster 'measurements))
;;;###autoload
(defun niori-measurements-add ()
  "Add a new measurement."
  (interactive)
  (niori-form 'measurements))

(niori-register-command 'measurements-open #'niori-measurements
                        :title "Open the measurements roster")
(niori-register-command 'measurements-add #'niori-measurements-add
                        :title "Add a measurement")

(provide 'niori-measurements)

;;; niori-measurements.el ends here

