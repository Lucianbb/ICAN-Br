# =============================================================================
# calcular_icanbr.R  -  ICAN-Br (Indice de Commodities Agricolas Nacional - Brasil)
# Indice diario de precos fisicos, base 100 em 03/01/2011, ponderado pelo VBP.
#
# Regras (Capitulos 5 e 6 da tese):
#  - pesos do ano y = media do VBP dos 3 anos anteriores (y-3 a y-1), VBP deflacionado
#    pelo IPCA (R$ bi a precos de set/2026), com piso de 1% e teto de 25% (iterativo);
#  - cesta teorica de quantidades fixas, revisada no ultimo pregao de cada trimestre
#    (sem salto: Q = w * I_t / P_t);
#  - lacunas de ate MAX_LACUNA dias repetem o ultimo preco; datas com algum componente
#    ainda ausente sao descartadas;
#  - suino vivo em dolares = R$ / taxa de venda diaria do BCB (a serie do Cepea nao tem USD).
#
# Entradas (na PASTA_ENTRADA): os 10 arquivos *_01_2011-2026.xlsx do Cepea, Cambio_BCB.xlsx
# e VBP_ICAN-Br_IPCA_2008_2025.csv (VBP anual por commodity, ';' e decimal ',').
# Pacotes: install.packages(c("readxl", "writexl"))
# Uso: ajuste PASTA_ENTRADA e execute  source("R/calcular_icanbr.R", encoding = "UTF-8")   # a partir da raiz do repositorio
# =============================================================================

# ---------------------------- PARAMETROS -------------------------------------
PASTA_ENTRADA   <- "data"                                     # pasta com os arquivos de entrada; use / e nao \
ARQUIVO_SAIDA   <- file.path(PASTA_ENTRADA, "ICAN-Br.xlsx")
ARQUIVO_CAMBIO  <- file.path(PASTA_ENTRADA, "Cambio_BCB.xlsx")
ARQUIVO_VBP     <- file.path(PASTA_ENTRADA, "VBP_ICAN-Br_IPCA_2008_2025.csv")
PADRAO_ARQUIVOS <- "CEPEA.*\\.xlsx?$"        # arquivos das series (ignora maiusculas)
ABA_DADOS       <- 1                         # planilha com os dados (1 = "Plan 1")
COL_DATA        <- 1                         # coluna A
COL_PRECO       <- c(BRL = 2, USD = 3)       # colunas B e C
LINHAS_PULAR    <- 4                         # titulo, linha vazia, "Fonte: Cepea", nomes das colunas
DATA_INICIO     <- as.Date("2011-01-03")
BASE            <- 100
TETO            <- 0.25
PISO            <- 0.01
JANELA_VBP      <- 3                         # anos de VBP na media movel
MAX_LACUNA      <- 5                         # dias uteis consecutivos preenchidos com o ultimo preco
MAX_REPETICAO   <- 5                         # alerta: mais de 5 precos iguais seguidos
LIMITE_VARIACAO <- 0.15                      # alerta: variacao diaria acima de 15%
ABAS_AUXILIARES <- TRUE

# commodity = chave procurada (sem acento, minuscula) no nome do arquivo
CHAVES <- c(Soja = "soja", Boi = "boi", Milho = "milho", Acucar = "acucar",
            Frango = "frango", Cafe = "cafe", Suinos = "suin", Algodao = "algodao",
            Arroz = "arroz", Trigo = "trigo")
commodities <- names(CHAVES)
GRUPOS <- list("Graos e fibras" = c("Soja", "Milho", "Algodao", "Arroz", "Trigo"),
               "Proteinas"      = c("Boi", "Frango", "Suinos"),
               "Cafe e acucar"  = c("Cafe", "Acucar"))

# ---------------------------- FUNCOES AUXILIARES -----------------------------
aviso <- function(fmt, ...) cat(sprintf(fmt, ...), "\n")
sem_acento <- function(x) tolower(iconv(x, to = "ASCII//TRANSLIT"))

para_data <- function(x) {                   # "03/01/2011" ou numero serial do Excel
  x <- trimws(as.character(x))
  d <- as.Date(x, format = "%d/%m/%Y")
  num <- suppressWarnings(as.numeric(x))
  d[is.na(d) & !is.na(num)] <- as.Date(num[is.na(d) & !is.na(num)], origin = "1899-12-30")
  d
}
para_num <- function(x) suppressWarnings(as.numeric(gsub(",", ".", trimws(as.character(x)), fixed = TRUE)))

