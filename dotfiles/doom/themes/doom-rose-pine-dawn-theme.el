;;; doom-rose-pine-dawn-theme.el --- Rosé Pine Dawn for Doom -*- lexical-binding: t; no-byte-compile: t; -*-
;;
;; doom-themes has no Rosé Pine; this maps its Dawn (light) palette onto
;; doom-themes' slots. Palette: https://rosepinetheme.com/palette

(require 'doom-themes)

(def-doom-theme doom-rose-pine-dawn
  "Rosé Pine Dawn for Doom."

  ;; name        default    256        16
  ((bg         '("#faf4ed" "white"     "white"))
   (fg         '("#575279" "#575279"   "black"))
   (bg-alt     '("#fffaf3" "white"     "white"))
   (fg-alt     '("#797593" "#797593"   "brightblack"))

   (base0      '("#fffaf3" "white"     "white"))
   (base1      '("#f4ede8" "#f4ede8"   "brightwhite"))
   (base2      '("#f2e9e1" "#f2e9e1"   "brightwhite"))
   (base3      '("#dfdad9" "#dfdad9"   "brightwhite"))
   (base4      '("#cecacd" "#cecacd"   "brightwhite"))
   (base5      '("#9893a5" "#9893a5"   "brightblack"))
   (base6      '("#797593" "#797593"   "brightblack"))
   (base7      '("#6e6a86" "#6e6a86"   "brightblack"))
   (base8      '("#575279" "#575279"   "black"))

   (grey       base5)
   (red        '("#b4637a" "#b4637a"   "red"))
   (orange     '("#d7827e" "#d7827e"   "brightred"))
   (green      '("#56949f" "#56949f"   "green"))
   (teal       '("#56949f" "#56949f"   "brightgreen"))
   (yellow     '("#ea9d34" "#ea9d34"   "yellow"))
   (blue       '("#286983" "#286983"   "brightblue"))
   (dark-blue  '("#286983" "#286983"   "blue"))
   (magenta    '("#d7827e" "#d7827e"   "brightmagenta"))
   (violet     '("#907aa9" "#907aa9"   "magenta"))
   (cyan       '("#56949f" "#56949f"   "brightcyan"))
   (dark-cyan  '("#286983" "#286983"   "cyan"))

   (highlight      violet)
   (vertical-bar   base3)
   (selection      base3)
   (builtin        red)
   (comments       base5)
   (doc-comments   base6)
   (constants      orange)
   (functions      magenta)
   (keywords       blue)
   (methods        magenta)
   (operators      fg-alt)
   (type           cyan)
   (strings        yellow)
   (variables      fg)
   (numbers        orange)
   (region         base3)
   (error          red)
   (warning        yellow)
   (success        cyan)
   (vc-modified    violet)
   (vc-added       cyan)
   (vc-deleted     red)

   (modeline-fg     fg)
   (modeline-fg-alt fg-alt)
   (modeline-bg     base2)
   (modeline-bg-alt base2)
   (modeline-bg-inactive   bg)
   (modeline-bg-inactive-alt bg))

  ;; Face overrides
  (((line-number &override) :foreground base5)
   ((line-number-current-line &override) :foreground fg)
   (cursor :background base4)
   (mode-line :background modeline-bg :foreground modeline-fg)
   (mode-line-inactive :background modeline-bg-inactive :foreground modeline-fg-alt)
   (doom-modeline-bar :background violet)
   (font-lock-comment-face :foreground comments :slant 'italic)
   (minibuffer-prompt :foreground violet)
   (show-paren-match :foreground red :weight 'bold :background base3)))

;;; doom-rose-pine-dawn-theme.el ends here
