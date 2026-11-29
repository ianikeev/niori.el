;; -*- lexical-binding: t; -*-
(require 'cl-lib)
(require 'niori-menu)

(ert-deftest niori-mode-does-not-hijack-text-scale-keys ()
  "K4: `niori-mode' must not bind the global text-scale keys."
  (should (null (lookup-key niori-mode-map (kbd "C-="))))
  (should (null (lookup-key niori-mode-map (kbd "C-+"))))
  (should (null (lookup-key niori-mode-map (kbd "C--")))))

(ert-deftest niori-text-scale-mode-carries-the-keys ()
  "The standalone mode provides global text-scaling commands."
  (should (eq (lookup-key niori-text-scale-mode-map (kbd "C-="))
              'niori-text-scale-increase))
  (should (eq (lookup-key niori-text-scale-mode-map (kbd "C-+"))
              'niori-text-scale-increase))
  (should (eq (lookup-key niori-text-scale-mode-map (kbd "C--"))
              'niori-text-scale-decrease)))

(ert-deftest niori-text-scale-reset-restores-face-heights ()
  "Reset restores the original height attributes of scaled faces."
  (let ((niori-text-scale--level 0)
        (niori-text-scale--base-heights nil)
        (saved-default-height (face-attribute 'default :height)))
    (unwind-protect
        (progn
          ;; Batch sessions have no frame font, so the default face
          ;; height attribute is degenerate (1); give it an absolute
          ;; value like the GUI standalone app does, otherwise scaling
          ;; legitimately produces no visible change.
          (set-face-attribute 'default nil :height 100)
          (niori-text-scale--capture-heights)
          (let ((original (copy-tree niori-text-scale--base-heights)))
            (niori-text-scale-increase)
            (should (> niori-text-scale--level 0))
            (should
             (cl-some
              (lambda (entry)
                (not (equal
                      (face-attribute (car entry) :height nil t)
                      (cdr entry))))
              original))
            (niori-text-scale-reset)
            (should (= niori-text-scale--level 0))
            (dolist (entry original)
              (should
               (equal
                (face-attribute (car entry) :height nil t)
                (cdr entry))))))
      (set-face-attribute 'default nil :height saved-default-height)
      (niori-text-scale-reset)
      (setq niori-text-scale--base-heights nil))))

(ert-deftest niori-text-scale-does-not-double-scale-inherited-faces ()
  "Faces whose height is unspecified must stay unspecified when scaling.
They already track the `default' face by inheritance; writing a
relative multiplier on top of the scaled default face sized them
twice (the oversized mode line, minibuffer prompt and roster
header line)."
  (let ((niori-text-scale--level 0)
        (niori-text-scale--base-heights nil))
    (unwind-protect
        (progn
          (niori-text-scale--capture-heights)
          (niori-text-scale-increase)
          (dolist (entry niori-text-scale--base-heights)
            (let ((now (face-attribute (car entry) :height)))
              (pcase (cdr entry)
                ;; Faces without an explicit height inherit the
                ;; default face and must not be touched.
                (`unspecified
                 (should (eq now 'unspecified)))
                ;; Relative multipliers already scale with the
                ;; default face; leave them alone.
                ((pred floatp)
                 (should (equal now (cdr entry))))
                ;; Absolute heights are scaled in proportion.
                ((pred numberp)
                 (should (equal now (max 1 (round (* (cdr entry)
                                                     (expt 1.2 niori-text-scale--level))))))))))
          (niori-text-scale-reset)
          (dolist (entry niori-text-scale--base-heights)
            (should (equal (face-attribute (car entry) :height)
                           (cdr entry)))))
      (niori-text-scale-reset)
      (setq niori-text-scale--base-heights nil))))