# Repete o ultimo valor valido por ate 'lim' posicoes consecutivas
locf_limitado <- function(x, lim) {
  preenchido <- rep(FALSE, length(x)); corrida <- 0L; ultimo <- NA_real_
  for (i in seq_along(x)) {
    if (is.na(x[i])) {
      corrida <- corrida + 1L
      if (corrida <= lim && !is.na(ultimo)) { x[i] <- ultimo; preenchido[i] <- TRUE }
    } else { corrida <- 0L; ultimo <- x[i] }
  }
  list(x = x, preenchido = preenchido)
}

ler_serie <- function(arquivo, col_preco) {  # ETAPA 1
  bruto <- readxl::read_excel(arquivo, sheet = ABA_DADOS, col_names = FALSE,
                              skip = LINHAS_PULAR, col_types = "text")
  s <- data.frame(Date  = para_data(bruto[[COL_DATA]]),
                  Preco = para_num(bruto[[col_preco]]))
  s <- s[!is.na(s$Date) & !is.na(s$Preco) & s$Preco > 0, , drop = FALSE]
  s <- s[order(s$Date), , drop = FALSE]
  s <- s[!duplicated(s$Date, fromLast = TRUE), , drop = FALSE]
  s
}

ler_cambio_bcb <- function(arquivo) {        # taxa de venda diaria (data na col. 1, valor na col. 2)
  bruto <- readxl::read_excel(arquivo, col_names = TRUE)
  d <- bruto[[1]]
  d <- if (inherits(d, c("Date", "POSIXct"))) as.Date(d) else para_data(d)
  cb <- data.frame(Date = d, Cambio = para_num(bruto[[2]]))
  cb <- cb[!is.na(cb$Date) & !is.na(cb$Cambio), , drop = FALSE]
  cb[order(cb$Date), , drop = FALSE]
}

calcular_pesos <- function(media, teto = TETO, piso = PISO) {   # ETAPA 2
  bruto <- media / sum(media)                    # passo 2
  fixos <- numeric(0)
  repeat {
    livres <- setdiff(names(bruto), names(fixos))
    resto  <- 1 - sum(fixos)
    w <- c(fixos, bruto[livres] / sum(bruto[livres]) * resto)[names(bruto)]
    ruins <- livres[w[livres] > teto + 1e-12 | w[livres] < piso - 1e-12]
    if (length(ruins) == 0) break
    novos <- setNames(ifelse(w[ruins] > teto, teto, piso), ruins)
    fixos <- c(fixos, novos)
  }
  w
}

# ---------------------------- LEITURA ----------------------------------------
vbp <- read.csv2(ARQUIVO_VBP, row.names = 1, check.names = FALSE, encoding = "UTF-8")
colnames(vbp) <- commodities                     # mesma ordem das colunas do CSV
pesos_em <- function(ano) {                      # media do VBP dos JANELA_VBP anos anteriores
  anos  <- as.character((ano - JANELA_VBP):(ano - 1))
  media <- colMeans(vbp[anos, commodities])      # passo 1
  calcular_pesos(media)
}

arquivos <- list.files(PASTA_ENTRADA, pattern = PADRAO_ARQUIVOS, full.names = TRUE,
                       ignore.case = TRUE)
arquivos <- arquivos[!grepl("cambio", sem_acento(basename(arquivos)))]
if (length(arquivos) == 0) stop("Nenhum arquivo .xlsx encontrado em PASTA_ENTRADA.")
serie_brl <- list(); serie_usd <- list()
for (arq in arquivos) {
  nome <- sem_acento(basename(arq))
  hit  <- commodities[vapply(CHAVES, function(k) grepl(k, nome, fixed = TRUE), logical(1))]
  if (length(hit) != 1)
    stop(sprintf("Nao consegui associar o arquivo '%s' a uma unica commodity.", basename(arq)))
  if (!is.null(serie_brl[[hit]])) next          # copia duplicada
  serie_brl[[hit]] <- ler_serie(arq, COL_PRECO[["BRL"]])
  if (hit != "Suinos") serie_usd[[hit]] <- ler_serie(arq, COL_PRECO[["USD"]])
  aviso("%-7s %s: %d precos em R$, de %s a %s", hit, basename(arq), nrow(serie_brl[[hit]]),
        format(min(serie_brl[[hit]]$Date)), format(max(serie_brl[[hit]]$Date)))
}
faltam <- setdiff(commodities, names(serie_brl))
if (length(faltam) > 0) stop(paste("Faltam arquivos de:", paste(faltam, collapse = ", ")))

