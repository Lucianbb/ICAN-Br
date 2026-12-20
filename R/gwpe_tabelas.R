# ---------- configuração ----------
pasta_entrada <- "resultados/retornos"
pasta_saida   <- "resultados/gwpe_tabelas"

if (!dir.exists(pasta_saida)) dir.create(pasta_saida, recursive = TRUE)

# parâmetros (iguais para todos os arquivos)
w    <- 6
qmin <- -10.0
qmax <-  10.0
dq   <-  1.0
qseq <- seq(qmin, qmax, by = dq)   # 21 valores: -10, -9, ..., 10

# carrega a DLL UMA vez
dllname <- "bin/gwpe64.dll"
dyn.load(dllname)

# ---------- função que processa um arquivo ----------
# devolve uma lista com os vetores H e C (um valor para cada q)
processar <- function(fname) {
  data  <- read.table(fname)
  serie <- data$V1
  n     <- length(serie)

  H <- numeric(length(qseq))
  C <- numeric(length(qseq))

  ans <- .C("gwpe",
            as.numeric(H), as.numeric(C), as.numeric(serie),
            as.integer(n), as.integer(w),
            as.numeric(qmin), as.numeric(qmax), as.numeric(dq))

  list(H = ans[[1]], C = ans[[2]])
}

# ---------- loop sobre os arquivos ----------
arquivos <- list.files(pasta_entrada, pattern = "\\.dat$", full.names = TRUE)
cat("Encontrei", length(arquivos), "arquivos .dat\n\n")

# tabelas: uma linha para cada q, uma coluna para cada nome_base
nomes_base <- tools::file_path_sans_ext(basename(arquivos))

tabela_H <- matrix(NA_real_, nrow = length(qseq), ncol = length(arquivos),
                   dimnames = list(NULL, nomes_base))
tabela_C <- tabela_H

for (i in seq_along(arquivos)) {
  arq <- arquivos[i]
  cat(sprintf("[%d/%d] %s\n", i, length(arquivos), basename(arq)))

  tryCatch({
    res <- processar(arq)
    tabela_H[, i] <- res$H
    tabela_C[, i] <- res$C
  },
  error = function(e) message("  ✗ Falhou: ", e$message))
}

dyn.unload(dllname)

# ---------- grava as duas tabelas ----------
tabela_H <- data.frame(q = qseq, tabela_H, check.names = FALSE)
tabela_C <- data.frame(q = qseq, tabela_C, check.names = FALSE)

sufixo <- paste0("_w", w, "_dq", format(dq, nsmall = 1))

saida_H <- file.path(pasta_saida, paste0("tabela_H", sufixo, ".txt"))
saida_C <- file.path(pasta_saida, paste0("tabela_C", sufixo, ".txt"))

write.table(tabela_H, file = saida_H, sep = "\t", row.names = FALSE)
write.table(tabela_C, file = saida_C, sep = "\t", row.names = FALSE)

cat("\nConcluído. Saídas em:", normalizePath(pasta_saida), "\n")
cat(" -", basename(saida_H), "\n")
cat(" -", basename(saida_C), "\n")
