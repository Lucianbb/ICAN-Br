"""MF-DFA (Multifractal Detrended Fluctuation Analysis): h(q), tau(q), alpha(q) e f(alpha).

Implementacao em Python equivalente a biblioteca mfdfa64.dll (diferenca maxima de 7e-5 em
h(q) nos retornos do ICAN-Br; ver README). Parametros da tese (Secao 7.7 e 7.8):
  q de -10 a 10 em passos de 0,1; ajuste linear (m = 1); escalas s = int(4*2**(k/8) + 0,5),
  sem repeticao e ate N/4 (59 escalas, de 4 a 939 dias uteis, em N = 3.927);
  segmentos nos dois sentidos; q = 0 pela formula do limite.
Uso:  h, tau, alpha, f = mfdfa_completo(retornos)
"""
import numpy as np

QS = np.round(np.arange(-10, 10.0001, 0.1), 1)


def escalas(N):
    """Escalas da tese: int(4 * 2**(k/8) + 0,5), sem repeticoes, ate N // 4."""
    s = np.unique(np.floor(4 * 2 ** (np.arange(200) / 8) + 0.5).astype(int))
    return s[s <= N // 4]


def fq(Y, s, qs, m=1):
    """Funcao de flutuacao F_q(s) da MF-DFA (segmentos para frente e para tras)."""
    N = len(Y)
    ns = N // s
    X = np.vander(np.arange(s) / s, m + 1)
    P = np.eye(s) - X @ np.linalg.pinv(X)        # projetor sobre o complemento do polinomio
    segs = [Y[:ns * s].reshape(ns, s), Y[N - ns * s:].reshape(ns, s)]
    var = np.concatenate([((sg @ P.T) ** 2).mean(1) for sg in segs])   # F^2(v, s)
    var = var[var > 0]                           # exclui segmentos com variancia residual nula
    out = []
    for q in qs:
        if abs(q) < 1e-9:
            out.append(np.exp(0.5 * np.mean(np.log(var))))
        else:
            out.append(np.mean(var ** (q / 2)) ** (1 / q))
    return np.array(out)


def mfdfa(r, qs, scales, m=1):
    """Expoentes generalizados de Hurst h(q) dos retornos r."""
    Y = np.cumsum(r - r.mean())                  # perfil
    F = np.array([fq(Y, s, qs, m) for s in scales])
    L = np.log(scales)
    h = np.array([np.polyfit(L, np.log(F[:, j]), 1)[0] for j in range(len(qs))])
    return h, F


def mfdfa_completo(r, qs=QS, m=1):
    """h(q), tau(q), alpha(q) e f(alpha) com os parametros da tese."""
    r = np.asarray(r, float)
    h, _ = mfdfa(r, qs, escalas(len(r)), m)
    tau = qs * h - 1
    alpha = np.gradient(tau, qs)
    return h, tau, alpha, qs * alpha - tau


def embaralhadas(r, n=100, qs=QS, seed=0):
    """h(q) de n series embaralhadas (referencia para a multifractalidade)."""
    rng = np.random.default_rng(seed)
    sc = escalas(len(r))
    return np.array([mfdfa(rng.permutation(r), qs, sc)[0] for _ in range(n)])
