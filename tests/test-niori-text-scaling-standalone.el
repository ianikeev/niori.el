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
        (niori-text-scale--base-heights nil))
    (unwind-protect
        (progn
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
      (niori-text-scale-reset)
      (setq niori-text-scale--base-heights nil))))
