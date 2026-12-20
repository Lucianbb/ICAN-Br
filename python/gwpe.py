"""GWPE (Generalized Weighted Permutation Entropy): H e C (Jensen-Shannon) em funcao de q.

Implementacao em Python equivalente a biblioteca gwpe64.dll (diferenca maxima de 6e-15 em
H e C nos retornos do ICAN-Br R; ver README). Definicoes (Secao 7.5 e 7.8 da tese):
  - janelas deslizantes de passo 1, dimensao w (=d), atraso 1;
  - padrao ordinal = ordenacao dos valores da janela (empate: posicao mais antiga);
  - peso da janela = desvio-padrao populacional da janela elevado a q (variancia nula -> peso 0);
  - H = -sum p ln p / ln(w!), e C = Q0 * JS(p, uniforme) * H (Rosso et al., 2007).
Uso:  q, H, C = gwpe(retornos)            # w = 6, q de -10 a 10 em passos de 0,1
"""
import numpy as np
from math import factorial
from numpy.lib.stride_tricks import sliding_window_view

QS = np.round(np.arange(-10, 10.0001, 0.1), 6)


def gwpe(x, w=6, qs=QS):
    X = sliding_window_view(np.asarray(x, float), w)
    pat = np.argsort(X, axis=1, kind="stable")            # empates: posicao mais antiga
    code = (pat * (w ** np.arange(w))).sum(axis=1)
    _, inv = np.unique(code, return_inverse=True)
    sd = X.std(axis=1)
    N = factorial(w)
    lnN = np.log(N)
    Q0 = -2.0 / (((N + 1) / N) * np.log(N + 1) - 2 * np.log(2 * N) + np.log(N))
    H, C = [], []
    for q in qs:
        wt = np.where(sd > 0, sd ** q, 0.0)
        p = np.bincount(inv, weights=wt)
        p = p / p.sum()
        p = p[p > 0]
        Sp = -(p * np.log(p)).sum()
        k, u = len(p), 1.0 / N
        mix = np.concatenate([(p + u) / 2, np.full(N - k, u / 2)])   # observados e nao observados
        Sm = -(mix * np.log(mix)).sum()
        js = Sm - 0.5 * Sp - 0.5 * lnN                                 # Jensen-Shannon
        h = Sp / lnN
        H.append(h)
        C.append(Q0 * js * h)
    return np.array(qs), np.array(H), np.array(C)