# Suino vivo em dolares: R$ / taxa de venda do BCB do dia  (ETAPA 3)
b  <- serie_brl[["Suinos"]]
cb <- ler_cambio_bcb(ARQUIVO_CAMBIO)             # taxa de venda diaria do BCB
fx <- cb$Cambio[match(b$Date, cb$Date)]          # cambio do dia de cada preco do suino
fx <- locf_limitado(fx, MAX_LACUNA)$x            # data sem cambio: repete o anterior
s  <- data.frame(Date = b$Date, Preco = b$Preco / fx)
serie_usd[["Suinos"]] <- s[!is.na(s$Preco), , drop = FALSE]

# ---------------------------- ALINHAMENTO (ETAPA 3) --------------------------
alinhar <- function(series) {
  series <- series[commodities]
  series <- lapply(series, function(s) s[s$Date >= DATA_INICIO, , drop = FALSE])
  inicio <- max(vapply(series, function(s) as.numeric(min(s$Date)), numeric(1)))
  inicio <- max(inicio, as.numeric(DATA_INICIO))
  fim    <- min(vapply(series, function(s) as.numeric(max(s$Date)), numeric(1)))
  list(series = series, inicio = inicio, fim = fim)
}
al_b <- alinhar(serie_brl); al_u <- alinhar(serie_usd)
inicio <- max(al_b$inicio, al_u$inicio); fim <- min(al_b$fim, al_u$fim)
datas  <- sort(unique(do.call(c, c(lapply(al_b$series, function(s) s$Date),
                                   lapply(al_u$series, function(s) s$Date)))))
datas  <- datas[as.numeric(datas) >= inicio & as.numeric(datas) <= fim]
montar <- function(series) {
  P <- do.call(cbind, lapply(series, function(s) s$Preco[match(datas, s$Date)]))
  colnames(P) <- commodities
  for (j in seq_len(ncol(P))) P[, j] <- locf_limitado(P[, j], MAX_LACUNA)$x
  P
}
PB <- montar(al_b$series); PU <- montar(al_u$series)
ok <- complete.cases(PB) & complete.cases(PU)    # descarta datas com componente ausente
aviso("Datas no calendario: %d | descartadas por falta de preco: %d", length(datas), sum(!ok))
descartadas <- datas[!ok]
datas <- datas[ok]; PB <- PB[ok, , drop = FALSE]; PU <- PU[ok, , drop = FALSE]

# ---------------------------- CONTROLE DE QUALIDADE (ETAPA 4) ----------------
alertas_rep <- data.frame(); alertas_var <- data.frame()
for (moeda in c("BRL", "USD")) {
  for (cm in commodities) {
    s <- (if (moeda == "BRL") al_b else al_u)$series[[cm]]
    r   <- rle(s$Preco)                       # blocos de precos iguais
    fim_b <- cumsum(r$lengths)
    ini_b <- fim_b - r$lengths + 1
    longas <- which(r$lengths > MAX_REPETICAO)
    if (length(longas) > 0)
      alertas_rep <- rbind(alertas_rep, data.frame(Commodity = cm, Moeda = moeda,
        Valor = r$values[longas], Inicio = s$Date[ini_b[longas]], Fim = s$Date[fim_b[longas]],
        Registros = r$lengths[longas]))
    v <- s$Preco[-1] / s$Preco[-nrow(s)] - 1  # variacao diaria
    fortes <- which(abs(v) > LIMITE_VARIACAO)
    if (length(fortes) > 0)
      alertas_var <- rbind(alertas_var, data.frame(Commodity = cm, Moeda = moeda,
        Data = s$Date[fortes + 1], Variacao_pct = 100 * v[fortes]))
  }
}
aviso("Alertas: %d de preco parado, %d de salto de preco", nrow(alertas_rep), nrow(alertas_var))

