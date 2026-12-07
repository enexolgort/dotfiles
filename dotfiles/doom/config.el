;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

(setq catppuccin-flavor 'mocha)
(setq doom-theme 'catppuccin)
;; theme.el is written by hypr/scripts/theme-apply.sh (Super+T) on desktop hosts.
(load (expand-file-name "theme.el" doom-user-dir) t t)

(setq display-line-numbers-type 'relative)

(setq org-directory "~/org/")
