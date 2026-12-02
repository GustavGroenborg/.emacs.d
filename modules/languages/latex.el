;; LaTeX related setup

(defun my/resolve-tex-master ()
  "Set `TeX-master' from `TEX_MASTER' env var, nearest `master.tex', or warn."
  (let* ((env-master (getenv "TEX_MASTER"))
         (dominating-dir (when buffer-file-name
                           (locate-dominating-file buffer-file-name "master.tex")))
         (found-master (cond
                        ;; 1. Priority: Environment variable (e.g. from flake.nix devShell)
                        ((and env-master (not (string-empty-p env-master)))
                         (expand-file-name env-master))
                        ;; 2. Fallback: Nearest master.tex walking up directories
                        (dominating-dir
                         (expand-file-name "master.tex" dominating-dir))
                        (t nil))))
    (if (and found-master (file-exists-p found-master))
        ;; AUCTeX expects TeX-master without the .tex extension (or `t` if self)
        (if (and buffer-file-name (file-equal-p found-master buffer-file-name))
            (setq-local TeX-master t)
          (setq-local TeX-master (file-name-sans-extension found-master)))
      ;; 3. Neither found: issue a warning and fall back to AUCTeX default
      (display-warning 'auctex
                       "TEX_MASTER not set and no master.tex found; using default TeX-master behavior."
                       :warning))))

(use-package auctex
  :straight t
  :defer t
  :init
  (setq TeX-command-default "LaTeX") ; Default to pdflatex
  (setq TeX-output-dir "build")
  (setq TeX-save-query nil)
  :hook (LaTeX-mode . (lambda ()
			(my/resolve-tex-master)
                        (turn-on-reftex)   ; Enable bibliography support
                        (auto-fill-mode)   ; Soft wrap text
                        (TeX-PDF-mode 1)   ; Double-check PDF mode is on
			(add-hook 'after-save-hook
			      (lambda () (TeX-command "LaTeX" 'TeX-master-file -1))
			      nil t)))
  :config
  (require 'tex)

  (setq TeX-view-program-list '(("System Default" "xdg-open %o")))
  (setq TeX-view-program-selection '((output-pdf "System Default")))
  (setq TeX-command-list
        (append 
         (list 
          '("LaTeX" 
            "latexmk -pdf -outdir=build -file-line-error -interaction=nonstopmode %t"
            TeX-run-TeX nil t :help "Run pdflatex into build dir")
          
          ;; --output-directory tells it where to write the .bbl file
          '("Biber" 
	    "biber build/master"
            TeX-run-Biber nil t :help "Run Biber in build dir"))
         
         ;; Keep the rest of the commands, removing old LaTeX/Biber entries
         (cl-remove-if (lambda (x) (member (car x) '("LaTeX" "Biber"))) TeX-command-list)))

  (advice-add 'TeX-command-master :before
              (lambda (&rest _)
		(let* ((master-dir (file-name-directory (expand-file-name (TeX-master-file))))
		       (dir (expand-file-name "build" master-dir)))
		  (unless (file-exists-p dir)
		    (make-directory dir t)))))
  
  ;; Force use of texlab
  (with-eval-after-load 'eglot
    (add-to-list 'eglot-server-programs
                 '((latex-mode tex-mode context-mode) . ("texlab")))))

(use-package flyspell
  :defer t
  :hook
  (LaTeX-mode . flyspell-mode)
  :config
  (setq ispell-program-name "aspell")
  (setq ispell-dictionary "en_GB")
  (setq ispell-parser 'tex))

(provide 'languages/latex)
