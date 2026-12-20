# ============================================================
# MFDFA em lote + Tabela 2 (Stosic, Nejad & Stosic 2020)
# Figuras individuais SEM curva teórica + figura combinada
# ============================================================

# -------- 0. PACOTES --------
if (!requireNamespace("openxlsx", quietly = TRUE))
  stop("Instale 'openxlsx': install.packages('openxlsx')")
library(openxlsx)
if (!requireNamespace("ragg", quietly = TRUE))
  message("Sugestão: install.packages('ragg')")

# -------- 1. CONFIGURAÇÕES --------
input_dir  <- "resultados/retornos"
output_dir <- "resultados/mfdfa"
dllname    <- "bin/mfdfa64.dll"

file_pattern     <- "\\.(txt|dat)$"
a_param          <- 0.75
n_shuffle        <- 0
group_sep        <- "_"
group_suffix     <- c("USD", "BRL")
plot_theoretical <- FALSE   # FALSE = sem curva vermelha (padrão pedido)

# -------- 2. PASTAS --------
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
fig_dir <- file.path(output_dir, "figures")
tab_dir <- file.path(output_dir, "tables")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
cat("fig_dir:", normalizePath(fig_dir, mustWork = FALSE), "\n")

# -------- 3. ARQUIVOS --------
files <- list.files(input_dir, pattern = file_pattern, full.names = TRUE)
if (!length(files)) stop("Nenhum arquivo em: ", input_dir)
cat("Arquivos:", length(files), "\n")

# -------- 4. INICIALIZAÇÃO DEFENSIVA --------
table2_all   <- data.frame()
shuf_all     <- data.frame()
results_list <- list()

# -------- 5. DLL --------
dll_loaded <- function(path) {
  any(normalizePath(names(getLoadedDLLs()), mustWork = FALSE) ==
      normalizePath(path,            mustWork = FALSE))
}
if (!file.exists(dllname)) stop("DLL não encontrada: ", dllname)
if (!dll_loaded(dllname)) {
  ok <- tryCatch({ dyn.load(dllname); TRUE },
                 error = function(e) {
                   message("Falha ao carregar DLL: ", conditionMessage(e))
                   FALSE })
  if (!ok) stop("Abortando: DLL não carregada.")
}

# -------- 6. PARÂMETROS MFDFA --------
MAX_BOX <- 200L; MAXQ <- 201L
qmin <- -10.000001; qmax <- 10.0; dq <- 0.1
qseq <- seq(qmin, qmax, by = dq); nq <- length(qseq)
nfit <- 1L; sw <- 0L; minseg <- 4L; boxratio <- 2^(1/8)

# ============================================================
# 7. NÚCLEO MFDFA (retorna maxseg)
# ============================================================
mfdfa_core <- function(data) {
  data  <- as.numeric(data); data <- data[is.finite(data)]
  total <- length(data)
  if (total < 16L) stop("série curta (n = ", total, ")")
  H <- numeric(nq); tau <- numeric(nq); f <- numeric(nq); alpha <- numeric(nq)
  dmse <- as.numeric(matrix(0, nrow = MAXQ, ncol = MAX_BOX))
  rs <- integer(MAX_BOX); nrs <- 0L
  maxseg <- as.integer(total / 4)
  t0 <- Sys.time()
  ans <- .C("mfdfa_calc",
            as.numeric(data), as.integer(total),
            as.numeric(H), as.numeric(tau), as.numeric(f), as.numeric(alpha),
            as.numeric(dmse), as.integer(rs), as.integer(nrs),
            as.numeric(qmin), as.numeric(qmax), as.numeric(dq),
            as.integer(minseg), as.integer(maxseg), as.numeric(boxratio),
            as.integer(nfit), as.integer(sw))
  t1 <- Sys.time()
  list(H = ans[[3]], tau = ans[[4]], f = ans[[5]], alpha = ans[[6]],
       dmse = ans[[7]], rs = ans[[8]], nr = ans[[9]],
       time = as.numeric(difftime(t1, t0, units = "secs")),
       n = total, maxseg = maxseg)
}

