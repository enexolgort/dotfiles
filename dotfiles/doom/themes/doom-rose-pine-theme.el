;;; doom-rose-pine-theme.el --- Rosé Pine for Doom -*- lexical-binding: t; no-byte-compile: t; -*-
;;
;; doom-themes has no Rosé Pine; this maps its main palette onto doom-themes'
;; slots. Palette: https://rosepinetheme.com/palette

(require 'doom-themes)

(def-doom-theme doom-rose-pine
  "Rosé Pine (main) for Doom."

  ;; name        default    256        16
  ((bg         '("#191724" "black"     "black"))
   (fg         '("#e0def4" "#e0def4"   "brightwhite"))
   (bg-alt     '("#1f1d2e" "black"     "black"))
   (fg-alt     '("#908caa" "#908caa"   "white"))

   (base0      '("#12101b" "black"     "black"))
   (base1      '("#1f1d2e" "#1f1d2e"   "brightblack"))
   (base2      '("#21202e" "#21202e"   "brightblack"))
   (base3      '("#26233a" "#26233a"   "brightblack"))
   (base4      '("#403d52" "#403d52"   "brightblack"))
   (base5      '("#524f67" "#524f67"   "brightblack"))
   (base6      '("#6e6a86" "#6e6a86"   "brightblack"))
   (base7      '("#908caa" "#908caa"   "brightblack"))
   (base8      '("#e0def4" "#e0def4"   "white"))

   (grey       base6)
   (red        '("#eb6f92" "#eb6f92"   "red"))
   (orange     '("#ea9a97" "#ea9a97"   "brightred"))
   (green      '("#9ccfd8" "#9ccfd8"   "green"))
   (teal       '("#9ccfd8" "#9ccfd8"   "brightgreen"))
   (yellow     '("#f6c177" "#f6c177"   "yellow"))
   (blue       '("#31748f" "#31748f"   "brightblue"))
   (dark-blue  '("#286983" "#286983"   "blue"))
   (magenta    '("#ebbcba" "#ebbcba"   "brightmagenta"))
   (violet     '("#c4a7e7" "#c4a7e7"   "magenta"))
   (cyan       '("#9ccfd8" "#9ccfd8"   "brightcyan"))
   (dark-cyan  '("#56949f" "#56949f"   "cyan"))

   (highlight      violet)
   (vertical-bar   base0)
   (selection      base4)
   (builtin        red)
   (comments       base6)
   (doc-comments   base7)
   (constants      orange)
   (functions      magenta)
   (keywords       blue)
   (methods        magenta)
   (operators      fg-alt)
   (type           cyan)
   (strings        yellow)
   (variables      fg)
   (numbers        orange)
   (region         base4)
   (error          red)
   (warning        yellow)
   (success        cyan)
   (vc-modified    violet)
   (vc-added       cyan)
   (vc-deleted     red)

   (modeline-fg     fg)
   (modeline-fg-alt fg-alt)
   (modeline-bg     bg-alt)
   (modeline-bg-alt bg-alt)
   (modeline-bg-inactive   bg)
   (modeline-bg-inactive-alt bg))

  ;; Face overrides
  (((line-number &override) :foreground base5)
   ((line-number-current-line &override) :foreground fg)
   (cursor :background base5)
   (mode-line :background modeline-bg :foreground modeline-fg)
   (mode-line-inactive :background modeline-bg-inactive :foreground modeline-fg-alt)
   (doom-modeline-bar :background violet)
   (font-lock-comment-face :foreground comments :slant 'italic)
   (minibuffer-prompt :foreground violet)
   (show-paren-match :foreground red :weight 'bold :background base4)))

;;; doom-rose-pine-theme.el ends here
