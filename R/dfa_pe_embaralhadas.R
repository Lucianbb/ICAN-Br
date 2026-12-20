# Expoente alfa do DFA (ordem de destendencia = ordem)
dfa_alpha <- function(x, ordem = 1, escalas = NULL) {
  n <- length(x); y <- cumsum(x - mean(x))
  if (is.null(escalas))
    escalas <- unique(round(exp(seq(log(10), log(n %/% 10), length.out = 20))))
  Fs <- sapply(escalas, function(s) {
    ns <- n %/% s
    res <- vapply(seq_len(ns), function(v) {
      i <- ((v - 1) * s + 1):(v * s); t <- seq_len(s)
      mean(residuals(lm(y[i] ~ poly(t, ordem, raw = TRUE)))^2)
    }, numeric(1))
    sqrt(mean(res))
  })
  unname(coef(lm(log(Fs) ~ log(escalas)))[2])
}

# Entropia de permutacao normalizada (Bandt-Pompe)
perm_entropy <- function(x, m = 4, tau = 1) {
  n <- length(x) - (m - 1) * tau
  M <- sapply(seq_len(m), function(j) x[((j - 1) * tau + 1):((j - 1) * tau + n)])
  cod <- apply(M, 1, function(v) paste(order(v), collapse = ""))
  p <- as.numeric(table(cod)) / n
  -sum(p * log(p)) / log(factorial(m))
}

# Teste por series substitutas embaralhadas
teste_substitutos <- function(x, estat, B = 999) {
  obs <- estat(x); sim <- replicate(B, estat(sample(x)))
  p <- (1 + sum(abs(sim - mean(sim)) >= abs(obs - mean(sim)))) / (B + 1)
  list(obs = obs, media = mean(sim),
       ic95 = quantile(sim, c(0.025, 0.975)), p = p)
}