# ---------------------------- NUCLEO DO INDICE (ETAPA 5) ---------------------
calcular_indice <- function(P) {
  n    <- nrow(P)
  ano  <- as.integer(format(datas, "%Y"))
  per  <- ano * 10L + (as.integer(format(datas, "%m")) - 1L) %/% 3L   # trimestre
  idx  <- numeric(n)
  w <- pesos_em(ano[1])
  q <- w * BASE / P[1, ]                    # quantidades teoricas na data-base
  for (t in seq_len(n)) {
    idx[t] <- sum(q * P[t, ])               # nivel do indice no dia t
    if (t < n && per[t + 1] != per[t]) {    # ultimo pregao do trimestre?
      w <- pesos_em(ano[t + 1])
      q <- w * idx[t] / P[t, ]              # novas quantidades, sem salto
    }
  }
  idx
}
idx_brl <- calcular_indice(PB)
idx_usd <- calcular_indice(PU)

# Subindices (mesmas quantidades teoricas do indice, soma por grupo)
calcular_sub <- function(P) {
  n <- nrow(P); ano <- as.integer(format(datas, "%Y"))
  per <- ano * 10L + (as.integer(format(datas, "%m")) - 1L) %/% 3L
  S <- matrix(0, n, length(GRUPOS), dimnames = list(NULL, names(GRUPOS)))
  w <- pesos_em(ano[1]); q <- w * BASE / P[1, ]
  for (t in seq_len(n)) {
    for (g in names(GRUPOS)) S[t, g] <- sum((q * P[t, ])[GRUPOS[[g]]])
    if (t < n && per[t + 1] != per[t]) { w <- pesos_em(ano[t + 1]); q <- w * sum(q * P[t, ]) / P[t, ] }
  }
  S
}

aviso("ICAN-Br (R$): %.1f em %s | ICAN-Br (US$): %.1f", idx_brl[length(idx_brl)],
      format(datas[length(datas)]), idx_usd[length(idx_usd)])

# ---------------------------- SAIDA (ETAPA 6) --------------------------------
salvar_saida <- function(abas, arquivo_saida) {
  pasta <- dirname(arquivo_saida)
  if (!dir.exists(pasta)) dir.create(pasta, recursive = TRUE)
  writexl::write_xlsx(abas, arquivo_saida)
  aviso("Arquivo gravado: %s", arquivo_saida)
  invisible(arquivo_saida)
}
abas <- list("ICAN-Br" = data.frame(Data = format(datas), "ICAN-Br_BRL" = idx_brl,
                                    "ICAN-Br_USD" = idx_usd, check.names = FALSE))
if (ABAS_AUXILIARES) {
  anos <- sort(unique(as.integer(format(datas, "%Y"))))
  abas[["Subindices"]] <- data.frame(Data = format(datas), calcular_sub(PB), check.names = FALSE)
  abas[["Pesos"]]      <- data.frame(Ano = anos, 100 * t(sapply(anos, pesos_em)), check.names = FALSE)
  abas[["Precos_BRL"]] <- data.frame(Data = format(datas), PB)
  abas[["Precos_USD"]] <- data.frame(Data = format(datas), PU)
  abas[["Qualidade"]]  <- data.frame(Datas_calendario = length(datas) + length(descartadas),
                                     Datas_descartadas = length(descartadas),
                                     Primeira_data = format(datas[1]), Ultima_data = format(datas[length(datas)]))
  if (nrow(alertas_rep) > 0) abas[["Alertas_Repeticao"]] <- alertas_rep
  if (nrow(alertas_var) > 0) abas[["Alertas_Variacao"]]  <- alertas_var
  abas[["Parametros"]] <- data.frame(Parametro = c("DATA_INICIO", "BASE", "TETO", "PISO", "JANELA_VBP",
      "MAX_LACUNA", "MAX_REPETICAO", "LIMITE_VARIACAO"),
      Valor = c(format(DATA_INICIO), BASE, TETO, PISO, JANELA_VBP, MAX_LACUNA, MAX_REPETICAO, LIMITE_VARIACAO))
}
salvar_saida(abas, ARQUIVO_SAIDA)