# ============================================================
# 8. TABELA 2 (α₀, W, r, H₂)
# ============================================================
fit_spectrum_params <- function(alpha, f) {
  ok <- is.finite(alpha) & is.finite(f)
  alpha <- alpha[ok]; f <- f[ok]
  out_na <- c(alpha_0 = NA_real_, W = NA_real_, r = NA_real_,
              alpha_min = NA_real_, alpha_max = NA_real_, R2 = NA_real_)
  if (length(alpha) < 5L) return(out_na)
  fit <- tryCatch(lm(f ~ poly(alpha, 4, raw = TRUE)),
                  error = function(e) NULL)
  if (is.null(fit)) return(out_na)
  cf <- coef(fit)
  if (anyNA(cf) || length(cf) < 5L) return(out_na)
  arange <- range(alpha); marg <- 0.5 * diff(arange)
  droots <- tryCatch(polyroot(c(cf[2], 2*cf[3], 3*cf[4], 4*cf[5])),
                     error = function(e) complex(0))
  dreal <- Re(droots[abs(Im(droots)) < 1e-8])
  dreal <- dreal[dreal >= arange[1]-marg & dreal <= arange[2]+marg]
  if (!length(dreal)) {
    alpha_0 <- alpha[which.max(f)]
  } else {
    f_at <- cf[1] + cf[2]*dreal + cf[3]*dreal^2 + cf[4]*dreal^3 + cf[5]*dreal^4
    alpha_0 <- dreal[which.max(f_at)]
  }
  froots <- tryCatch(polyroot(cf), error = function(e) complex(0))
  freal  <- Re(froots[abs(Im(froots)) < 1e-8])
  freal  <- freal[freal >= arange[1]-2*marg & freal <= arange[2]+2*marg]
  if (length(freal) >= 2L) {
    below <- freal[freal < alpha_0]; above <- freal[freal > alpha_0]
    if (length(below) && length(above)) {
      amin <- max(below); amax <- min(above)
    } else { amin <- min(freal); amax <- max(freal) }
  } else {
    idx <- f > 0; amin <- min(alpha[idx]); amax <- max(alpha[idx])
  }
  W <- amax - amin
  r <- (amax + amin - 2*alpha_0) / W
  c(alpha_0 = alpha_0, W = W, r = r, alpha_min = amin, alpha_max = amax,
    R2 = summary(fit)$r.squared)
}
compute_table2 <- function(res) {
  sp <- fit_spectrum_params(res$alpha, res$f)
  list(alpha_0 = sp["alpha_0"], W = sp["W"], r = sp["r"],
       H_2 = res$H[which.min(abs(qseq - 2))],
       alpha_min = sp["alpha_min"], alpha_max = sp["alpha_max"],
       R2 = sp["R2"])
}

# ============================================================
# 9. SHUFFLE
# ============================================================
shuffle_analysis <- function(data, n) {
  if (n <= 0L) return(NULL)
  m <- matrix(NA_real_, n, 4,
              dimnames = list(NULL, c("alpha_0","W","r","H_2")))
  for (s in seq_len(n)) {
    cat("  shuffle", s, "/", n, "\r")
    p2 <- compute_table2(mfdfa_core(sample(data)))
    m[s, ] <- c(p2$alpha_0, p2$W, p2$r, p2$H_2)
  }
  cat("\n")
  list(mean = colMeans(m, na.rm = TRUE),
       sd   = apply(m, 2, sd, na.rm = TRUE), all = m)
}

# ============================================================
# 10. CURVA TEÓRICA (usada só no Excel, não no gráfico)
# ============================================================
theoretical_binomial <- function(a, q) {
  b <- 1 - a
  tau <- -log2(a^q + b^q)
  h   <- ifelse(q == 0, -(log(a)+log(b))/(2*log(2)), (tau+1)/q)
  al  <- -(a^q*log(a) + b^q*log(b)) / ((a^q + b^q)*log(2))
  f   <- q*al - tau
  data.frame(q = q, H_theo = h, tau_theo = tau,
             alpha_theo = al, f_theo = f)
}

