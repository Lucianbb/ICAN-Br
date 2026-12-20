# library("scatterplot3d")

# ---------- configuração ----------
pasta_entrada <- "resultados/retornos"
pasta_saida   <- "resultados/gwpe"

if (!dir.exists(pasta_saida)) dir.create(pasta_saida, recursive = TRUE)

# parâmetros (iguais para todos os arquivos)
w    <- 6
qmin <- -10.0
qmax <-  10.0
dq   <-  0.1
qseq <- seq(qmin, qmax, by = dq)

# carrega a DLL UMA vez
dllname <- "bin/gwpe64.dll"
dyn.load(dllname)
on.exit(dyn.unload(dllname), add = TRUE)   # descarrega ao terminar

# ---------- função que processa um arquivo ----------
processar <- function(fname) {
  data <- read.table(fname)
  seq  <- data$V1
  n    <- length(seq)
  
  H <- numeric(length(qseq))
  C <- numeric(length(qseq))
  
  ans <- .C("gwpe",
            as.numeric(H), as.numeric(C), as.numeric(seq),
            as.integer(n), as.integer(w),
            as.numeric(qmin), as.numeric(qmax), as.numeric(dq))
  
  H <- ans[[1]]
  C <- ans[[2]]
  
  dados_plot <- data.frame(H = H, C = C, q = qseq)
  
  # nome do arquivo de saída
  nome_base <- tools::file_path_sans_ext(basename(fname))
  sufixo    <- paste0("_w", w, "_dq", format(dq, nsmall = 1))
  saida_txt <- file.path(pasta_saida,
                         paste0("dados_grafico_", nome_base, sufixo, ".txt"))
  
  write.table(dados_plot, file = saida_txt, sep = "\t", row.names = FALSE)
  
  # ---- opcional: salvar o gráfico 3D como PNG ----
  # png(file.path(pasta_saida, paste0(nome_base, ".png")),
  #     width = 800, height = 800)
  # scatterplot3d(H, C, qseq, zlab = "q", pch = 16, color = "steelblue")
  # dev.off()
  
  invisible(saida_txt)
}

# ---------- loop sobre os arquivos ----------
arquivos <- list.files(pasta_entrada, pattern = "\\.dat$", full.names = TRUE)
cat("Encontrei", length(arquivos), "arquivos .dat\n\n")

for (i in seq_along(arquivos)) {
  arq <- arquivos[i]
  cat(sprintf("[%d/%d] %s\n", i, length(arquivos), basename(arq)))
  
  tryCatch(
    processar(arq),
    error = function(e) message("  ✗ Falhou: ", e$message)
  )
}

cat("\nConcluído. Saídas em:", normalizePath(pasta_saida), "\n")
