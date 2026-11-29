(require 'niori-menu)

(ert-deftest niori-mode-does-not-hijack-text-scale-keys ()
  "K4: `niori-mode' must not bind the global text-scale keys."
  (should (null (lookup-key niori-mode-map (kbd "C-="))))
  (should (null (lookup-key niori-mode-map (kbd "C-+"))))
  (should (null (lookup-key niori-mode-map (kbd "C--")))))

(ert-deftest niori-text-scale-mode-carries-the-keys ()
  "The opt-in mode provides the standalone text-scaling keys."
  (should (eq (lookup-key niori-text-scale-mode-map (kbd "C-="))
              'text-scale-increase))
  (should (eq (lookup-key niori-text-scale-mode-map (kbd "C-+"))
              'text-scale-increase))
  (should (eq (lookup-key niori-text-scale-mode-map (kbd "C--"))
              'text-scale-decrease)))