# ============================================================
# 11. PNG ROBUSTO
# ============================================================
save_png_safe <- function(path, plot_fn,
                          width = 1400, height = 1100, res = 130) {
  if (file.exists(path)) try(file.remove(path), silent = TRUE)

  backends <- list()
  if (requireNamespace("ragg", quietly = TRUE)) {
    backends$ragg <- function() {
      ragg::agg_png(path, width = width, height = height,
                    res = res, background = "white")
      plot_fn()
    }
  }
  if (isTRUE(capabilities("cairo"))) {
    backends$cairo <- function() {
      grDevices::png(path, width = width, height = height, res = res,
                     bg = "white", type = "cairo")
      plot_fn()
    }
  }
  backends$base <- function() {
    grDevices::png(path, width = width, height = height, res = res,
                   bg = "white")
    plot_fn()
  }

  for (nm in names(backends)) {
    err <- NULL
    tryCatch({
      backends[[nm]]()
    }, error = function(e) err <<- e,
       finally = { while (dev.cur() > 1) try(dev.off(), silent = TRUE) })
    if (is.null(err) && file.exists(path) && file.size(path) > 1000) {
      cat(sprintf("  Figura: %s (%.1f KB, %s)\n",
                  basename(path), file.size(path) / 1024, nm))
      return(invisible(TRUE))
    }
    if (!is.null(err))
      cat(sprintf("  [%s falhou: %s]\n", nm, conditionMessage(err)))
  }
  invisible(FALSE)
}

# ============================================================
# 12. RÓTULOS CURTOS (para legendas)
# ============================================================
shorten_label <- function(bn, max_len = 22) {
  x    <- sub("^\\d+\\.\\s*", "", bn)                 # remove "1. "
  base <- sub(" e .*", "", x)
  base <- sub("_\\d{2}_\\d{4}-\\d{4}", "", base)      # remove "_07_2010-2026"
  base <- sub("_(BRL|USD)$", "", base)                # remove moeda original
  m <- regmatches(x, regexpr("transformado_(BRL|USD)", x))
  if (length(m) > 0) {
    target <- sub("transformado_", "", m)
    x <- paste0(base, "_", target)
  } else {
    x <- base
  }
  if (nchar(x) > max_len) x <- paste0(substr(x, 1, max_len - 3), "...")
  x
}

# ============================================================
# 13. LOOP PRINCIPAL
# ============================================================
for (fname in files) {
  bn <- tools::file_path_sans_ext(basename(fname))
  cat("\n=== ", bn, " ===\n")

  tryCatch({

    data <- as.numeric(unlist(read.table(fname)))
    data <- data[is.finite(data)]

    res <- mfdfa_core(data)
    cat("  tempo:", sprintf("%.2f s", res$time), "\n")

    ## Tabela 2
    p2 <- compute_table2(res)
    t2 <- data.frame(
      File = bn,
      alpha_0 = as.numeric(p2$alpha_0), W = as.numeric(p2$W),
      r = as.numeric(p2$r), H_2 = as.numeric(p2$H_2),
      alpha_min = as.numeric(p2$alpha_min),
      alpha_max = as.numeric(p2$alpha_max),
      R2_fit = as.numeric(p2$R2))
    table2_all <- rbind(table2_all, t2)
    cat(sprintf("  α₀=%.4f  W=%.4f  r=%+.4f  H₂=%.4f\n",
                p2$alpha_0, p2$W, p2$r, p2$H_2))

    sh   <- shuffle_analysis(data, n_shuffle)
    theo <- theoretical_binomial(a_param, qseq)

    ## ---- Excel por série ----
    wb <- createWorkbook()
    addWorksheet(wb, "Table2"); writeData(wb, "Table2", t2)
    if (!is.null(sh)) {
      sh_df <- data.frame(File = bn,
        alpha_0_mean = sh$mean["alpha_0"], alpha_0_sd = sh$sd["alpha_0"],
        W_mean = sh$mean["W"], W_sd = sh$sd["W"],
        r_mean = sh$mean["r"], r_sd = sh$sd["r"],
        H_2_mean = sh$mean["H_2"], H_2_sd = sh$sd["H_2"])
      addWorksheet(wb, "Table2_Shuffled"); writeData(wb, "Table2_Shuffled", sh_df)
      src <- if (abs(p2$W - sh$mean["W"]) < 0.05 * p2$W)
               "PDF ampla" else
             if (sh$mean["W"] < 0.5 * p2$W) "Correlações" else "Ambos"
      addWorksheet(wb, "Multifractality_Source")
      writeData(wb, "Multifractality_Source",
        data.frame(File = bn, W_orig = p2$W,
                   W_shuf = sh$mean["W"], source = src))
      shuf_all <- rbind(shuf_all, sh_df)
    }
    addWorksheet(wb, "Parameters")
    writeData(wb, "Parameters", data.frame(
      q = qseq, H_est = res$H, H_theo = theo$H_theo,
      tau_est = res$tau, tau_theo = theo$tau_theo,
      alpha_est = res$alpha, alpha_theo = theo$alpha_theo,
      f_est = res$f, f_theo = theo$f_theo))
    if (res$nr > 0L) {
      nr <- res$nr
      Fmat <- matrix(NA_real_, nr, nq)
      for (j in seq_len(nq)) {
        idx <- ((j-1L)*MAX_BOX + 1L):((j-1L)*MAX_BOX + nr)
        idx <- idx[idx <= length(res$dmse)]
        Fmat[seq_along(idx), j] <- res$dmse[idx]
      }
      colnames(Fmat) <- sprintf("q_%g", qseq)
      addWorksheet(wb, "F_qs")
      writeData(wb, "F_qs",
        data.frame(s = res$rs[1:nr], Fmat, check.names = FALSE))
    }
    addWorksheet(wb, "Summary"); writeData(wb, "Summary", t2)
    addWorksheet(wb, "Config"); writeData(wb, "Config", data.frame(
      Parametro = c("a","qmin","qmax","dq","nfit","sw",
                    "minseg","maxseg","boxratio","n_shuffle",
                    "plot_theoretical"),
      Valor = c(a_param, qmin, qmax, dq, nfit, sw,
                minseg, res$maxseg, boxratio, n_shuffle,
                as.integer(plot_theoretical))))
    xlsx_single <- file.path(tab_dir, paste0(bn, "_mfdfa.xlsx"))
    saveWorkbook(wb, xlsx_single, overwrite = TRUE)
    cat("  Excel:", basename(xlsx_single), "\n")

    ## ---- Figura individual SEM curva vermelha ----
    nr     <- res$nr
    s_vals <- res$rs[seq_len(nr)]
    d      <- res$dmse
    d_pos  <- d[d > 0]; if (!length(d_pos)) d_pos <- 1e-10
    y_lo   <- log10(min(d_pos, na.rm = TRUE))
    y_hi   <- log10(max(d,       na.rm = TRUE))
    if (!is.finite(y_lo) || !is.finite(y_hi) || y_lo >= y_hi) {
      y_lo <- -10; y_hi <- 1
    }
    a_ok  <- is.finite(res$alpha) & is.finite(res$f)
    th_ok <- is.finite(theo$alpha_theo) & is.finite(theo$f_theo)

    save_png_safe(
      file.path(fig_dir, paste0(bn, "_mfdfa.png")),
      function() {
        par(mfrow = c(2,2), mar = c(4.5, 4.5, 2.5, 1))

        plot(qseq, res$tau, main = "Rényi exponent",
             cex.lab = 1.4, cex.axis = 1.3, xlab = "q",
             ylab = expression(tau(q)))

        plot(log10(s_vals), log10(d[seq_len(nr)]),
             main = "Fluctuation", cex.lab = 1.4, cex.axis = 1.3,
             xlab = "log(s)", ylab = "logF(s)", ylim = c(y_lo, y_hi))
        if (nq > 1L) for (i in 2:nq) {
          idx <- ((i-1L)*MAX_BOX + 1L):((i-1L)*MAX_BOX + nr)
          ok  <- idx <= length(d)
          if (any(ok) && any(d[idx[ok]] > 0))
            points(log10(s_vals[ok]), log10(d[idx[ok]]),
                   col = i, pch = 1)
        }

        ## painel 3 SEM curva vermelha
        plot(res$alpha[a_ok], res$f[a_ok],
             main = "Multifractal spectrum",
             cex.lab = 1.4, cex.axis = 1.3, col = 4,
             xlab = expression(alpha), ylab = expression(f(alpha)))
        ## (curva vermelha opcional, controlada pela flag)
        if (isTRUE(plot_theoretical) && any(th_ok))
          lines(theo$alpha_theo[th_ok], theo$f_theo[th_ok],
                col = 2, lwd = 2)

        plot(qseq, res$H, main = "Generalized Hurst exponent",
             cex.lab = 1.4, cex.axis = 1.3, xlab = "q", ylab = "H(q)")
      }
    )

    ## ---- Guarda para a figura combinada ----
    results_list[[bn]] <- list(
      res   = res,
      p2    = p2,
      short = shorten_label(bn),
      full  = bn
    )

  }, error = function(e) {
    warning("Falha em '", bn, "': ", conditionMessage(e),
            " — série omitida.")
  })
}

# ============================================================
# 14. DLL OFF
# ============================================================
try(dyn.unload(dllname), silent = TRUE)

# ============================================================
# 15. FIGURA COMBINADA (todos os arquivos sobrepostos)
# ============================================================
cat("\n=== Figura combinada ===\n")
if (length(results_list) >= 1L) {

  ## paleta de cores distinta por arquivo
  cols <- if (length(results_list) <= 8L) {
    c("blue", "red", "green4", "orange", "purple", "brown", "cyan", "magenta")
  } else {
    grDevices::hcl.colors(length(results_list), "Dark 3")
  }
  cols <- cols[seq_along(results_list)]
  names(cols) <- names(results_list)

  save_png_safe(
    file.path(fig_dir, "ALL_combined_mfdfa.png"),
    function() {
      par(mfrow = c(2,2), mar = c(4.5, 4.5, 2.5, 1))

      ## ----- painel 1: τ(q) -----
      tau_r <- range(unlist(lapply(results_list, function(r) r$res$tau)),
                     na.rm = TRUE)
      plot(NA, xlim = range(qseq), ylim = tau_r,
           main = "Rényi exponent", xlab = "q", ylab = expression(tau(q)),
           cex.lab = 1.4, cex.axis = 1.3)
      for (i in seq_along(results_list))
        lines(qseq, results_list[[i]]$res$tau, col = cols[i], lwd = 2)
      legend("topleft", legend = sapply(results_list, function(r) r$short),
             col = cols, lwd = 2, cex = 0.75, bg = "white")

      ## ----- painel 2: Fluctuation (leque + q=2 em destaque) -----
      x_all <- unlist(lapply(results_list, function(r)
        log10(r$res$rs[seq_len(r$res$nr)])))
      y_all <- unlist(lapply(results_list, function(r) {
        d <- r$res$dmse; log10(d[d > 0])
      }))
      plot(NA,
           xlim = range(x_all, na.rm = TRUE),
           ylim = range(y_all, na.rm = TRUE),
           main = "Fluctuation", xlab = "log(s)", ylab = "logF(s)",
           cex.lab = 1.4, cex.axis = 1.3)

      q2_idx <- which.min(abs(qseq - 2))
      for (i in seq_along(results_list)) {
        r  <- results_list[[i]]$res
        nr <- r$nr
        s  <- r$rs[seq_len(nr)]
        d  <- r$dmse
        ## leque: todas as q em cor esmaecida
        for (j in seq_len(nq)) {
          idx <- ((j-1L)*MAX_BOX + 1L):((j-1L)*MAX_BOX + nr)
          ok  <- idx <= length(d) & d[idx] > 0
          if (any(ok))
            lines(log10(s[ok]), log10(d[idx[ok]]),
                  col = adjustcolor(cols[i], alpha.f = 0.15), lwd = 0.5)
        }
        ## q = 2 em destaque
        idx <- ((q2_idx-1L)*MAX_BOX + 1L):((q2_idx-1L)*MAX_BOX + nr)
        ok  <- idx <= length(d) & d[idx] > 0
        if (any(ok))
          lines(log10(s[ok]), log10(d[idx[ok]]), col = cols[i], lwd = 2)
      }
      legend("bottomright", legend = sapply(results_list, function(r) r$short),
             col = cols, lwd = 2, cex = 0.75, bg = "white")

      ## ----- painel 3: f(α) -----
      a_all <- unlist(lapply(results_list, function(r) r$res$alpha))
      f_all <- unlist(lapply(results_list, function(r) r$res$f))
      plot(NA,
           xlim = range(a_all, na.rm = TRUE),
           ylim = range(f_all, na.rm = TRUE),
           main = "Multifractal spectrum",
           xlab = expression(alpha), ylab = expression(f(alpha)),
           cex.lab = 1.4, cex.axis = 1.3)
      for (i in seq_along(results_list)) {
        r  <- results_list[[i]]$res
        ok <- is.finite(r$alpha) & is.finite(r$f)
        lines(r$alpha[ok], r$f[ok], col = cols[i], lwd = 2)
      }
      legend("topright", legend = sapply(results_list, function(r) r$short),
             col = cols, lwd = 2, cex = 0.75, bg = "white")

      ## ----- painel 4: H(q) -----
      H_all <- unlist(lapply(results_list, function(r) r$res$H))
      plot(NA, xlim = range(qseq), ylim = range(H_all, na.rm = TRUE),
           main = "Generalized Hurst exponent",
           xlab = "q", ylab = "H(q)",
           cex.lab = 1.4, cex.axis = 1.3)
      for (i in seq_along(results_list))
        lines(qseq, results_list[[i]]$res$H, col = cols[i], lwd = 2)
      legend("topright", legend = sapply(results_list, function(r) r$short),
             col = cols, lwd = 2, cex = 0.75, bg = "white")
    }
  )

} else {
  cat("  (figura combinada não gerada: nenhuma série processada)\n")
}

# ============================================================
# 16. EXCEL CONSOLIDADO
# ============================================================
if (!exists("table2_all")) table2_all <- data.frame()
if (!exists("shuf_all"))   shuf_all   <- data.frame()

cat("\n>>> Séries processadas:", nrow(table2_all),
    "de", length(files), "\n")

if (nrow(table2_all) == 0L) {
  warning("Nenhuma série processada — Excel consolidado não será gerado.")
} else {
  tryCatch({
    wb <- createWorkbook()
    addWorksheet(wb, "Table2"); writeData(wb, "Table2", table2_all)
    try({
      parts  <- strsplit(table2_all$File, group_sep, fixed = TRUE)
      name   <- vapply(parts, function(x) paste(head(x,-1), collapse = group_sep), "")
      suffix <- vapply(parts, function(x) tail(x, 1), "")
      if (all(suffix %in% group_suffix) && length(unique(suffix)) >= 2L) {
        wide <- data.frame(Commodity = unique(name))
        for (suf in group_suffix) {
          sub <- table2_all[suffix == suf, ]; sub$name <- name[suffix == suf]
          m <- match(wide$Commodity, sub$name)
          for (p in c("alpha_0","W","r","H_2"))
            wide[[paste0(suf, "_", p)]] <- sub[[p]][m]
        }
        addWorksheet(wb, "Table2_wide"); writeData(wb, "Table2_wide", wide)
      }
    }, silent = TRUE)
    if (nrow(shuf_all) > 0L) {
      addWorksheet(wb, "Table2_Shuffled"); writeData(wb, "Table2_Shuffled", shuf_all)
    }
    out_xlsx <- file.path(output_dir, "Table2_all_commodities.xlsx")
    saveWorkbook(wb, out_xlsx, overwrite = TRUE)
    cat(">>> Excel consolidado:", normalizePath(out_xlsx), "\n")
  }, error = function(e) {
    warning("saveWorkbook falhou: ", conditionMessage(e))
    write.csv(table2_all,
              file.path(output_dir, "Table2_all_commodities.csv"),
              row.names = FALSE)
  })
  write.csv(table2_all, file.path(output_dir, "Table2.csv"), row.names = FALSE)
}

# ============================================================
# 17. DIAGNÓSTICO FINAL
# ============================================================
cat("\n=== Figuras em", fig_dir, "===\n")
if (dir.exists(fig_dir)) {
  figs <- list.files(fig_dir, pattern = "\\.(png|pdf)$", full.names = TRUE)
  if (!length(figs)) cat("  (nenhuma)\n")
  else {
    info <- file.info(figs)
    for (i in seq_along(figs))
      cat(sprintf("  %-40s %8.1f KB  %s\n",
                  basename(figs[i]), info$size[i] / 1024,
                  format(info$mtime[i], "%Y-%m-%d %H:%M:%S")))
  }
}
cat("\n=== Concluído ===\n")
